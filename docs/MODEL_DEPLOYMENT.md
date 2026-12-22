# TTS-LF Model Deployment Guide (MODEL_DEPLOYMENT)

TTS-LF model weights are **not stored in the Git repository**. The repository stores only `config/models.json` (manifest), `docs/MODEL_DEPLOYMENT.md` (this file), `docs/MODELSCOPE_DOWNLOAD_LINKS.md` (all repository links and the beginner guide), and the downloaders `scripts/download_models.py` and `scripts/download_all_tts_models.py`.

## 1. Directory and configuration conventions

- The data root `<TTS_LAB_ROOT>` defaults to `data_root` in `config/service.json` (for example `<tts-workspace>`) and can be overridden by the `TTS_LAB_ROOT` environment variable.
- Each model is placed at `<TTS_LAB_ROOT>/models/<name>`, matching `${TTS_LAB_ROOT}/models/...` in `config/service.json`.
- Each file entry in `config/models.json` records `path`, `size`, and `sha256`, based on the copy downloaded from ModelScope and verified during project validation. `kokoro` records all 377 extracted files' paths/sizes/SHA-256 (the self-hosted ModelScope repository provides the extracted directory); the upstream source also provides the sherpa-onnx GitHub Release `tar.bz2` archive.
- Sources: default `modelscope` = the project's standalone per-engine ModelScope repositories (revision `master`, public; repository id in each model's `sources.modelscope.repo`); `upstream` = the original upstream ModelScope repositories; `hf` = the `hf-mirror.com` mirror. `sources.modelscope.prefix` in `config/models.json` records each model's subdirectory inside its repository (empty string for the repository root). The old collection repository `PassByYou888/tts-lf-models` is retained as a backup.

## 2. Model manifest (12 groups, about 27.2 GiB)

- **`kokoro` (`models/kokoro`)** — Kokoro-82M v1.1 multilingual ONNX package (release archive `kokoro-multi-lang-v1_1.tar.bz2`, extracted to `kokoro-multi-lang-v1_1/`); upstream (ModelScope / HF mirror): GitHub `k2-fsa/sherpa-onnx` Release `tts-models`; manifest files: 1 tar.bz2 (364,855,331 B) plus the extracted directory; license: Apache-2.0; used by: `kokoro` (enabled); status: verified.
- **`melotts-zh` (`models/melotts-zh`)** — MeloTTS Chinese checkpoint and config; upstream: `myshell-ai/MeloTTS-Chinese` / `myshell-ai/MeloTTS-Chinese`; manifest files: 2 files / 198.1 MB; license: MIT; used by: `melotts` (enabled); status: verified.
- **`bert-base-multilingual-uncased` (`models/bert-base-multilingual-uncased`)** — BERT multilingual backbone (MeloTTS ZH_MIX_EN and English BERT features); upstream: `AI-ModelScope/bert-base-multilingual-uncased` / `google-bert/bert-base-multilingual-uncased`; manifest files: 6 files / 1284 MB; license: Apache-2.0; used by: `melotts` runtime dependency; status: verified.
- **`bert-base-uncased` (`models/bert-base-uncased`)** — BERT English backbone (MeloTTS English BERT features); upstream: `AI-ModelScope/bert-base-uncased` / `google-bert/bert-base-uncased`; manifest files: 6 files / 840 MB; license: Apache-2.0; used by: `melotts` runtime dependency; status: verified.
- **`gpt-sovits` (`models/gpt-sovits`)** — GPT-SoVITS v2 pretrained weights (including `chinese-roberta-wwm-ext-large`, also used by MeloTTS for the Chinese BERT); upstream: `AI-ModelScope/GPT-SoVITS` / `lj1995/GPT-SoVITS`; manifest files: 10 files / 1242 MB; license: MIT (weights and repository labels; see the upstream card for details); used by: `melotts` runtime dependency and `gpt-sovits` (enabled); status: integrated and GPU-verified.
- **`g2pw-model` (`repos/GPT-SoVITS/GPT_SoVITS/text/G2PWModel`)** — G2PW Chinese grapheme-to-phoneme front-end (including `g2pW.onnx`); self-hosted in `PassByYou888/tts-lf-gpt-sovits` under prefix `G2PWModel`; upstream resource: GPT-SoVITS pretrained dependency / `kamiorinn/g2pw`; manifest files: 7 files / 607.8 MB; license: Apache-2.0 per the upstream model repository; used by: `gpt-sovits`; status: integrated and verified with GPT-SoVITS.
- **`cosyvoice2` (`models/cosyvoice2`)** — CosyVoice2-0.5B (zero-shot cloning); upstream: `iic/CosyVoice2-0.5B` / `FunAudioLLM/CosyVoice2-0.5B`; manifest files: 12 files / 3885 MB; license: Apache-2.0; used by: `cosyvoice2` (enabled); status: integrated and GPU-verified.
- **`indextts2` (`models/indextts2`)** — IndexTTS-2 (emotion/duration-controllable zero-shot cloning); upstream: `IndexTeam/IndexTTS-2` / `IndexTeam/IndexTTS-2`; manifest files: 18 files / 5622 MB; license: code Apache-2.0; weights subject to the Bilibili model license; used by: `indextts2` (disabled); status: auxiliary files missing, not enabled.
- **`spark-tts` (`models/spark-tts`)** — Spark-TTS-0.5B (Qwen2.5 backbone); upstream: `SparkAudio/Spark-TTS-0.5B` / `SparkAudio/Spark-TTS-0.5B`; manifest files: 15 files / 3760 MB; license: **CC-BY-NC-SA-4.0 (non-commercial only)**; used by: `spark-tts` (enabled); status: integrated and GPU-verified.
- **`voxcpm2` (`models/voxcpm2`)** — VoxCPM2 (OpenBMB); upstream: `OpenBMB/VoxCPM2` / `OpenBMB/VoxCPM2`; manifest files: 7 files / 4730 MB; license: Apache-2.0; used by: `voxcpm2` (enabled); status: integrated and GPU-verified.
- **`chatterbox` (`models/chatterbox`)** — Chatterbox Multilingual (Resemble AI); upstream: `ResembleAI/chatterbox` / `ResembleAI/chatterbox`; manifest files: 8 files / 3059 MB; license: MIT; used by: `chatterbox` (enabled); status: integrated and GPU-verified.
- **`w2v-bert-2.0` (`models/w2v-bert-2.0`)** — w2v-BERT 2.0 acoustic encoder (IndexTTS-2 dependency); upstream: `AI-ModelScope/w2v-bert-2.0` / `facebook/w2v-bert-2.0`; manifest files: 3 files / 2214 MB; license: MIT; used by: `indextts2` dependency; status: model ready, engine not integrated.

