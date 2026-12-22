# TTS-LF Model Deployment Guide (MODEL_DEPLOYMENT)

TTS-LF model weights are **not stored in the Git repository**. The repository stores only `config/models.json` (manifest), `docs/MODEL_DEPLOYMENT.md` (this file), `docs/MODELSCOPE_DOWNLOAD_LINKS.md` (all repository links and the beginner guide), and the downloaders `scripts/download_models.py` and `scripts/download_all_tts_models.py`.

## 1. Directory and configuration conventions

- The data root `<TTS_LAB_ROOT>` defaults to `data_root` in `config/service.json` (for example `<tts-workspace>`) and can be overridden by the `TTS_LAB_ROOT` environment variable.
- Each model is placed at `<TTS_LAB_ROOT>/models/<name>`, matching `${TTS_LAB_ROOT}/models/...` in `config/service.json`.
- Each file entry in `config/models.json` records `path`, `size`, and `sha256`, based on the copy downloaded from ModelScope and verified during project validation. `kokoro` records all 377 extracted files' paths/sizes/SHA-256 (the self-hosted ModelScope repository provides the extracted directory); the upstream source also provides the sherpa-onnx GitHub Release `tar.bz2` archive.
- Sources: default `modelscope` = the project's standalone per-engine ModelScope repositories (revision `master`, public; repository id in each model's `sources.modelscope.repo`); `upstream` = the original upstream ModelScope repositories; `hf` = the `hf-mirror.com` mirror. `sources.modelscope.prefix` in `config/models.json` records each model's subdirectory inside its repository (empty string for the repository root). The old collection repository `PassByYou888/tts-lf-models` is retained as a backup.
- The manifest has two lists: `models` is the default 12-group runtime set (475 files, about 27.8 GiB); `optional_models` holds 43 selectable variant groups (588 files, about 167.1 GiB). Optional groups are skipped by default and are selected by name (`--model <name>` / `--models <name>`) or all at once with `--include-optional`.

## 2. Model manifest (12 runtime groups, about 27.8 GiB)

