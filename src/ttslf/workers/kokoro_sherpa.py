# -*- coding: utf-8 -*-
"""Kokoro-82M v1.1 multi-language adapter via sherpa-onnx (ONNX Runtime, CPU).

Upstream: https://github.com/k2-fsa/sherpa-onnx  +  https://github.com/hexgrad/kokoro
Model pack: kokoro-multi-lang-v1_1 (103 speakers, 24 kHz, zh/en/ja/...).
"""

from __future__ import annotations

import os
import time
import wave

import numpy as np
import sherpa_onnx

_state = {}


def init(spec, cfg):
    base = spec["model_dir"]
    kw = dict(
        model=os.path.join(base, "model.onnx"),
        voices=os.path.join(base, "voices.bin"),
        tokens=os.path.join(base, "tokens.txt"),
    )
    fields = [a for a in dir(sherpa_onnx.OfflineTtsKokoroModelConfig()) if not a.startswith("_")]
    if "data_dir" in fields:
        kw["data_dir"] = os.path.join(base, "espeak-ng-data")
    if "dict_dir" in fields:
        kw["dict_dir"] = os.path.join(base, "dict")
    if "lexicon" in fields:
        kw["lexicon"] = ",".join(
            os.path.join(base, x) for x in ("lexicon-us-en.txt", "lexicon-gb-en.txt", "lexicon-zh.txt")
        )
    model_cfg = sherpa_onnx.OfflineTtsModelConfig(
        kokoro=sherpa_onnx.OfflineTtsKokoroModelConfig(**kw),
        provider=str(spec.get("provider") or "cpu"),
        num_threads=int(spec.get("num_threads") or 8),
        debug=False,
    )
    rule_fsts = spec.get("rule_fsts")
    if rule_fsts is None:
        rule_fsts = ",".join(
            os.path.join(base, x) for x in ("date-zh.fst", "number-zh.fst", "phone-zh.fst")
            if os.path.isfile(os.path.join(base, x))
        )
    tts_cfg = sherpa_onnx.OfflineTtsConfig(
        model=model_cfg,
        rule_fsts=rule_fsts,
        max_num_sentences=int(spec.get("max_num_sentences") or 1),
    )
    if not tts_cfg.validate():
        raise ValueError("invalid sherpa-onnx OfflineTtsConfig for kokoro")
    tts = sherpa_onnx.OfflineTts(tts_cfg)
    _state["tts"] = tts
    _state["voices"] = spec.get("voices") or []
    return {
        "engine": "kokoro",
        "backend": "sherpa-onnx",
        "model": "kokoro-multi-lang-v1_1",
        "sample_rate": int(tts.sample_rate),
        "num_speakers": int(tts.num_speakers),
        "provider": str(spec.get("provider") or "cpu"),
        "device": "cpu",
        "voices": _state["voices"],
    }


def synth(q):
    tts = _state["tts"]
    text = q["text"]
    raw_voice = str(q.get("voice") or "").strip()
    if raw_voice.isdigit():
        sid = int(raw_voice)
    else:
        sid = None
        for v in _state["voices"]:
            if raw_voice and raw_voice.lower() in (str(v.get("id", "")).lower(), str(v.get("name", "")).lower()):
                sid = int(v["id"])
                break
        if sid is None:
            sid = int(q.get("default_voice") or 0)
    if sid < 0 or sid >= int(tts.num_speakers):
        raise ValueError("voice id %s out of range 0..%d" % (sid, int(tts.num_speakers) - 1))
    speed = float(q.get("speed") or 1.0)
    t0 = time.time()
    audio = tts.generate(text, sid=sid, speed=speed)
    synth_s = time.time() - t0
    samples = np.asarray(audio.samples, dtype=np.float32)
    sr = int(audio.sample_rate)
    dur = float(len(samples)) / float(sr or 1)
    out = q["out"]
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((np.clip(samples, -1.0, 1.0) * 32767.0).astype("<i2").tobytes())
    return {
        "sample_rate": sr,
        "duration_s": round(dur, 3),
        "channels": 1,
        "synth_s": round(synth_s, 3),
        "rtf": round(synth_s / max(dur, 1e-6), 3),
        "speaker_id": sid,
    }