Notes:

- "Manifest files" excludes `configuration.json` (ModelScope metadata), `.gitattributes`, `README.md`, `LICENSE*`, and redundant training-framework weights (TF/Flax/ONNX/CoreML); only weights, configs, tokenizers, and required auxiliary files are kept.
- A reference copy of `hexgrad/Kokoro-82M-v1.1-zh` PyTorch weights is not loaded by any current adapter and is therefore **not** part of `config/models.json` or `download_models.py`.
- Extra files in a local `models` directory (README, LICENSE, `configuration.json`, TF/Flax weights) are not in the manifest and may be kept locally.
- **Important license notice:** the upstream Spark-TTS README changed its license from Apache-2.0 to **CC-BY-NC-SA-4.0 (non-commercial only)**. `indextts2` weights are subject to a separate Bilibili model license (organizations above the stated monthly/annual revenue threshold need a commercial license; high-risk uses and using the model to improve other AI models are restricted). `config/service.json` and `THIRD_PARTY_NOTICES.md` reflect these terms.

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

# When the data root is not in the default location
set TTS_LAB_ROOT=<tts-workspace>
python scripts\download_models.py --check
```

All repository links, per-engine sizes, and the step-by-step beginner path are collected in [`MODELSCOPE_DOWNLOAD_LINKS.md`](MODELSCOPE_DOWNLOAD_LINKS.md).

- The root wrapper `download_models.py` is equivalent to `scripts/download_models.py`.
- The downloader depends only on the Python standard library (tested with Python 3.14.7) and supports HTTP Range resume for `.part` files, retries, and post-download SHA-256 checks.
- `--source` defaults to `modelscope` (each model's self-hosted repository, such as `tts-lf-kokoro` and `tts-lf-melotts`); `--source upstream` uses the original ModelScope repositories; `--source hf` uses `hf-mirror.com` (`TTS_MODEL_SOURCE` is also supported). Some small metadata files (such as `tokenizer_config.json`) differ in formatting between HF and ModelScope while remaining semantically equivalent; the downloader warns and keeps them, while mismatch on large weight files is deleted and reported as an error.
- After the first download, run `--check --hash` once and save the output as the machine-local verification baseline.

Validation record (2026-12-22):

- Local full `--check`: 12/12 model groups complete, 0 missing, 0 abnormal; every file SHA-256 in the manifest was computed from the local verified copy and written to `config/models.json`.
- Temporary-directory verification: the earlier collection repository `PassByYou888/tts-lf-models` downloaded `melotts-zh` (198.1 MB, about 23 MB/s) and passed SHA-256; after splitting, the public ModelScope API verified all 12 model groups' paths and sizes across 8 standalone repositories (12/12 passed), and local `--check` passed 12/12; `kokoro` (377 files, 406.8 MB, 214.3 s) plus `--check` passed; upstream ModelScope and hf-mirror paths passed.
- G2PW addition: `G2PWModel/` (7 files, 607.8 MB) was uploaded to `PassByYou888/tts-lf-gpt-sovits` and added as the `g2pw-model` manifest group; local `--check` and remote path/size comparison both passed.
- ModelScope repository verification (API): the 12 manifest groups map to 471 files, total about 27.2 GiB; comparison with the local manifest found 0 missing, 0 extra, 0 size mismatches. Public byte-range probes of the largest file in every engine repository returned HTTP 206.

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

`config/service.json` currently enables 7 engines: `kokoro`, `melotts`, `chatterbox`, `voxcpm2`, `spark-tts`, `gpt-sovits`, and `cosyvoice2`; only `indextts2` has `enabled=false` (missing auxiliary files; see §5.4). Each engine's `python` points to an isolated environment: `envs/sherpa`, `envs/torchbase`, `envs/chatterbox`, `envs/voxcpm`, `envs/sparktts`, `envs/gptsovits`, and `envs/cosyvoice`. `tts.list_engines` reports enabled and ready status faithfully.

## 5. Self-hosted ModelScope model repositories (one card per engine/model)

Starting 2026-12-22, TTS-LF organizes ModelScope models as one independent public repository and README model card per TTS engine/model, all on default branch `master`. Each model's `sources.modelscope` in `config/models.json` points to its standalone repository. The old collection repository `PassByYou888/tts-lf-models` is retained as a single-repository backup and SHA-256 reference.

### 5.1 Engine repositories (default source in `config/models.json`)

- <https://www.modelscope.cn/models/PassByYou888/tts-lf-kokoro> — download prefix / contents: root Kokoro-82M v1.1 sherpa-onnx package (including `sherpa-onnx-model-readme.md` preserved from the release archive); subdirectories `kokoro-zh-pth/`, `kokoro-v1.0/`, `kokoro-zh-v1.1/`; manifest model: `kokoro`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-melotts> — root MeloTTS Chinese main model; subdirectories `bert-base-multilingual-uncased/`, `bert-base-uncased/`, `melotts-en/`, `melotts-ja/`, `melotts-es/`, `melotts-fr/`; manifest models: `melotts-zh`, `bert-base-multilingual-uncased`, `bert-base-uncased`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-cosyvoice2> — root CosyVoice2-0.5B; manifest model: `cosyvoice2`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-gpt-sovits> — root GPT-SoVITS v2 pretrained weights; subdirectory `G2PWModel/` (Chinese grapheme-to-phoneme front-end); manifest models: `gpt-sovits`, `g2pw-model`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-indextts2> — root IndexTTS-2; subdirectory `w2v-bert-2.0/`; manifest models: `indextts2`, `w2v-bert-2.0`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-spark-tts> — root Spark-TTS-0.5B; manifest model: `spark-tts`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-voxcpm2> — root VoxCPM2; subdirectory `voxcpm1.5/`; manifest model: `voxcpm2`.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-chatterbox> — root Chatterbox Multilingual; subdirectories `chatterbox-turbo/`, `chatterbox-zh-cmn/`; manifest model: `chatterbox`.

- File-by-file check: using the public API `https://www.modelscope.cn/api/v1/models/PassByYou888/<repo>/repo/files?Revision=master&Recursive=true`, all files for the 12 model groups in `config/models.json` were compared for remote path and byte size — 0 missing, 0 size mismatches (12/12 passed).
- Download: `download_models.py` defaults to `--source modelscope`, pulling from the repositories above per `config/models.json` with per-file SHA-256 verification; a single repository can also be fetched directly with `modelscope download --model PassByYou888/tts-lf-kokoro --local_dir ./kokoro`.
- Metadata notes: the ModelScope `license` field for `tts-lf-indextts2` and `tts-lf-spark-tts` could not be written because the CLI lacked a `license_name` parameter for `license=other`; `tts-lf-s2-pro` has a similar `other` license category. These repositories are uploaded, but official model cards and upstream LICENSE files remain the authoritative license references.

