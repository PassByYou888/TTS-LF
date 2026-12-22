# -*- coding: utf-8 -*-
"""MeloTTS adapter (myshell-ai/MeloTTS, Chinese checkpoint, MIT).

Runs inside the torchbase environment that has MeloTTS' pinned dependencies
(torch 2.6 + transformers 4.27).  The repo checkout is added to sys.path, so
no ``pip install melo`` is needed.
"""

from __future__ import annotations

import os
import sys
import time
import warnings

_state = {}


def _install_offline_bert(spec, model_dir):
    """Redirect MeloTTS' BERT ``from_pretrained`` ids to local model folders.

    Upstream ``melo/text/*_bert.py`` and ``chinese_mix.py`` load tokenizers and
    encoders by HuggingFace id (``bert-base-multilingual-uncased``,
    ``bert-base-uncased``, ``hfl/chinese-roberta-wwm-ext-large``).  On an
    offline or mirrored machine we resolve those ids to the copies downloaded
    by ``scripts/download_models.py`` instead of editing upstream source.
    """
    models_root = spec.get("models_root") or os.path.dirname(os.path.normpath(model_dir))
    candidates = {
        "bert-base-multilingual-uncased": spec.get("bert_multilingual_dir")
        or os.path.join(models_root, "bert-base-multilingual-uncased"),
        "bert-base-uncased": spec.get("bert_en_dir") or os.path.join(models_root, "bert-base-uncased"),
        "hfl/chinese-roberta-wwm-ext-large": spec.get("bert_zh_dir")
        or os.path.join(models_root, "gpt-sovits", "chinese-roberta-wwm-ext-large"),
    }
    mapping = {k: os.path.abspath(v) for k, v in candidates.items() if v and os.path.isdir(v)}
    if not mapping:
        return {}
    from transformers import AutoModelForMaskedLM, AutoTokenizer  # noqa: WPS433

    for owner in (AutoTokenizer, AutoModelForMaskedLM):
        orig = owner.from_pretrained.__func__

        def patched(cls, name, *args, _orig=orig, **kwargs):
            if isinstance(name, str) and name in mapping:
                name = mapping[name]
            return _orig(cls, name, *args, **kwargs)

        owner.from_pretrained = classmethod(patched)
    return mapping


def init(spec, cfg):
    warnings.filterwarnings("ignore")
    repo_dir = spec.get("repo_dir") or ""
    if repo_dir and repo_dir not in sys.path:
        sys.path.insert(0, repo_dir)
    model_dir = spec.get("model_dir")
    bert_map = _install_offline_bert(spec, model_dir)
    from melo.api import TTS  # noqa: WPS433

    language = str(spec.get("language") or "ZH")
    device = str(spec.get("device") or "cpu")
    t0 = time.time()
    model = TTS(
        language=language,
        device=device,
        use_hf=False,
        config_path=os.path.join(model_dir, "config.json"),
        ckpt_path=os.path.join(model_dir, "checkpoint.pth"),
    )
    _state["model"] = model
    _state["language"] = language
    _state["bert_map"] = bert_map
    _state["spk2id"] = dict(model.hps.data.spk2id)
    voices = [{"id": str(k), "name": "%s speaker %s" % (language, k)} for k in _state["spk2id"].keys()]
    return {
        "engine": "melotts",
        "backend": "melo.api.TTS",
        "model": "melotts-zh",
        "sample_rate": int(getattr(model.hps.data, "sampling_rate", 44100)),
        "device": device,
        "voices": voices,
        "bert_map": bert_map,
        "load_s": round(time.time() - t0, 2),
    }


def synth(q):
    model = _state["model"]
    text = q["text"]
    speed = float(q.get("speed") or 1.0)
    raw_voice = str(q.get("voice") or "").strip()
    spk2id = _state["spk2id"]
    if raw_voice:
        if raw_voice in spk2id:
            sid = int(spk2id[raw_voice])
        elif raw_voice.isdigit():
            sid = int(raw_voice)
        else:
            match = [v for k, v in spk2id.items() if k.lower() == raw_voice.lower()]
            if not match:
                raise ValueError("unknown MeloTTS speaker %r (known: %s)" % (raw_voice, list(spk2id)))
            sid = int(match[0])
    else:
        lang = _state["language"]
        sid = int(spk2id.get(lang, next(iter(spk2id.values()))))
    out = q["out"]
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    t0 = time.time()
    model.tts_to_file(text, sid, out, speed=speed)
    synth_s = time.time() - t0
    dur = 0.0
    sr = int(getattr(model.hps.data, "sampling_rate", 44100))
    try:
        import soundfile as sf  # noqa: WPS433

        inf = sf.info(out)
        dur = float(inf.duration)
        sr = int(inf.samplerate)
    except Exception:  # noqa: BLE001 - duration is informational
        pass
    return {
        "sample_rate": sr,
        "duration_s": round(dur, 3),
        "channels": 1,
        "synth_s": round(synth_s, 3),
        "rtf": round(synth_s / max(dur, 1e-6), 3),
        "speaker_id": sid,
    }