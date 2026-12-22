# -*- coding: utf-8 -*-
"""GPT-SoVITS v2 adapter (RVC-Boss/GPT-SoVITS, local checkpoint).

Uses the upstream repository's ``TTS`` inference pipeline with the local
v2 final pretrained weights.  A reference wav is required for zero-shot voice
cloning; by default it uses the bundled CosyVoice sample when no explicit
``prompt_wav_path`` or wav-path ``voice`` is supplied.
"""

from __future__ import annotations

import os
import sys
import time
import warnings

_state = {}


def init(spec, cfg):
    warnings.filterwarnings("ignore")
    os.environ["HF_HUB_OFFLINE"] = "1"
    os.environ["TRANSFORMERS_OFFLINE"] = "1"
    repo_dir = spec.get("repo_dir") or ""
    if repo_dir and repo_dir not in sys.path:
        sys.path.insert(0, repo_dir)
    gsv_root = os.path.join(repo_dir, "GPT_SoVITS")
    if gsv_root not in sys.path:
        sys.path.insert(0, gsv_root)
    if repo_dir and os.path.isdir(repo_dir):
        os.chdir(repo_dir)
    model_dir = spec.get("model_dir")
    # chinese2.py (G2PW pinyin model) reads the BERT path from the environment;
    # without this it treats the relative default as a HuggingFace repo id.
    os.environ["bert_path"] = os.path.join(
        model_dir, "chinese-roberta-wwm-ext-large"
    )
    os.environ["cnhubert_base_path"] = os.path.join(
        model_dir, "chinese-hubert-base"
    )
    from GPT_SoVITS.TTS_infer_pack.TTS import TTS, TTS_Config  # noqa: WPS433
    from GPT_SoVITS.text.LangSegmenter import LangSegmenter  # noqa: WPS433
    try:
        from text.LangSegmenter import LangSegmenter as _TextLangSegmenter  # noqa: WPS433
    except Exception:  # noqa: BLE001
        _TextLangSegmenter = None

    if not _state.get("_lang_patched"):
        # Offline language segmentation: the upstream split_lang path calls
        # fast_langdetect, which tries to download a model into
        # GPT_SoVITS/pretrained_models/fast_langdetect.  This small heuristic
        # handles the five supported languages without any network access.
        def _offline_get_texts(text, default_lang=""):
            def _cls(ch):
                cp = ord(ch)
                if 0x1100 <= cp <= 0x11FF or 0x3130 <= cp <= 0x318F or 0xAC00 <= cp <= 0xD7AF:
                    return "ko"
                if 0x3040 <= cp <= 0x30FF or 0x31F0 <= cp <= 0x31FF:
                    return "ja"
                if 0x3400 <= cp <= 0x9FFF or 0xF900 <= cp <= 0xFAFF:
                    return "zh"
                if ch.isalpha():
                    return "en"
                return None

            out, cur, cur_lang = [], "", ""
            for ch in str(text):
                lang = _cls(ch) or cur_lang or (default_lang or "zh")
                if cur and lang != cur_lang:
                    out.append({"lang": cur_lang, "text": cur})
                    cur = ""
                cur_lang = lang
                cur += ch
            if cur:
                out.append({"lang": cur_lang, "text": cur})
            return out or [{"lang": default_lang or "zh", "text": str(text)}]

        LangSegmenter.getTexts = staticmethod(_offline_get_texts)
        if _TextLangSegmenter is not None:
            _TextLangSegmenter.getTexts = staticmethod(_offline_get_texts)
        _state["_lang_patched"] = True

    device = str(spec.get("device") or "cuda")
    config = {
        "custom": {
            "device": device,
            "is_half": bool(spec.get("is_half", True)),
            "version": "v2",
            "t2s_weights_path": os.path.join(
                model_dir, "gsv-v2final-pretrained",
                "s1bert25hz-5kh-longer-epoch=12-step=369668.ckpt",
            ),
            "vits_weights_path": os.path.join(
                model_dir, "gsv-v2final-pretrained", "s2G2333k.pth"
            ),
            "cnhuhbert_base_path": os.path.join(model_dir, "chinese-hubert-base"),
            "bert_base_path": os.path.join(model_dir, "chinese-roberta-wwm-ext-large"),
        }
    }
    t0 = time.time()
    tts_config = TTS_Config(config)
    pipeline = TTS(tts_config)
    prompt_wav = spec.get("prompt_wav_path") or os.path.join(
        spec.get("models_root") or os.path.dirname(os.path.normpath(model_dir)),
        "..", "repos", "CosyVoice", "asset", "zero_shot_prompt.wav",
    )
    prompt_wav = os.path.abspath(prompt_wav)
    if not os.path.isfile(prompt_wav):
        raise FileNotFoundError("GPT-SoVITS prompt wav not found: %s" % prompt_wav)
    _state.update(pipeline=pipeline, prompt_wav=prompt_wav,
                  prompt_text=str(spec.get("prompt_text") or "\u5e0c\u671b\u4f60\u4ee5\u540e\u80fd\u591f\u505a\u7684\u6bd4\u6211\u8fd8\u597d\u5466\u3002"))
    langs = [x for x in ("zh", "en", "ja", "ko", "yue") if x in tts_config.languages]
    return {
        "engine": "gpt-sovits",
        "backend": "GPT_SoVITS.TTS_infer_pack.TTS.TTS",
        "model": "gpt-sovits-v2final",
        "sample_rate": 32000,
        "device": device,
        "voices": [{"id": x, "name": "language %s (reference-audio zero-shot clone)" % x} for x in langs],
        "prompt_wav": prompt_wav,
        "load_s": round(time.time() - t0, 2),
    }