### 5.2 Extended popular TTS model repositories (2026-12-22, not yet in the runtime manifest)

The following models were first downloaded from ModelScope upstream into a local `<models>/extra/<name>` directory, then uploaded unchanged to independent `PassByYou888` repositories with dedicated model cards. They are not yet in `config/models.json` and have not been adapted or GPU-tested in TTS-LF:

- <https://www.modelscope.cn/models/PassByYou888/tts-lf-cosyvoice3> — upstream: `FunAudioLLM/Fun-CosyVoice3-0.5B-2512`; contents/languages: Fun-CosyVoice3-0.5B (llm/flow/hift/campplus/onnx, etc.); multilingual cloning across Chinese, English, Cantonese, Japanese, and Korean; about 9.1 GiB; license: upstream FunAudioLLM repository Apache-2.0 (README follows upstream terms).
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-openaudio-s1-mini> — upstream: `fishaudio/openaudio-s1-mini`; contents/languages: OpenAudio S1 Mini (`model.pth` + `codec.pth`, etc.); 13 languages; about 3.4 GiB; license: CC-BY-NC-SA-4.0 (non-commercial).
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-fish-speech-1.5> — upstream: `fishaudio/fish-speech-1.5`; contents/languages: Fish Speech 1.5 (`model.pth` + Firefly GAN codec); multilingual; about 1.4 GiB; license: CC-BY-NC-SA-4.0 (non-commercial).
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-f5-tts> — upstream: `SWivid/F5-TTS_Emilia-ZH-EN`; contents/languages: F5-TTS (`model_1250000.safetensors` + vocab); Chinese/English zero-shot cloning; about 1.3 GiB; license: CC-BY-NC-4.0 (non-commercial).
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-openvoice-v2> — upstream: `myshell-ai/OpenVoiceV2`; contents/languages: `base_speakers/` + `converter/`; multilingual tone-color conversion; about 125 MB; license: MIT.
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-chattts> — upstream: `AI-ModelScope/ChatTTS`; contents/languages: ChatTTS (`asset/` + `config/`); conversational Chinese/English TTS; about 2.2 GiB; license: CC-BY-NC-4.0 per the model card (upstream code AGPL-3.0).
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-s2-pro> — upstream: `fishaudio/s2-pro`; contents/languages: Fish S2 Pro (two model shards + 1.87 GB codec + tokenizer); high-expressiveness multilingual; about 10.3 GiB; license: Fish Audio Research License (free for research/non-commercial; commercial use requires authorization).