- **`kokoro` (`models/kokoro`)** — Kokoro-82M v1.1 multilingual ONNX package (release archive `kokoro-multi-lang-v1_1.tar.bz2`, extracted to `kokoro-multi-lang-v1_1/`); upstream (ModelScope / HF mirror): GitHub `k2-fsa/sherpa-onnx` Release `tts-models`; manifest files: 1 tar.bz2 (364,855,331 B) plus the extracted directory; license: Apache-2.0; used by: `kokoro` (enabled); status: verified.
- **`melotts-zh` (`models/melotts-zh`)** — MeloTTS Chinese checkpoint and config; upstream: `myshell-ai/MeloTTS-Chinese` / `myshell-ai/MeloTTS-Chinese`; manifest files: 2 files / 198.1 MB; license: MIT; used by: `melotts` (enabled); status: verified. Optional variant: `melotts-korean` (2 files, 198.2 MB, MIT).
- **`bert-base-multilingual-uncased` (`models/bert-base-multilingual-uncased`)** — BERT multilingual backbone (MeloTTS ZH_MIX_EN and English BERT features); upstream: `AI-ModelScope/bert-base-multilingual-uncased` / `google-bert/bert-base-multilingual-uncased`; manifest files: 6 files / 1284 MB; license: Apache-2.0; used by: `melotts` runtime dependency; status: verified.
- **`bert-base-uncased` (`models/bert-base-uncased`)** — BERT English backbone (MeloTTS English BERT features); upstream: `AI-ModelScope/bert-base-uncased` / `google-bert/bert-base-uncased`; manifest files: 6 files / 840 MB; license: Apache-2.0; used by: `melotts` runtime dependency; status: verified.
- **`gpt-sovits` (`models/gpt-sovits`)** — GPT-SoVITS v2 pretrained weights (including `chinese-roberta-wwm-ext-large`, also used by MeloTTS for the Chinese BERT); upstream: `AI-ModelScope/GPT-SoVITS` / `lj1995/GPT-SoVITS`; manifest files: 10 files / 1242 MB; license: MIT (weights and repository labels; see the upstream card for details); used by: `melotts` runtime dependency and `gpt-sovits` (enabled); status: integrated and GPU-verified. Optional variant group `gpt-sovits-variants` adds 18 files (about 5.2 GiB) covering v2Pro, v3, v4, and v5 pretrained assets plus BigVGAN 24 kHz components.
- **`g2pw-model` (`repos/GPT-SoVITS/GPT_SoVITS/text/G2PWModel`)** — G2PW Chinese grapheme-to-phoneme front-end (including `g2pW.onnx`); self-hosted in `PassByYou888/tts-lf-gpt-sovits` under prefix `G2PWModel`; upstream resource: GPT-SoVITS pretrained dependency / `kamiorinn/g2pw`; manifest files: 7 files / 607.8 MB; license: Apache-2.0 per the upstream model repository; used by: `gpt-sovits`; status: integrated and verified with GPT-SoVITS.
- **`cosyvoice2` (`models/cosyvoice2`)** — CosyVoice2-0.5B (zero-shot cloning); upstream: `iic/CosyVoice2-0.5B` / `FunAudioLLM/CosyVoice2-0.5B`; manifest files: 12 files / 3885 MB; license: Apache-2.0; used by: `cosyvoice2` (enabled); status: integrated and GPU-verified. Optional variant group `cosyvoice2-onnx` adds 3 files (about 746 MB) for the ONNX export components.
- **`indextts2` (`models/indextts2`)** — IndexTTS-2 (emotion/duration-controllable zero-shot cloning); upstream: `IndexTeam/IndexTTS-2` / `IndexTeam/IndexTTS-2`; manifest files: 22 files / 6550 MB, including the four `hf_cache/` auxiliary files; license: code Apache-2.0, weights subject to the Bilibili model license, and the MaskGCT semantic codec auxiliary file is CC-BY-NC-4.0 (non-commercial only); used by: `indextts2` (enabled); status: integrated and GPU-verified with selftest and Python LingoFuse smoke (CUDA GPU, 22050 Hz, duration 5.747 s, synth 34.979 s, RTF 6.086). The worker stages `models/w2v-bert-2.0` under `models/indextts2/hf_cache/w2v-bert-2.0` automatically at startup. Optional variants: `indextts-1.5`, `indextts-2.5`, and `indextts-1`.
- **`spark-tts` (`models/spark-tts`)** — Spark-TTS-0.5B (Qwen2.5 backbone); upstream: `SparkAudio/Spark-TTS-0.5B` / `SparkAudio/Spark-TTS-0.5B`; manifest files: 15 files / 3760 MB; license: **CC-BY-NC-SA-4.0 (non-commercial only)**; used by: `spark-tts` (enabled); status: integrated and GPU-verified. The repository also holds `src/logo/SparkTTS.jpg` (52 KB), which is not required for inference and not in the manifest.
- **`voxcpm2` (`models/voxcpm2`)** — VoxCPM2 (OpenBMB); upstream: `OpenBMB/VoxCPM2` / `OpenBMB/VoxCPM2`; manifest files: 7 files / 4730 MB; license: Apache-2.0; used by: `voxcpm2` (enabled); status: integrated and GPU-verified. Optional variant group `voxcpm-0.5b` adds 6 files (about 1.5 GiB, Apache-2.0).
- **`chatterbox` (`models/chatterbox`)** — Chatterbox Multilingual (Resemble AI); upstream: `ResembleAI/chatterbox` / `ResembleAI/chatterbox`; manifest files: 8 files / 3059 MB; license: MIT; used by: `chatterbox` (enabled); status: integrated and GPU-verified. Optional variant group `chatterbox-original` adds 8 files (about 9.9 GiB, MIT) for the upstream English/multilingual raw weights in a separate directory.
- **`w2v-bert-2.0` (`models/w2v-bert-2.0`)** — w2v-BERT 2.0 acoustic encoder (IndexTTS-2 dependency); upstream: `AI-ModelScope/w2v-bert-2.0` / `facebook/w2v-bert-2.0`; manifest files: 3 files / 2214 MB (runtime subset loaded by transformers); license: MIT; used by: `indextts2` (enabled); status: runtime files ready and GPU-verified through the IndexTTS-2 worker. The full ModelScope repository now contains 7 files, including `configuration.json`, `README.md`, `.gitattributes`, and the alternate `conformer_shaw.pt` weight file; the runtime manifest intentionally keeps only the three files needed by the model loader.

Notes:

- "Manifest files" for both `models` and `optional_models` excludes repository documentation, `configuration.json` (ModelScope metadata), `.gitattributes`, `LICENSE*`, and redundant training-framework weights (TF/Flax/ONNX/CoreML); only weights, configs, tokenizers, and required auxiliary files are kept. Explicit optional groups may include variant-specific ONNX or training components that belong to a named upstream variant.
- A reference copy of `hexgrad/Kokoro-82M-v1.1-zh` PyTorch weights is not loaded by any current adapter and is therefore **not** part of `config/models.json` or `download_models.py`.
- Extra files in a local `models` directory (README, LICENSE, `configuration.json`, TF/Flax weights) are not in the manifest and may be kept locally.
- **Important license notice:** the upstream Spark-TTS README changed its license from Apache-2.0 to **CC-BY-NC-SA-4.0 (non-commercial only)**. `indextts2` weights and the optional `indextts-2.5` weights are subject to a separate Bilibili model license (organizations above the stated monthly/annual revenue threshold need a commercial license; high-risk uses and using the model to improve other AI models are restricted). The `indextts2` `hf_cache/semantic_codec_model.safetensors` from MaskGCT is **CC-BY-NC-4.0 (non-commercial only)**; CAMPPlus is Apache-2.0 and BigVGAN is MIT. `config/service.json`, `THIRD_PARTY_NOTICES.md`, and `config/models.json` reflect these terms. The 2026-12-22 optional additions include `f5-tts-base` under **CC-BY-NC-4.0 (non-commercial only)** and `drama-3` under the Fish Audio Community License (`other` in ModelScope; read the upstream LICENSE before use).

## 2.1 Optional model variant groups (43 groups, 588 files, about 167.1 GiB; selectable, not downloaded by default)

