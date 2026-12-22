# -*- coding: utf-8 -*-
"""IndexTTS-2 adapter (bilibili index-tts, local checkpoint).

The worker loads the local IndexTTS-2 directory and its auxiliary encoders
from ``<model_dir>/hf_cache``.  The separately downloaded ``w2v-bert-2.0``
manifest group is linked into that folder on first start so the upstream
``IndexTTS2`` constructor stays fully offline.
"""

from __future__ import annotations

import os
import shutil
import sys
import time
import wave
import warnings

_state = {}


def _link_or_copy_tree(src: str, dst: str) -> None:
    """Populate *dst* from *src* using hardlinks when possible, else copies."""
    if not os.path.isdir(src):
        raise RuntimeError("Source directory not found: %s" % src)
    if os.path.isdir(dst) and os.listdir(dst):
        return
    os.makedirs(dst, exist_ok=True)
    for root, _dirs, files in os.walk(src):
        rel = os.path.relpath(root, src)
        target_dir = dst if rel == "." else os.path.join(dst, rel)
        os.makedirs(target_dir, exist_ok=True)
        for name in files:
            if name in (".ms_upload_cache", ".gitattributes"):
                continue
            source = os.path.join(root, name)
            target = os.path.join(target_dir, name)
            if os.path.exists(target):
                continue
            try:
                os.link(source, target)
            except OSError:
                shutil.copy2(source, target)


def _prepare_aux_paths(spec, cfg):
    model_dir = os.path.abspath(spec["model_dir"])
    cache_dir = os.path.join(model_dir, "hf_cache")
    os.makedirs(cache_dir, exist_ok=True)

    w2v_dir = os.path.join(cache_dir, "w2v-bert-2.0")
    if not os.path.isdir(w2v_dir) or not os.listdir(w2v_dir):
        candidates = [
            spec.get("w2v_dir"),
            os.path.join(cfg.get("data_root") or "", "models", "w2v-bert-2.0"),
            os.path.join(os.path.dirname(model_dir), "w2v-bert-2.0"),
        ]
        source = next((p for p in candidates if p and os.path.isdir(p) and os.listdir(p)), None)
        if not source:
            raise RuntimeError(
                "w2v-bert-2.0 is missing. Download the manifest group 'w2v-bert-2.0' "
                "or set w2v_dir in the engine configuration.")
        _link_or_copy_tree(source, w2v_dir)

    aux_paths = {
        "w2v_bert": w2v_dir,
        "semantic_codec": os.path.join(cache_dir, "semantic_codec_model.safetensors"),
        "campplus": os.path.join(cache_dir, "campplus_cn_common.bin"),
        "bigvgan": os.path.join(cache_dir, "bigvgan"),
    }
    required = [
        ("w2v-bert-2.0/config.json", os.path.join(w2v_dir, "config.json")),
        ("hf_cache/semantic_codec_model.safetensors", aux_paths["semantic_codec"]),
        ("hf_cache/campplus_cn_common.bin", aux_paths["campplus"]),
        ("hf_cache/bigvgan/config.json", os.path.join(aux_paths["bigvgan"], "config.json")),
        ("hf_cache/bigvgan/bigvgan_generator.pt", os.path.join(aux_paths["bigvgan"], "bigvgan_generator.pt")),
    ]
    missing = [label for label, path in required if not os.path.isfile(path)]
    if missing:
        raise RuntimeError("IndexTTS-2 auxiliary files missing: %s" % ", ".join(missing))
    return aux_paths


def _default_prompt(spec, cfg):
    candidates = []
    if spec.get("default_prompt"):
        candidates.append(spec["default_prompt"])
    root = cfg.get("data_root") or ""
    candidates += [
        os.path.join(root, "repos", "CosyVoice", "asset", "cross_lingual_prompt.wav"),
        os.path.join(root, "repos", "CosyVoice", "asset", "zero_shot_prompt.wav"),
        os.path.join(spec.get("repo_dir") or "", "examples", "voice_01.wav"),
    ]
    for path in candidates:
        if path and os.path.isfile(path):
            return os.path.abspath(path)
    raise RuntimeError(
        "No reference prompt audio found. Set default_prompt in the engine configuration "
        "or pass prompt_audio in the synthesis request.")


