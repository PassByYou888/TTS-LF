# -*- coding: utf-8 -*-
"""CosyVoice2 adapter (FunAudioLLM/CosyVoice, local 0.5B checkpoint).

Runs the upstream ``AutoModel`` inference entry in-process.  ``modelscope``
is only imported by upstream for downloading missing model ids; a tiny stub
is installed when it is absent so the local checkpoint path never touches the
network.
"""

from __future__ import annotations

import os
import sys
import time
import types
import warnings

_state = {}


def init(spec, cfg):
    warnings.filterwarnings("ignore")
    os.environ.setdefault("HF_HUB_OFFLINE", "1")
    repo_dir = spec.get("repo_dir") or ""
    for p in (os.path.join(repo_dir, "third_party", "Matcha-TTS"), repo_dir):
        if p and os.path.isdir(p) and p not in sys.path:
            sys.path.insert(0, p)
    if repo_dir and os.path.isdir(repo_dir):
        os.chdir(repo_dir)
    if "modelscope" not in sys.modules:
        try:
            import modelscope  # noqa: WPS433,F401
        except Exception:  # noqa: BLE001
            _ms = types.ModuleType("modelscope")

            def _no_download(model_id, *args, **kwargs):
                raise RuntimeError("modelscope download disabled for local model: %s" % (model_id,))

            _ms.snapshot_download = _no_download
            sys.modules["modelscope"] = _ms

    import torch  # noqa: WPS433
    from cosyvoice.cli.cosyvoice import AutoModel  # noqa: WPS433

    model_dir = spec.get("model_dir")
    device = str(spec.get("device") or "cuda")
    use_fp16 = bool(spec.get("fp16", device.startswith("cuda")))
    t0 = time.time()
    model = AutoModel(model_dir=model_dir, fp16=use_fp16)
    _state.update(model=model, device=device)
    prompt_wav = spec.get("prompt_wav_path") or os.path.join(
        repo_dir, "asset", "zero_shot_prompt.wav"
    )
    _state.update(
        prompt_wav=os.path.abspath(prompt_wav),
        prompt_text=str(spec.get("prompt_text") or "希望你以后能够做的比我还好呦。"),
    )
    sr = int(getattr(model, "sample_rate", 24000))
    return {
        "engine": "cosyvoice2",
        "backend": "cosyvoice.cli.cosyvoice.AutoModel",
        "model": os.path.basename(os.path.normpath(model_dir)),
        "sample_rate": sr,
        "device": device,
        "fp16": use_fp16,
        "voices": [
            {"id": "zh", "name": "中文（默认参考音频克隆）"},
            {"id": "en", "name": "English（跨语种）"},
            {"id": "ja", "name": "日本語（跨语种）"},
            {"id": "yue", "name": "粤语（跨语种）"},
            {"id": "ko", "name": "한국어（跨语种）"},
        ],
        "prompt_wav": _state["prompt_wav"],
        "load_s": round(time.time() - t0, 2),
    }


def synth(q):
    import numpy as np  # noqa: WPS433
    import soundfile as sf  # noqa: WPS433

    model = _state["model"]
    text = str(q["text"])
    voice = str(q.get("voice") or "zh").strip()
    speed = float(q.get("speed") or 1.0)
    out = q["out"]
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    prompt_wav = voice if os.path.isfile(voice) else _state["prompt_wav"]
    lang = voice if voice in ("zh", "en", "ja", "yue", "ko") else "zh"
    t0 = time.time()
    chunks = []
    sr = int(getattr(model, "sample_rate", 24000))
    if lang == "zh":
        gen = model.inference_zero_shot(
            text, _state["prompt_text"], prompt_wav, stream=False, speed=speed,
        )
    else:
        gen = model.inference_cross_lingual(
            "<|%s|>%s" % (lang, text), prompt_wav, stream=False, speed=speed,
        )
    for item in gen:
        sr = int(item.get("sample_rate", sr))
        wav = item["tts_speech"]
        arr = wav.detach().cpu().numpy() if hasattr(wav, "detach") else np.asarray(wav)
        chunks.append(np.asarray(arr, dtype=np.float32).reshape(-1))
    y = np.concatenate(chunks) if chunks else np.zeros(0, dtype=np.float32)
    if y.size == 0:
        raise RuntimeError("CosyVoice produced empty audio")
    # CosyVoice tensors are already normalized to [-1, 1].
    sf.write(out, y, sr, subtype="PCM_16")
    synth_s = time.time() - t0
    return {
        "sample_rate": sr,
        "duration_s": round(len(y) / float(sr), 3),
        "channels": 1,
        "synth_s": round(synth_s, 3),
        "rtf": round(synth_s / max(len(y) / float(sr), 1e-6), 3),
        "language": lang,
    }