`config/models.json` -> `optional_models` lists the following groups. They are not part of the default runtime download, are not referenced by `config/service.json`, and have not been integrated or runtime-tested in TTS-LF. Each entry gives the destination, size, license note, and self-hosted ModelScope repository:

- **`melotts-korean`** (`models/melotts-korean`) — MeloTTS Korean model (myshell-ai); 2 files, 0.19 GiB; MIT; repository `PassByYou888/tts-lf-melotts` prefix `melotts-korean`.
- **`voxcpm-0.5b`** (`models/voxcpm-0.5b`) — VoxCPM-0.5B (OpenBMB); 6 files, 1.50 GiB; Apache-2.0; repository `PassByYou888/tts-lf-voxcpm2` prefix `voxcpm-0.5b`.
- **`indextts-1.5`** (`models/indextts-1.5`) — IndexTTS-1.5 (bilibili index-tts); 7 files, 3.36 GiB; IndexTTS-1.5 upstream model repository is Apache-2.0; verify the upstream model card before redistribution; repository `PassByYou888/tts-lf-indextts2` prefix `indextts-1.5`.
- **`indextts-2.5`** (`models/indextts-2.5`) — IndexTTS-2.5 (bilibili index-tts); 19 files, 5.11 GiB; Weights are subject to the separate Bilibili Model License; review the upstream LICENSE before use or redistribution; repository `PassByYou888/tts-lf-indextts2` prefix `indextts-2.5`.
- **`gpt-sovits-variants`** (`models/gpt-sovits`) — GPT-SoVITS additional official pretrained variants (v2Pro, v3, v4, v5, BigVGAN); 18 files, 5.20 GiB; Official GPT-SoVITS pretrained weights from the upstream repository; see the upstream model card for details; repository `PassByYou888/tts-lf-gpt-sovits` root.
- **`chatterbox-original`** (`models/chatterbox-original`) — Chatterbox original English/multilingual weights (Resemble AI); 8 files, 9.93 GiB; MIT; repository `PassByYou888/tts-lf-chatterbox` root.
- **`cosyvoice2-onnx`** (`models/cosyvoice2`) — CosyVoice2-0.5B ONNX export components; 3 files, 0.73 GiB; Apache-2.0; repository `PassByYou888/tts-lf-cosyvoice2` root.
- **`melotts-en-base`** (`models/melotts-en-base`) — MeloTTS English (Base); 2 files, 0.19 GiB; MIT; the upstream model card explicitly allows commercial and non-commercial use.; repository `PassByYou888/tts-lf-melotts` prefix `melotts-en-base`.
- **`melotts-en-v2`** (`models/melotts-en-v2`) — MeloTTS English v2; 2 files, 0.19 GiB; MIT; the upstream model card explicitly allows commercial and non-commercial use.; repository `PassByYou888/tts-lf-melotts` prefix `melotts-en-v2`.
- **`indextts-1`** (`models/indextts-1`) — IndexTTS-1 (first generation); 7 files, 2.88 GiB; Apache-2.0 (declared by the upstream model card).; repository `PassByYou888/tts-lf-indextts2` prefix `indextts-1`.
- **`cosyvoice-300m`** (`models/cosyvoice-300m`) — CosyVoice-300M Base; 14 files, 5.36 GiB; Apache-2.0 (FunAudioLLM CosyVoice official repository); the upstream model card does not list a separate license, so the official repository governs.; repository `PassByYou888/tts-lf-cosyvoice2` prefix `cosyvoice-300m`.
- **`cosyvoice-300m-sft`** (`models/cosyvoice-300m-sft`) — CosyVoice-300M-SFT; 15 files, 5.36 GiB; Apache-2.0 (FunAudioLLM CosyVoice official repository); the upstream model card does not list a separate license, so the official repository governs.; repository `PassByYou888/tts-lf-cosyvoice2` prefix `cosyvoice-300m-sft`.
- **`cosyvoice-300m-instruct`** (`models/cosyvoice-300m-instruct`) — CosyVoice-300M-Instruct; 15 files, 5.36 GiB; Apache-2.0 (FunAudioLLM CosyVoice official repository); the upstream model card does not list a separate license, so the official repository governs.; repository `PassByYou888/tts-lf-cosyvoice2` prefix `cosyvoice-300m-instruct`.
- **`f5-tts-base`** (`models/f5-tts-base`) — F5-TTS Base and v1 Base weight bundle; 7 files, 6.28 GiB; CC-BY-NC-4.0 (upstream model card); non-commercial use only; commercial deployment is prohibited.; repository `PassByYou888/tts-lf-f5-tts` prefix `f5-tts-base`.
- **`chatterbox-pt-br`** (`models/chatterbox-pt-br`) — Chatterbox Multilingual Brazilian Portuguese; 4 files, 3.96 GiB; MIT (ResembleAI upstream repository and model card).; repository `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-pt-br`.
- **`chatterbox-es-mx-latam`** (`models/chatterbox-es-mx-latam`) — Chatterbox Multilingual Latin American Spanish; 4 files, 3.96 GiB; MIT (ResembleAI upstream repository and model card).; repository `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-es-mx-latam`.
- **`chatterbox-es-es`** (`models/chatterbox-es-es`) — Chatterbox Multilingual Spain Spanish; 4 files, 3.96 GiB; MIT (ResembleAI upstream repository and model card).; repository `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-es-es`.
- **`chatterbox-pt-pt`** (`models/chatterbox-pt-pt`) — Chatterbox Multilingual European Portuguese; 4 files, 3.96 GiB; MIT (ResembleAI upstream repository and model card).; repository `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-pt-pt`.
- **`chatterbox-hi`** (`models/chatterbox-hi`) — Chatterbox Multilingual Hindi; 4 files, 3.96 GiB; MIT (ResembleAI upstream repository and model card).; repository `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-hi`.
- **`drama-3`** (`models/drama-3`) — Drama-3 speech model (official full weights); 22 files, 38.65 GiB; Fish Audio Community License (upstream license_name=fish-audio-research-license, license_link=LICENSE); read LICENSE before use or redistribution, as it may contain non-commercial or additional terms.; repository `PassByYou888/tts-lf-drama-3` root.
- **`qwen3-tts-12hz-1.7b-base`** (`models/qwen3-tts-12hz-1.7b-base`) — Qwen3-TTS 12Hz 1.7B Base; 10 files, 4.23 GiB; Apache-2.0 (Qwen official model card).; repository `PassByYou888/tts-lf-qwen3-tts-12hz-1.7b-base` root.
- **`qwen3-tts-12hz-1.7b-voicedesign`** (`models/qwen3-tts-12hz-1.7b-voicedesign`) — Qwen3-TTS 12Hz 1.7B VoiceDesign; 10 files, 4.21 GiB; Apache-2.0 (Qwen official model card).; repository `PassByYou888/tts-lf-qwen3-tts-12hz-1.7b-voicedesign` root.
- **`qwen3-tts-12hz-1.7b-customvoice`** (`models/qwen3-tts-12hz-1.7b-customvoice`) — Qwen3-TTS 12Hz 1.7B CustomVoice; 10 files, 4.21 GiB; Apache-2.0 (Qwen official model card).; repository `PassByYou888/tts-lf-qwen3-tts-12hz-1.7b-customvoice` root.
- **`qwen3-tts-12hz-0.6b-base`** (`models/qwen3-tts-12hz-0.6b-base`) — Qwen3-TTS 12Hz 0.6B Base; 10 files, 2.34 GiB; Apache-2.0 (Qwen official model card).; repository `PassByYou888/tts-lf-qwen3-tts-12hz-0.6b-base` root.
- **`qwen3-tts-12hz-0.6b-customvoice`** (`models/qwen3-tts-12hz-0.6b-customvoice`) — Qwen3-TTS 12Hz 0.6B CustomVoice; 10 files, 2.33 GiB; Apache-2.0 (Qwen official model card).; repository `PassByYou888/tts-lf-qwen3-tts-12hz-0.6b-customvoice` root.
- **`qwen3-tts-tokenizer-12hz`** (`models/qwen3-tts-tokenizer-12hz`) — Qwen3-TTS Tokenizer 12Hz; 3 files, 0.64 GiB; Apache-2.0 (Qwen official model card).; repository `PassByYou888/tts-lf-qwen3-tts-tokenizer-12hz` root.
- **`melotts-en`** (`models/melotts-en`) — MeloTTS English (optional variant); 2 files, 0.19 GiB; Upstream: myshell-ai/MeloTTS-English (MIT). Optional variant, not enabled by default.; repository `PassByYou888/tts-lf-melotts` prefix `melotts-en`.
- **`melotts-es`** (`models/melotts-es`) — MeloTTS Spanish (optional variant); 2 files, 0.19 GiB; Upstream: myshell-ai/MeloTTS-Spanish (MIT). Optional variant, not enabled by default.; repository `PassByYou888/tts-lf-melotts` prefix `melotts-es`.
- **`melotts-fr`** (`models/melotts-fr`) — MeloTTS French (optional variant); 2 files, 0.19 GiB; Upstream: myshell-ai/MeloTTS-French (MIT). Optional variant, not enabled by default.; repository `PassByYou888/tts-lf-melotts` prefix `melotts-fr`.
- **`melotts-ja`** (`models/melotts-ja`) — MeloTTS Japanese (optional variant); 2 files, 0.19 GiB; Upstream: myshell-ai/MeloTTS-Japanese (MIT). Optional variant, not enabled by default.; repository `PassByYou888/tts-lf-melotts` prefix `melotts-ja`.
- **`kokoro-v1.0`** (`models/kokoro-v1.0`) — Kokoro v1.0 PyTorch weights (optional variant); 56 files, 0.33 GiB; Upstream: hexgrad/Kokoro-82M (Apache-2.0). Optional variant, not enabled by default.; repository `PassByYou888/tts-lf-kokoro` prefix `kokoro-v1.0`.
- **`kokoro-zh-pth`** (`models/kokoro-zh-pth`) — Kokoro zh-pth PyTorch weights (optional variant); 105 files, 0.35 GiB; Upstream Kokoro-82M-v1.1-zh PyTorch weights (Apache-2.0). Optional variant, not enabled by default.; repository `PassByYou888/tts-lf-kokoro` prefix `kokoro-zh-pth`.
- **`kokoro-zh-v1.1`** (`models/kokoro-zh-v1.1`) — Kokoro zh-v1.1 PyTorch weights (optional variant); 105 files, 0.35 GiB; Upstream Kokoro-82M-v1.1-zh PyTorch weights (Apache-2.0). Optional variant, not enabled by default.; repository `PassByYou888/tts-lf-kokoro` prefix `kokoro-zh-v1.1`.
- **`voxcpm1.5`** (`models/voxcpm1.5`) — VoxCPM 1.5 weights (optional variant); 6 files, 1.82 GiB; Upstream: OpenBMB/VoxCPM1.5 (Apache-2.0). Optional variant, not enabled by default.; repository `PassByYou888/tts-lf-voxcpm2` prefix `voxcpm1.5`.
- **`chatterbox-turbo`** (`models/chatterbox-turbo`) — Chatterbox Turbo weights (optional variant); 11 files, 3.77 GiB; Upstream Chatterbox Turbo variant (MIT). Optional variant, not enabled by default.; repository `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-turbo`.
- **`chatterbox-zh-cmn`** (`models/chatterbox-zh-cmn`) — Chatterbox Mandarin weights (optional variant); 6 files, 3.97 GiB; Upstream Chatterbox Mandarin variant (MIT). Optional variant, not enabled by default.; repository `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-zh-cmn`.
- **`cosyvoice3`** (`models/extended/cosyvoice3`) — Fun-CosyVoice3-0.5B (standalone extended model); 16 files, 9.08 GiB; Upstream: FunAudioLLM/Fun-CosyVoice3-0.5B-2512 (Apache-2.0). Standalone model assets; runtime adapter not yet implemented.; repository `PassByYou888/tts-lf-cosyvoice3` root.
- **`openaudio-s1-mini`** (`models/extended/openaudio-s1-mini`) — OpenAudio S1 Mini (standalone extended model); 5 files, 3.36 GiB; Upstream: OpenAudio S1 Mini. CC-BY-NC-SA-4.0, non-commercial only. Standalone model assets; runtime adapter not yet implemented.; repository `PassByYou888/tts-lf-openaudio-s1-mini` root.
- **`fish-speech-1.5`** (`models/extended/fish-speech-1.5`) — Fish Speech 1.5 (standalone extended model); 5 files, 1.37 GiB; Upstream: Fish Speech 1.5. CC-BY-NC-SA-4.0, non-commercial only. Standalone model assets; runtime adapter not yet implemented.; repository `PassByYou888/tts-lf-fish-speech-1.5` root.
- **`f5-tts`** (`models/extended/f5-tts`) — F5-TTS Emilia-ZH-EN (standalone extended model); 2 files, 1.26 GiB; Upstream: F5-TTS Emilia-ZH-EN. CC-BY-NC-4.0, non-commercial only. Standalone model assets; runtime adapter not yet implemented.; repository `PassByYou888/tts-lf-f5-tts` root.
- **`openvoice-v2`** (`models/extended/openvoice-v2`) — OpenVoice V2 (standalone extended model); 13 files, 0.12 GiB; Upstream: OpenVoice V2 (MIT). Standalone model assets; runtime adapter not yet implemented.; repository `PassByYou888/tts-lf-openvoice-v2` root.
- **`chattts`** (`models/extended/chattts`) — ChatTTS (standalone extended model); 21 files, 2.20 GiB; Upstream ChatTTS model weights: CC-BY-NC-4.0; upstream code: AGPL-3.0. Non-commercial model use only. Standalone model assets; runtime adapter not yet implemented.; repository `PassByYou888/tts-lf-chattts` root.
- **`s2-pro`** (`models/extended/s2-pro`) — Fish Audio S2 Pro (standalone extended model); 9 files, 10.25 GiB; Upstream: Fish Audio S2 Pro. Fish Audio Research License: free for research/non-commercial use; commercial use requires authorization. Standalone model assets; runtime adapter not yet implemented.; repository `PassByYou888/tts-lf-s2-pro` root.