def init(spec, cfg):
    warnings.filterwarnings("ignore")
    os.environ.setdefault("HF_HUB_OFFLINE", "1")
    os.environ.setdefault("TRANSFORMERS_OFFLINE", "1")
    repo_dir = spec.get("repo_dir") or ""
    if repo_dir and repo_dir not in sys.path:
        sys.path.insert(0, repo_dir)
    import torch  # noqa: WPS433
    from indextts.infer_v2 import IndexTTS2  # noqa: WPS433

    model_dir = os.path.abspath(spec["model_dir"])
    cfg_path = os.path.join(model_dir, "config.yaml")
    if not os.path.isfile(cfg_path):
        raise RuntimeError("IndexTTS-2 config.yaml not found: %s" % cfg_path)
    aux_paths = _prepare_aux_paths(spec, cfg)
    prompt = _default_prompt(spec, cfg)

    device = str(spec.get("device") or ("cuda" if torch.cuda.is_available() else "cpu"))
    if device.startswith("cuda") and not torch.cuda.is_available():
        device = "cpu"
    use_fp16 = bool(spec.get("use_fp16", False)) and device.startswith("cuda")
    t0 = time.time()
    tts = IndexTTS2(
        cfg_path=cfg_path,
        model_dir=model_dir,
        use_fp16=use_fp16,
        device=device,
        use_cuda_kernel=False,
        use_deepspeed=False,
        use_accel=False,
        use_torch_compile=False,
        use_qwen_emo=False,
        aux_paths=aux_paths,
    )
    _state.update(model=tts, device=device, prompt=prompt, sample_rate=22050)
    return {
        "engine": "indextts2",
        "backend": "indextts.infer_v2.IndexTTS2",
        "model": os.path.basename(model_dir),
        "sample_rate": 22050,
        "device": device,
        "fp16": use_fp16,
        "voices": [{"id": "default", "name": "Default reference voice"}],
        "default_prompt": os.path.basename(prompt),
        "load_s": round(time.time() - t0, 2),
    }


def _resolve_prompt(q):
    value = q.get("prompt_audio") or q.get("voice")
    if value and os.path.isfile(str(value)):
        return os.path.abspath(str(value))
    return _state["prompt"]


def synth(q):
    import torch  # noqa: WPS433

    model = _state["model"]
    text = str(q["text"])
    out = q["out"]
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    prompt = _resolve_prompt(q)
    kwargs = {
        "spk_audio_prompt": prompt,
        "text": text,
        "output_path": out,
        "verbose": False,
    }
    emo_audio = q.get("emo_audio")
    if emo_audio and os.path.isfile(str(emo_audio)):
        kwargs["emo_audio_prompt"] = os.path.abspath(str(emo_audio))
    if q.get("emo_alpha") is not None:
        kwargs["emo_alpha"] = float(q["emo_alpha"])
    if q.get("emo_vector") is not None:
        kwargs["emo_vector"] = [float(v) for v in q["emo_vector"]]
    t0 = time.time()
    with torch.no_grad():
        model.infer(**kwargs)
    synth_s = time.time() - t0
    if not os.path.isfile(out):
        raise RuntimeError("IndexTTS-2 did not produce an output wav: %s" % out)
    with wave.open(out, "rb") as wf:
        sr = wf.getframerate()
        frames = wf.getnframes()
        channels = wf.getnchannels()
    duration = frames / float(sr or 1)
    return {
        "sample_rate": sr,
        "duration_s": round(duration, 3),
        "channels": channels,
        "synth_s": round(synth_s, 3),
        "rtf": round(synth_s / max(duration, 1e-6), 3),
    }


def info():
    return {
        "engine": "indextts2",
        "device": _state.get("device"),
        "sample_rate": _state.get("sample_rate", 22050),
        "default_prompt": os.path.basename(_state.get("prompt") or ""),
    }
