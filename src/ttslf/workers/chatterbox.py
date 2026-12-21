# -*- coding: utf-8 -*-
"""Chatterbox Multilingual adapter (Resemble AI).

Loads the local V3 checkpoint files from ``model_dir`` without any HuggingFace
download.  Supports both the original ``ve.pt`` / ``s3gen.pt`` layout and the
newer safetensors layout (``ve.safetensors`` / ``s3gen_v3.safetensors``).
"""

from __future__ import annotations

import os
import sys
import time
import warnings

_state = {}


def _load_state(path):
    import torch  # noqa: WPS433
    from safetensors.torch import load_file  # noqa: WPS433

    if path.lower().endswith(".safetensors"):
        data = load_file(path)
    else:
        data = torch.load(path, map_location="cpu", weights_only=True)
    if isinstance(data, dict) and "model" in data and isinstance(data["model"], list):
        data = data["model"][0]
    return data


def _pick(model_dir, *names):
    for name in names:
        p = os.path.join(model_dir, name)
        if os.path.isfile(p):
            return p
    raise FileNotFoundError("none of %s found in %s" % (names, model_dir))


def init(spec, cfg):
    warnings.filterwarnings("ignore")
    os.environ.setdefault("HF_HUB_OFFLINE", "1")
    model_dir = spec.get("model_dir")
    repo_dir = spec.get("repo_dir") or ""
    for p in (repo_dir, os.path.join(repo_dir, "src")):
        if p and os.path.isdir(p) and p not in sys.path:
            sys.path.insert(0, p)

    import torch  # noqa: WPS433
    from chatterbox.mtl_tts import ChatterboxMultilingualTTS, Conditionals  # noqa: WPS433
    from chatterbox.models.s3gen import S3Gen  # noqa: WPS433
    from chatterbox.models.t3 import T3  # noqa: WPS433
    from chatterbox.models.t3.modules.t3_config import T3Config  # noqa: WPS433
    from chatterbox.models.tokenizers import MTLTokenizer  # noqa: WPS433
    from chatterbox.models.voice_encoder import VoiceEncoder  # noqa: WPS433

    device = str(spec.get("device") or ("cuda" if torch.cuda.is_available() else "cpu"))
    t0 = time.time()
    torch_device = torch.device(device)
    map_location = torch.device("cpu") if device in ("cpu", "mps") else None

    ve = VoiceEncoder()
    ve.load_state_dict(_load_state(_pick(model_dir, "ve.safetensors", "ve.pt")), strict=False)
    ve.to(device).eval()

    t3_name = spec.get("t3_model") or "t3_mtl23ls_v3.safetensors"
    t3 = T3(T3Config.multilingual())
    t3.load_state_dict(_load_state(os.path.join(model_dir, t3_name)), strict=False)
    t3.to(device).eval()

    s3gen = S3Gen()
    s3gen.load_state_dict(_load_state(_pick(model_dir, "s3gen_v3.safetensors", "s3gen.pt", "s3gen.safetensors")), strict=False)
    s3gen.to(device).eval()

    # Offline tokenizer: redirect HuggingFace lookups to the local model folder
    # and avoid pkuseg's GitHub download (character-level Cangjie still works).
    import chatterbox.models.tokenizers.tokenizer as _tokmod  # noqa: WPS433

    os.environ.setdefault("HF_HUB_OFFLINE", "1")
    _real_hf = getattr(_tokmod, "hf_hub_download", None)
    if _real_hf is not None:
        def _local_hf(repo_id=None, filename=None, cache_dir=None, **kwargs):
            local = os.path.join(model_dir, filename or "")
            if filename and os.path.isfile(local):
                return local
            return _real_hf(repo_id=repo_id, filename=filename, cache_dir=cache_dir, **kwargs)

        _tokmod.hf_hub_download = _local_hf
    sys.modules["spacy_pkuseg"] = None  # skip pkuseg() download; see tokenizer fallback
    tokenizer = MTLTokenizer(os.path.join(model_dir, "grapheme_mtl_merged_expanded_v1.json"))
    conds = None
    conds_path = _pick(model_dir, "conds.pt")
    conds = Conditionals.load(conds_path, map_location=map_location).to(device)

    model = ChatterboxMultilingualTTS(t3, s3gen, ve, tokenizer, device, conds=conds)
    _state.update(model=model, device=device, sr=int(model.sr))
    try:
        langs = sorted(ChatterboxMultilingualTTS.get_supported_languages().keys())
    except Exception:  # noqa: BLE001
        langs = ["zh", "en", "ja", "ko", "fr", "de", "es", "it", "pt", "ru"]
    voices = [{"id": code, "name": name} for code, name in sorted(
        ChatterboxMultilingualTTS.get_supported_languages().items()
    )] if hasattr(ChatterboxMultilingualTTS, "get_supported_languages") else [
        {"id": c, "name": c} for c in langs
    ]
    return {
        "engine": "chatterbox",
        "backend": "chatterbox.mtl_tts.ChatterboxMultilingualTTS",
        "model": os.path.basename(model_dir),
        "sample_rate": int(model.sr),
        "device": device,
        "voices": voices or [{"id": "zh", "name": "Chinese"}],
        "load_s": round(time.time() - t0, 2),
    }


def synth(q):
    import numpy as np  # noqa: WPS433
    import soundfile as sf  # noqa: WPS433

    model = _state["model"]
    text = str(q["text"])
    voice = str(q.get("voice") or "zh").strip().lower()
    language_id = voice if voice in model.get_supported_languages() else str(q.get("language") or "zh")
    speed = float(q.get("speed") or 1.0)
    out = q["out"]
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    t0 = time.time()
    wav = model.generate(text, language_id=language_id)
    arr = wav.detach().cpu().numpy().reshape(-1).astype(np.float32)
    if abs(speed - 1.0) > 1e-3:
        import librosa  # noqa: WPS433
        arr = librosa.effects.time_stretch(arr, rate=1.0 / speed).astype(np.float32)
    sf.write(out, arr, int(model.sr), subtype="PCM_16")
    synth_s = time.time() - t0
    return {
        "sample_rate": int(model.sr),
        "duration_s": round(len(arr) / float(model.sr), 3),
        "channels": 1,
        "synth_s": round(synth_s, 3),
        "rtf": round(synth_s / max(len(arr) / float(model.sr), 1e-6), 3),
        "language_id": language_id,
    }