Download one optional group with `python scripts\download_models.py --model melotts-korean` or `python -X utf8 scripts\download_all_tts_models.py --models melotts-korean`. Use `--include-optional` to add every optional group to a download or `--check` run. Optional groups are verified against the default self-hosted ModelScope repositories; `--source upstream` and `--source hf` fallbacks depend on each upstream repository's layout and may not contain every aggregated variant file.

## 3. Download and verify

For a one-command beginner workflow (download all runtime models, then verify them), use `scripts/download_all_tts_models.py`:

```powershell
# Optional: choose the workspace that will hold models and runtime files
$env:TTS_LAB_ROOT = "<tts-workspace>"

# Inspect the runtime model list without downloading
python -X utf8 scripts\download_all_tts_models.py --list

# Download all missing runtime models from the project's ModelScope repositories and verify
python -X utf8 scripts\download_all_tts_models.py

# Verify only (add --hash for full SHA-256)
python -X utf8 scripts\download_all_tts_models.py --check-only
python -X utf8 scripts\download_all_tts_models.py --check-only --hash
```

The underlying manifest-driven helper remains available for direct control:

```powershell
# Offline check (file presence and byte size only)
python scripts\download_models.py --check

# Offline check plus SHA-256
python scripts\download_models.py --check --hash

# Download all missing/damaged files (default: self-hosted per-engine ModelScope repos; .part resume; per-file SHA-256)
python scripts\download_models.py

# Process only selected models
python scripts\download_models.py --model melotts-zh
python scripts\download_models.py --model gpt-sovits,g2pw-model
python scripts\download_models.py --model kokoro,chatterbox --source upstream
python scripts\download_models.py --model kokoro --source hf

# Process an optional variant group, or every optional group
python scripts\download_models.py --model melotts-korean
python scripts\download_models.py --include-optional

# When the data root is not in the default location
set TTS_LAB_ROOT=<tts-workspace>
python scripts\download_models.py --check
```