def synth(q):
    import numpy as np  # noqa: WPS433
    import soundfile as sf  # noqa: WPS433

    pipeline = _state["pipeline"]
    text = str(q["text"])
    voice = str(q.get("voice") or "zh").strip()
    speed = float(q.get("speed") or 1.0)
    ref_wav = voice if os.path.isfile(voice) else _state["prompt_wav"]
    text_lang = voice if voice in ("zh", "en", "ja", "ko", "yue", "auto") else "zh"
    prompt_text = str(q.get("prompt_text") or _state.get("prompt_text") or "")
    prompt_lang = str(q.get("prompt_lang") or "zh")
    out = q["out"]
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    inputs = {
        "text": text,
        "text_lang": text_lang,
        "ref_audio_path": ref_wav,
        "aux_ref_audio_paths": [],
        "prompt_text": prompt_text,
        "prompt_lang": prompt_lang,
        "top_k": 5,
        "top_p": 1.0,
        "temperature": 1.0,
        "text_split_method": "cut5",
        "batch_size": 1,
        "batch_threshold": 0.75,
        "speed_factor": speed,
        "split_bucket": True,
        "fragment_interval": 0.3,
        "seed": 42,
        "media_type": "wav",
        "streaming_mode": False,
        "parallel_infer": True,
        "repetition_penalty": 1.35,
        "sample_steps": 32,
        "super_sampling": False,
    }
    t0 = time.time()
    sr = 32000
    chunks = []
    for chunk_sr, audio in pipeline.run(inputs):
        sr = int(chunk_sr)
        if audio is not None and len(audio):
            chunks.append(np.asarray(audio).reshape(-1))
    arr = np.concatenate(chunks) if chunks else np.zeros(0, dtype=np.int16)
    if arr.dtype != np.int16:
        arr = np.clip(arr * 32767.0, -32768, 32767).astype(np.int16) if arr.dtype.kind == "f" else arr.astype(np.int16)
    if arr.size == 0:
        raise RuntimeError("GPT-SoVITS produced empty audio")
    sf.write(out, arr, sr, subtype="PCM_16")
    synth_s = time.time() - t0
    return {
        "sample_rate": sr,
        "duration_s": round(len(arr) / float(sr), 3),
        "channels": 1,
        "synth_s": round(synth_s, 3),
        "rtf": round(synth_s / max(len(arr) / float(sr), 1e-6), 3),
        "text_lang": text_lang,
    }