# -*- coding: utf-8 -*-
"""Spark-TTS-0.5B adapter (SparkAudio/Spark-TTS, local checkpoint).

Supports controllable voice creation (gender / pitch / speed labels) and, if
``voice`` is a local wav path, prompt-audio voice cloning.
"""

from __future__ import annotations

import os
import sys
import time
import warnings

_state = {}


def _speed_label(speed: float) -> str:
    if speed <= 0.75:
        return "very_low"
    if speed <= 0.9:
        return "low"
    if speed <= 1.1:
        return "moderate"
    if speed <= 1.35:
        return "high"
    return "very_high"


def init(spec, cfg):
    warnings.filterwarnings("ignore")
    os.environ.setdefault("HF_HUB_OFFLINE", "1")
    repo_dir = spec.get("repo_dir") or ""
    if repo_dir and repo_dir not in sys.path:
        sys.path.insert(0, repo_dir)
    import torch  # noqa: WPS433
    from pathlib import Path  # noqa: WPS433
    from cli.SparkTTS import SparkTTS  # noqa: WPS433

    device = str(spec.get("device") or ("cuda" if torch.cuda.is_available() else "cpu"))
    t0 = time.time()
    model = SparkTTS(Path(spec["model_dir"]), torch.device(device))
    _state.update(model=model, device=device)
    return {
        "engine": "spark-tts",
        "backend": "cli.SparkTTS.SparkTTS",
        "model": os.path.basename(spec["model_dir"]),
        "sample_rate": int(getattr(model, "sample_rate", 16000)),
        "device": device,
        "voices": [
            {"id": "female", "name": "Female (default, moderate)"},
            {"id": "male", "name": "Male (default, moderate)"},
        ],
        "load_s": round(time.time() - t0, 2),
    }


def synth(q):
    import soundfile as sf  # noqa: WPS433
    import torch  # noqa: WPS433

    model = _state["model"]
    text = str(q["text"])
    voice = str(q.get("voice") or "female").strip()
    speed = float(q.get("speed") or 1.0)
    out = q["out"]
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    kwargs = {}
    if voice.lower() in ("male", "female"):
        kwargs.update(gender=voice.lower(), pitch="moderate", speed=_speed_label(speed))
    elif os.path.isfile(voice):
        kwargs.update(prompt_speech_path=voice, prompt_text=q.get("prompt_text"))
    else:
        kwargs.update(gender="female", pitch="moderate", speed=_speed_label(speed))
    t0 = time.time()
    with torch.no_grad():
        wav = model.inference(text, **kwargs)
    arr = wav.detach().cpu().numpy().reshape(-1).astype("float32") if hasattr(wav, "detach") else wav.reshape(-1)
    sr = int(getattr(model, "sample_rate", 16000))
    sf.write(out, arr, sr, subtype="PCM_16")
    synth_s = time.time() - t0
    return {
        "sample_rate": sr,
        "duration_s": round(len(arr) / float(sr), 3),
        "channels": 1,
        "synth_s": round(synth_s, 3),
        "rtf": round(synth_s / max(len(arr) / float(sr), 1e-6), 3),
    }