All repository links, per-engine sizes, and the step-by-step beginner path are collected in [`MODELSCOPE_DOWNLOAD_LINKS.md`](MODELSCOPE_DOWNLOAD_LINKS.md).

- The root wrapper `download_models.py` is equivalent to `scripts/download_models.py`.
- By default both scripts process only the 12 runtime groups in `models`. Names from `optional_models` are accepted by `--model` / `--models`, and `--include-optional` appends all optional groups.
- The downloader depends only on the Python standard library (tested with Python 3.14.7) and supports HTTP Range resume for `.part` files, retries, and post-download SHA-256 checks.
- `--source` defaults to `modelscope` (each model's self-hosted repository, such as `tts-lf-kokoro` and `tts-lf-melotts`); `--source upstream` uses the original ModelScope repositories; `--source hf` uses `hf-mirror.com` (`TTS_MODEL_SOURCE` is also supported). Some small metadata files (such as `tokenizer_config.json`) differ in formatting between HF and ModelScope while remaining semantically equivalent; the downloader warns and keeps them, while mismatch on large weight files is deleted and reported as an error.
- After the first download, run `--check --hash` once and save the output as the machine-local verification baseline.

Validation record (2026-12-22):

- Local full `--check --hash`: 12/12 runtime model groups complete (475 files, about 27.8 GiB), 0 missing, 0 abnormal (126.5 s); every file SHA-256 in the runtime manifest was computed from the local verified copy and written to `config/models.json`. The four added `indextts2` auxiliary files were copied into the local workspace and passed their size and SHA-256 checks.
- Temporary-directory verification: the earlier collection repository `PassByYou888/tts-lf-models` downloaded `melotts-zh` (198.1 MB, about 23 MB/s) and passed SHA-256; after splitting, the public ModelScope API verified all model groups' paths and sizes across the standalone repositories, and local `--check` passed 12/12; `kokoro` (377 files, 406.8 MB, 214.3 s) plus `--check` passed; upstream ModelScope and hf-mirror paths passed.
- G2PW addition: `G2PWModel/` (7 files, 607.8 MB) was uploaded to `PassByYou888/tts-lf-gpt-sovits` and added as the `g2pw-model` manifest group; local `--check` and remote path/size comparison both passed.
- ModelScope repository verification (API, later update): the 12 runtime groups map to 475 files (about 27.8 GiB) and the 43 optional groups map to 588 files (about 167.1 GiB, including the 2026-12-22 and 2026-12-23 completion batches); comparison of every manifest path, byte size, and SHA-256 against the public ModelScope API found 0 missing files and 0 mismatches for the verified runtime and optional groups.

## 4. Relationship with runtime configuration

Enabled engine paths in `config/service.json` (excerpt, Kokoro and MeloTTS examples):

- **`data_root`** — `<tts-workspace>` (overridable by `TTS_LAB_ROOT`).
- **`engines.kokoro.python`** — `${TTS_LAB_ROOT}/envs/sherpa/Scripts/python.exe`.
- **`engines.kokoro.model_dir`** — `${TTS_LAB_ROOT}/models/kokoro/kokoro-multi-lang-v1_1`.
- **`engines.melotts.python`** — `${TTS_LAB_ROOT}/envs/torchbase/Scripts/python.exe`.
- **`engines.melotts.repo_dir`** — `${TTS_LAB_ROOT}/repos/MeloTTS`.
- **`engines.melotts.model_dir`** — `${TTS_LAB_ROOT}/models/melotts-zh`.

MeloTTS worker BERT remapping (`_install_offline_bert` in `src/ttslf/workers/melotts.py`; `models_root` defaults to the parent of `model_dir` and can be overridden by `models_root` / `bert_zh_dir` / `bert_en_dir` / `bert_multilingual_dir` in engine configuration):

- **`bert-base-multilingual-uncased`** — `<models_root>/bert-base-multilingual-uncased`.
- **`bert-base-uncased`** — `<models_root>/bert-base-uncased`.
- **`hfl/chinese-roberta-wwm-ext-large`** — `<models_root>/gpt-sovits/chinese-roberta-wwm-ext-large`.

`config/service.json` currently enables all 8 engines: `kokoro`, `melotts`, `chatterbox`, `voxcpm2`, `spark-tts`, `gpt-sovits`, `cosyvoice2`, and `indextts2`. Each engine's `python` points to an isolated environment: `envs/sherpa`, `envs/torchbase`, `envs/chatterbox`, `envs/voxcpm`, `envs/sparktts`, `envs/gptsovits`, `envs/cosyvoice`, and `envs/indextts`. `tts.list_engines` reports enabled and ready status faithfully.

## 5. Self-hosted ModelScope model repositories (one card per engine/model)

Starting 2026-12-22, TTS-LF organizes ModelScope models as one independent public repository and README model card per TTS engine/model, all on default branch `master`. Each model's `sources.modelscope` in `config/models.json` points to its standalone repository. The old collection repository `PassByYou888/tts-lf-models` is retained as a single-repository backup and SHA-256 reference.

### 5.1 Engine repositories (default source in `config/models.json`)

- <https://www.modelscope.cn/models/PassByYou888/tts-lf-kokoro> — download prefix / contents: root Kokoro-82M v1.1 sherpa-onnx package (including `sherpa-onnx-model-readme.md` preserved from the release archive); subdirectories `kokoro-zh-pth/`, `kokoro-v1.0/`, `kokoro-zh-v1.1/`; manifest model: `kokoro`; optional models: `kokoro-v1.0`, `kokoro-zh-pth`, `kokoro-zh-v1.1`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-melotts> — root MeloTTS Chinese main model; subdirectories `bert-base-multilingual-uncased/`, `bert-base-uncased/`, `melotts-en/`, `melotts-ja/`, `melotts-es/`, `melotts-fr/`, `melotts-korean/`; manifest models: `melotts-zh`, `bert-base-multilingual-uncased`, `bert-base-uncased`; optional models: `melotts-korean`, `melotts-en-base`, `melotts-en-v2`, `melotts-en`, `melotts-es`, `melotts-fr`, `melotts-ja`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-cosyvoice2> — root CosyVoice2-0.5B, including ONNX export files and root `config.json`; manifest model: `cosyvoice2`; optional models: `cosyvoice2-onnx`, `cosyvoice-300m`, `cosyvoice-300m-sft`, `cosyvoice-300m-instruct`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-gpt-sovits> — root GPT-SoVITS v2 pretrained weights plus the added v2Pro, v3, v4, and v5 pretrained assets; subdirectory `G2PWModel/` (Chinese grapheme-to-phoneme front-end); manifest models: `gpt-sovits`, `g2pw-model`; optional model: `gpt-sovits-variants`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-indextts2> — root IndexTTS-2 plus the `hf_cache/` auxiliary files; subdirectories `indextts-1.5/`, `indextts-2.5/`, `w2v-bert-2.0/`; manifest models: `indextts2`, `w2v-bert-2.0`; optional models: `indextts-1.5`, `indextts-2.5`, `indextts-1`. The repository now holds 59 model/config files (about 20.3 GB), including the complete seven-file `w2v-bert-2.0/` mirror.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-spark-tts> — root Spark-TTS-0.5B; manifest model: `spark-tts`. The repository also contains the non-runtime logo asset `src/logo/SparkTTS.jpg`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-voxcpm2> — root VoxCPM2; subdirectories `voxcpm1.5/`, `voxcpm-0.5b/`; manifest model: `voxcpm2`; optional models: `voxcpm-0.5b`, `voxcpm1.5`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-chatterbox> — root Chatterbox Multilingual plus upstream English/multilingual raw weights (`s3gen*.pt/safetensors`, `t3_*.pt/safetensors`, `ve.pt`); subdirectories `chatterbox-turbo/`, `chatterbox-zh-cmn/`; manifest model: `chatterbox`; optional models: `chatterbox-original`, `chatterbox-turbo`, `chatterbox-zh-cmn`, `chatterbox-pt-br`, `chatterbox-es-mx-latam`, `chatterbox-es-es`, `chatterbox-pt-pt`, `chatterbox-hi`.

- File-by-file check: using the public API `https://www.modelscope.cn/api/v1/models/PassByYou888/<repo>/repo/files?Revision=master&Recursive=true`, all files for the 12 runtime groups (475 files) and 43 optional groups (588 files) in `config/models.json` were compared for remote path, byte size, and SHA-256 — 0 missing, 0 mismatches (2026-12-23 verification).
- Download: `download_models.py` defaults to `--source modelscope`, pulling from the repositories above per `config/models.json` with per-file SHA-256 verification; a single repository can also be fetched directly with `modelscope download --model PassByYou888/tts-lf-kokoro --local_dir ./kokoro`.
- Metadata notes: during the 2026-12-22 completion pass, the display name, description, and license metadata for 11 self-hosted repositories were refreshed through the ModelScope Hub API; `tts-lf-s2-pro` keeps an unset license field because its upstream terms are still being confirmed. Official model cards and upstream LICENSE files remain the authoritative license references.

### 5.2 Extended and standalone TTS model repositories

These repositories hold the standalone extended TTS models. Most are listed as optional groups in `config/models.json` (`optional_models`) and download into `models/extended/<name>`; the Qwen3-TTS, Drama-3, and F5-TTS repositories are also optional groups. They have dedicated ModelScope model cards and have not been wired into runtime engine workers or GPU-tested in TTS-LF.

- <https://www.modelscope.cn/models/PassByYou888/tts-lf-cosyvoice3> — optional group `cosyvoice3`; Fun-CosyVoice3-0.5B, 16 files, about 9.08 GiB; Apache-2.0; multilingual cloning across Chinese, English, Cantonese, Japanese, and Korean.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-openaudio-s1-mini> — optional group `openaudio-s1-mini`; OpenAudio S1 Mini, 5 files, about 3.36 GiB; CC-BY-NC-SA-4.0 (non-commercial).
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-fish-speech-1.5> — optional group `fish-speech-1.5`; Fish Speech 1.5, 5 files, about 1.37 GiB; CC-BY-NC-SA-4.0 (non-commercial).
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-f5-tts> — optional groups `f5-tts-base` (F5-TTS Base and v1 Base, 7 files, 6.28 GiB, CC-BY-NC-4.0) and `f5-tts` (F5-TTS Emilia-ZH-EN, 2 files, 1.26 GiB, CC-BY-NC-4.0).
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-openvoice-v2> — optional group `openvoice-v2`; OpenVoice V2, 13 files, about 0.12 GiB; MIT.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-chattts> — optional group `chattts`; ChatTTS, 21 files, about 2.20 GiB; CC-BY-NC-4.0 (model card; upstream code AGPL-3.0).
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-s2-pro> — optional group `s2-pro`; Fish S2 Pro, 9 files, about 10.25 GiB; Fish Audio Research License (research/non-commercial; commercial use requires authorization).
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-drama-3> — optional group `drama-3`; Drama-3 full weights, 22 files, about 38.65 GiB; Fish Audio Community License. Read the upstream LICENSE before any use.
- The Qwen3-TTS 12 Hz family is published as six independent repositories (`tts-lf-qwen3-tts-12hz-1.7b-base`, `tts-lf-qwen3-tts-12hz-1.7b-voicedesign`, `tts-lf-qwen3-tts-12hz-1.7b-customvoice`, `tts-lf-qwen3-tts-12hz-0.6b-base`, `tts-lf-qwen3-tts-12hz-0.6b-customvoice`, `tts-lf-qwen3-tts-tokenizer-12hz`), all Apache-2.0 and listed as optional groups.

### 5.3 Old collection repository

- `PassByYou888/tts-lf-models` (public): single-repository backup of the 11 model groups (514 files, 32,814,147,198 B), including the root README model card, `SHA256SUMS.txt`, and `manifest.json`. Retained but no longer the default download source.
- Model upload and verification records are documented in the project knowledge base WorkLogs for 2026-12-21 and 2026-12-22.

### 5.4 Runtime enabled status (2026-12-23 verified on the local data directory)

- All eight engines are enabled and verified: `kokoro`, `melotts`, `chatterbox`, `voxcpm2`, `spark-tts`, `gpt-sovits`, `cosyvoice2`, and `indextts2`. All local models come from `<tts-workspace>/models` (copies downloaded from the self-hosted ModelScope repositories described by `config/models.json`), and all eight passed `tts_lf_service.py --selftest --engine <id>` plus the Python LingoFuse client smoke test.
- `indextts2` integration: upstream source is vendored under `engines/index-tts/`, the service adapter is `src/ttslf/workers/indextts.py`, and the tested Python 3.11 environment is documented in `requirements/engine-indextts2-py311.txt` (torch 2.6.0+cu124, transformers 4.51.3, wetext, descript-audiotools, etc.). The worker stages `models/w2v-bert-2.0` under `models/indextts2/hf_cache/w2v-bert-2.0` automatically at startup. Verified metrics: 22050 Hz, duration 5.747 s, synth 34.979 s, RTF 6.086, cold start about 158 s.
- The runtime `indextts2` group has 22 files including `hf_cache/semantic_codec_model.safetensors`, `hf_cache/campplus_cn_common.bin`, `hf_cache/bigvgan/config.json`, and `hf_cache/bigvgan/bigvgan_generator.pt`; local `--check` passes 12/12 after adding those four auxiliary files and `w2v-bert-2.0`.
- The GPT-SoVITS Chinese G2PW pinyin resource is part of `PassByYou888/tts-lf-gpt-sovits` under `G2PWModel/` and manifest group `g2pw-model`; its 7 files (about 607.8 MB) are placed at `<tts-workspace>/repos/GPT-SoVITS/GPT_SoVITS/text/G2PWModel`.
- Per-engine Python LingoFuse client smoke logs are archived in `source-data/lingofuse_smoke/` (8/8 PASS, summarized in `SMOKE_SUMMARY.txt`).
- GPU memory: on the 24 GB CUDA GPU, seven resident workers used about 20.6 GiB and loading all eight together exceeded VRAM; each engine passes individually. Use a 32 GB+ GPU for all eight resident workers, or separate service configurations for memory-heavy engines.