### 5.3 Old collection repository

- `PassByYou888/tts-lf-models` (public): single-repository backup of the 11 model groups (514 files, 32,814,147,198 B), including the root README model card, `SHA256SUMS.txt`, and `manifest.json`. Retained but no longer the default download source.
- Model upload and verification records are documented in the project knowledge base WorkLogs for 2026-12-21 and 2026-12-22.

### 5.4 Runtime enabled status (2026-12-22 verified on the local data directory)

- Seven engines verified and enabled: `kokoro`, `melotts`, `chatterbox`, `voxcpm2`, `spark-tts`, `gpt-sovits`, and `cosyvoice2`. All local models come from `<tts-workspace>/models` (copies downloaded from the self-hosted ModelScope repositories described by `config/models.json`), and all 7 passed `tts_lf_service.py --selftest --engine <id>` plus the Python LingoFuse client integration test.
- `indextts2` remains `enabled=false`: besides the main model and `w2v-bert-2.0`, its `ensure_models_available()` also requires `hf_cache/semantic_codec_model.safetensors`, `hf_cache/campplus_cn_common.bin`, `hf_cache/bigvgan/config.json`, and `hf_cache/bigvgan/bigvgan_generator.pt`; these files are not local and are not in `PassByYou888/tts-lf-indextts2` or the old collection repository `PassByYou888/tts-lf-models`. Per the rule that missing models are downloaded only from self-hosted repositories, the engine stays disabled and no third-party download is attempted.
- The GPT-SoVITS Chinese G2PW pinyin resource is now part of the self-hosted repository `PassByYou888/tts-lf-gpt-sovits` under `G2PWModel/` and the manifest model group `g2pw-model`. The downloader places its 7 files (about 607.8 MB, including `g2pW.onnx`) at `<tts-workspace>/repos/GPT-SoVITS/GPT_SoVITS/text/G2PWModel`, matching the runtime path expected by the adapter. The upstream source of this resource is the GPT-SoVITS pretrained dependency / `kamiorinn/g2pw`; see `THIRD_PARTY_NOTICES.md` for attribution.
- Per-engine Python LingoFuse client smoke logs are archived in `source-data/lingofuse_smoke/` (7/7 PASS, summarized in `SMOKE_SUMMARY.txt`).