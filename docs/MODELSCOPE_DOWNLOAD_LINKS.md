# TTS-LF ModelScope Download Links and Beginner Guide

This page is the single entry point for downloading TTS-LF model weights and for finding every ModelScope repository referenced by the project.

All model weights live outside Git. They are published on the project's ModelScope profile:

<https://www.modelscope.cn/models/PassByYou888>

The repository includes a Python downloader that reads [`config/models.json`](../config/models.json) and downloads the required runtime files, with resume support and SHA-256 verification. The manifest also carries an `optional_models` list of selectable variant weights that are skipped unless requested.

## 1. Quick path for first-time users

### Step 1: Install the prerequisites

- Windows x64.
- Git.
- Python 3.10 or newer for the downloader and service. Python 3.11 is used for the engine virtual environments.
- At least 30 GB free disk space for all runtime model files (about 27.8 GiB). Optional variants add up to about 128.1 GiB if selected. A full installation with engine environments should reserve at least 180 GB.

### Step 2: Clone the repository

```powershell
git clone https://gitee.com/passbyyou888/TTS-LF.git
cd TTS-LF
```

### Step 3: Choose a TTS-LF workspace

Set `TTS_LAB_ROOT` to a folder that will hold the downloaded models and runtime files:

```powershell
$env:TTS_LAB_ROOT = "<tts-workspace>"
```

If `TTS_LAB_ROOT` is not set, the downloader uses `data_root` from `config/service.json`; when that value is also empty, it falls back to the repository's `data` directory. For a normal installation, setting `TTS_LAB_ROOT` is the clearest choice.

### Step 4: Inspect the model list

```powershell
python -X utf8 scripts\download_all_tts_models.py --list
```

This prints every runtime model group, its ModelScope repository, destination prefix, file count, and size, followed by the optional model variant groups. It does not download anything.

### Step 5: Download every runtime model automatically

```powershell
python -X utf8 scripts\download_all_tts_models.py
```

What this command does:

1. Downloads all missing files from the self-hosted ModelScope repositories listed in `config/models.json`.
2. Stores each model in the exact directory expected by `config/service.json`.
3. Resumes interrupted `.part` downloads using HTTP Range requests.
4. Verifies every downloaded file's SHA-256 hash.
5. Runs a final completeness check for all 12 runtime model groups.

The current runtime manifest contains **475 files, about 27.8 GiB**. Optional variants (26 groups, 220 files, about 128.1 GiB) are listed under `optional_models` and are not downloaded by the default command. The downloader depends only on the Python standard library; it does not require the ModelScope Python package.

### Step 6: Verify the local model tree

```powershell
python -X utf8 scripts\download_all_tts_models.py --check-only
```

For a slower, full SHA-256 verification:

```powershell
python -X utf8 scripts\download_all_tts_models.py --check-only --hash
```

### Step 7: Download selected models only

```powershell
python -X utf8 scripts\download_all_tts_models.py --models kokoro
python -X utf8 scripts\download_all_tts_models.py --models melotts-zh,bert-base-uncased
python -X utf8 scripts\download_all_tts_models.py --models gpt-sovits,g2pw-model
python -X utf8 scripts\download_all_tts_models.py --models melotts-korean
python -X utf8 scripts\download_all_tts_models.py --models qwen3-tts-12hz-1.7b-base
python -X utf8 scripts\download_all_tts_models.py --include-optional
```

Model names are the `name` values in `models` or `optional_models` in `config/models.json`. `--include-optional` adds every optional group to the selection.

### Step 8: Continue with the runtime setup

After the models are complete, prepare the engine environments and start the service as described in [`BUILD_AND_RUN.md`](BUILD_AND_RUN.md).

## 2. Runtime model repositories on ModelScope

The project hosts one public ModelScope repository per TTS engine. Every repository uses the `master` revision and is publicly readable without a ModelScope account.

### Kokoro

- Repository: <https://www.modelscope.cn/models/PassByYou888/tts-lf-kokoro>
- Engine status: enabled and verified.
- Manifest model groups: `kokoro`.
- Runtime contents: Kokoro-82M v1.1 sherpa-onnx package, 377 manifest files, about 406.8 MB.
- The repository also keeps the upstream variants `kokoro-zh-pth`, `kokoro-v1.0`, and `kokoro-zh-v1.1`; they are not part of the default runtime manifest.

### MeloTTS

- Repository: <https://www.modelscope.cn/models/PassByYou888/tts-lf-melotts>
- Engine status: enabled and verified.
- Manifest model groups: `melotts-zh`, `bert-base-multilingual-uncased`, `bert-base-uncased`.
- Runtime contents: Chinese MeloTTS checkpoint and config, plus the two BERT backbones; 14 manifest files in total, about 2.3 GB.
- The repository also keeps the English, Japanese, Spanish, French, and Korean MeloTTS variants. Korean is selectable as optional group `melotts-korean` (2 manifest files, 198.2 MB, directory `models/melotts-korean`); the extension batch adds English optional groups `melotts-en-base` and `melotts-en-v2` (2 manifest files each, about 0.19 GiB each, directory `models/melotts-en-base` and `models/melotts-en-v2`).

### GPT-SoVITS

- Repository: <https://www.modelscope.cn/models/PassByYou888/tts-lf-gpt-sovits>
- Engine status: enabled and verified.
- Manifest model groups: `gpt-sovits`, `g2pw-model`.
- Runtime contents: GPT-SoVITS v2 pretrained weights and the G2PW Chinese grapheme-to-phoneme resource; 17 manifest files in total, about 1.8 GB.
- Optional variant group `gpt-sovits-variants` (18 files, about 5.2 GiB) adds the official v2Pro, v3, v4, and v5 pretrained files and BigVGAN 24 kHz assets into `models/gpt-sovits`.
- `g2pw-model` is stored under `G2PWModel/` in this repository and is placed at `repos/GPT-SoVITS/GPT_SoVITS/text/G2PWModel` by the downloader. It is required for Chinese synthesis with GPT-SoVITS.

### CosyVoice2

- Repository: <https://www.modelscope.cn/models/PassByYou888/tts-lf-cosyvoice2>
- Engine status: enabled and verified.
- Manifest model group: `cosyvoice2`.
- Runtime contents: CosyVoice2-0.5B, 12 manifest files, about 3.8 GB.
- Optional variant group `cosyvoice2-onnx` (3 files, about 746 MB) adds `config.json`, `flow.decoder.estimator.fp32.onnx`, and `speech_tokenizer_v2.batch.onnx` into `models/cosyvoice2`.
- The extension batch adds optional groups `cosyvoice-300m` (14 files, 5.36 GiB), `cosyvoice-300m-sft` (15 files, 5.36 GiB), and `cosyvoice-300m-instruct` (15 files, 5.36 GiB), all Apache-2.0, in their own `models/<group>` directories.

### IndexTTS-2

- Repository: <https://www.modelscope.cn/models/PassByYou888/tts-lf-indextts2>
- Engine status: registered but disabled by default.
- Manifest model groups: `indextts2`, `w2v-bert-2.0`.
- Runtime contents: IndexTTS-2 main model plus the four `hf_cache/` auxiliary files (22 files, about 6.1 GB), and the runtime w2v-BERT 2.0 subset (3 files, about 2.2 GB).
- Auxiliary files are now published in the self-hosted repository and included in the manifest: `hf_cache/semantic_codec_model.safetensors`, `hf_cache/campplus_cn_common.bin`, `hf_cache/bigvgan/config.json`, and `hf_cache/bigvgan/bigvgan_generator.pt`. The engine remains `enabled=false` pending worker and environment integration; no `indextts` worker exists in this repository yet, and `w2v-bert-2.0` will need to be staged under `models/indextts2/hf_cache/w2v-bert-2.0` when the engine is integrated.
- Optional variants: `indextts-1.5` (7 files, about 3.4 GiB, Apache-2.0), `indextts-2.5` (19 files, about 5.1 GiB, Bilibili model license for weights), and the extension group `indextts-1` (7 files, about 2.88 GiB, Apache-2.0). The repository also mirrors the full seven-file `w2v-bert-2.0/` upstream tree.
- License note: the `indextts2` auxiliary `semantic_codec_model.safetensors` from MaskGCT is CC-BY-NC-4.0 (non-commercial only); CAMPPlus is Apache-2.0 and BigVGAN is MIT.

### Spark-TTS

- Repository: <https://www.modelscope.cn/models/PassByYou888/tts-lf-spark-tts>
- Engine status: enabled and verified.
- Manifest model group: `spark-tts`.
- Runtime contents: Spark-TTS-0.5B, 15 manifest files, about 3.7 GB. The repository also contains `src/logo/SparkTTS.jpg`, which is not required for inference and not in the manifest.
- License note: Spark-TTS weights are published under CC-BY-NC-SA-4.0, non-commercial use only.

### VoxCPM2

- Repository: <https://www.modelscope.cn/models/PassByYou888/tts-lf-voxcpm2>
- Engine status: enabled and verified.
- Manifest model group: `voxcpm2`.
- Runtime contents: VoxCPM2, 7 manifest files, about 4.6 GB.
- The repository also keeps a `voxcpm1.5/` variant and an optional `voxcpm-0.5b` variant (6 manifest files, about 1.5 GiB, Apache-2.0). Neither is part of the default runtime set.

### Chatterbox

- Repository: <https://www.modelscope.cn/models/PassByYou888/tts-lf-chatterbox>
- Engine status: enabled and verified.
- Manifest model group: `chatterbox`.
- Runtime contents: Chatterbox Multilingual, 8 manifest files, about 3.0 GB.
- Optional variant group `chatterbox-original` (8 files, about 9.9 GiB, MIT) publishes the upstream English/multilingual raw weights in the separate directory `models/chatterbox-original`.
- The extension batch adds five MIT-licensed multilingual optional groups: `chatterbox-pt-br`, `chatterbox-es-mx-latam`, `chatterbox-es-es`, `chatterbox-pt-pt`, and `chatterbox-hi` (4 files each, about 3.96 GiB each).
- The repository also keeps `chatterbox-turbo/` and `chatterbox-zh-cmn/` variants that are not part of the default runtime manifest.

## 3. Complete runtime manifest coverage

The default download source is the self-hosted repositories above. The 12 manifest model groups are:

- `kokoro` → `PassByYou888/tts-lf-kokoro`
- `melotts-zh` → `PassByYou888/tts-lf-melotts`
- `bert-base-multilingual-uncased` → `PassByYou888/tts-lf-melotts` prefix `bert-base-multilingual-uncased`
- `bert-base-uncased` → `PassByYou888/tts-lf-melotts` prefix `bert-base-uncased`
- `gpt-sovits` → `PassByYou888/tts-lf-gpt-sovits`
- `g2pw-model` → `PassByYou888/tts-lf-gpt-sovits` prefix `G2PWModel`
- `cosyvoice2` → `PassByYou888/tts-lf-cosyvoice2`
- `indextts2` → `PassByYou888/tts-lf-indextts2`
- `spark-tts` → `PassByYou888/tts-lf-spark-tts`
- `voxcpm2` → `PassByYou888/tts-lf-voxcpm2`
- `chatterbox` → `PassByYou888/tts-lf-chatterbox`
- `w2v-bert-2.0` → `PassByYou888/tts-lf-indextts2` prefix `w2v-bert-2.0`

All model files required by the seven enabled engines are now covered by these repositories and by `config/models.json`. The `indextts2` repository is public and its published files, including the four `hf_cache/` auxiliary files, are complete according to the manifest; the engine itself remains disabled pending worker and environment integration.

Optional variant groups in `optional_models` (not downloaded by default):

- `melotts-korean` → `PassByYou888/tts-lf-melotts` prefix `melotts-korean`
- `voxcpm-0.5b` → `PassByYou888/tts-lf-voxcpm2` prefix `voxcpm-0.5b`
- `indextts-1.5` → `PassByYou888/tts-lf-indextts2` prefix `indextts-1.5`
- `indextts-2.5` → `PassByYou888/tts-lf-indextts2` prefix `indextts-2.5`
- `gpt-sovits-variants` → `PassByYou888/tts-lf-gpt-sovits` root
- `chatterbox-original` → `PassByYou888/tts-lf-chatterbox` root
- `cosyvoice2-onnx` → `PassByYou888/tts-lf-cosyvoice2` root
- `melotts-en-base` → `PassByYou888/tts-lf-melotts` prefix `melotts-en-base`
- `melotts-en-v2` → `PassByYou888/tts-lf-melotts` prefix `melotts-en-v2`
- `indextts-1` → `PassByYou888/tts-lf-indextts2` prefix `indextts-1`
- `cosyvoice-300m` → `PassByYou888/tts-lf-cosyvoice2` prefix `cosyvoice-300m`
- `cosyvoice-300m-sft` → `PassByYou888/tts-lf-cosyvoice2` prefix `cosyvoice-300m-sft`
- `cosyvoice-300m-instruct` → `PassByYou888/tts-lf-cosyvoice2` prefix `cosyvoice-300m-instruct`
- `f5-tts-base` → `PassByYou888/tts-lf-f5-tts` prefix `f5-tts-base`
- `chatterbox-pt-br` → `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-pt-br`
- `chatterbox-es-mx-latam` → `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-es-mx-latam`
- `chatterbox-es-es` → `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-es-es`
- `chatterbox-pt-pt` → `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-pt-pt`
- `chatterbox-hi` → `PassByYou888/tts-lf-chatterbox` prefix `chatterbox-hi`
- `drama-3` → `PassByYou888/tts-lf-drama-3` root
- `qwen3-tts-12hz-1.7b-base` → `PassByYou888/tts-lf-qwen3-tts-12hz-1.7b-base` root
- `qwen3-tts-12hz-1.7b-voicedesign` → `PassByYou888/tts-lf-qwen3-tts-12hz-1.7b-voicedesign` root
- `qwen3-tts-12hz-1.7b-customvoice` → `PassByYou888/tts-lf-qwen3-tts-12hz-1.7b-customvoice` root
- `qwen3-tts-12hz-0.6b-base` → `PassByYou888/tts-lf-qwen3-tts-12hz-0.6b-base` root
- `qwen3-tts-12hz-0.6b-customvoice` → `PassByYou888/tts-lf-qwen3-tts-12hz-0.6b-customvoice` root
- `qwen3-tts-tokenizer-12hz` → `PassByYou888/tts-lf-qwen3-tts-tokenizer-12hz` root

Verification performed on 2026-12-22:

- All eight engine repositories returned public ModelScope API file listings and HTTP 206 byte-range responses for their largest weight files.
- All 12 runtime manifest groups (475 files) and all 26 optional groups (220 files) matched the remote repository paths, byte sizes, and SHA-256 values with zero missing files and zero mismatches.
- Local `--check --hash` against the prepared workspace reported 12/12 runtime model groups complete (475 files), zero missing files, and zero damaged files after adding the four IndexTTS-2 auxiliary files.
- Optional groups are verified against the default self-hosted ModelScope repositories; upstream and hf-mirror fallbacks depend on each upstream repository's layout.

## 4. Optional manual download with the ModelScope CLI

Use the Python downloader above for normal installations; it produces the exact runtime layout. The ModelScope CLI is useful for inspecting or downloading a whole repository into a scratch directory:

```powershell
pip install modelscope
modelscope download --model PassByYou888/tts-lf-kokoro --local_dir <scratch-dir>\kokoro
```

The same repository download form applies to every engine link in section 2. Whole-repository downloads also contain model cards, README files, and optional variants. Optional groups listed in `optional_models` can be fetched with the Python downloader by name or with `--include-optional`; copy or verify only the files listed in `config/models.json` if you are assembling the tree manually.

## 5. Extended model repositories

The 2026-12-22 extension batch adds new standalone repositories and extends existing engine repositories. The groups marked as optional are listed in `config/models.json` -> `optional_models` and can be selected by name or with `--include-optional`; none of them has passed TTS-LF runtime integration or GPU acceptance yet.

New standalone TTS repositories from the extension batch:

- `tts-lf-drama-3` — <https://www.modelscope.cn/models/PassByYou888/tts-lf-drama-3> — optional group `drama-3` (22 files, 38.65 GiB); Fish Audio Community License (`other`), read upstream LICENSE before use.
- `tts-lf-qwen3-tts-12hz-1.7b-base` — <https://www.modelscope.cn/models/PassByYou888/tts-lf-qwen3-tts-12hz-1.7b-base> — optional group `qwen3-tts-12hz-1.7b-base` (10 files, 4.23 GiB), Apache-2.0.
- `tts-lf-qwen3-tts-12hz-1.7b-voicedesign` — <https://www.modelscope.cn/models/PassByYou888/tts-lf-qwen3-tts-12hz-1.7b-voicedesign> — optional group `qwen3-tts-12hz-1.7b-voicedesign` (10 files, 4.21 GiB), Apache-2.0.
- `tts-lf-qwen3-tts-12hz-1.7b-customvoice` — <https://www.modelscope.cn/models/PassByYou888/tts-lf-qwen3-tts-12hz-1.7b-customvoice> — optional group `qwen3-tts-12hz-1.7b-customvoice` (10 files, 4.21 GiB), Apache-2.0.
- `tts-lf-qwen3-tts-12hz-0.6b-base` — <https://www.modelscope.cn/models/PassByYou888/tts-lf-qwen3-tts-12hz-0.6b-base> — optional group `qwen3-tts-12hz-0.6b-base` (10 files, 2.34 GiB), Apache-2.0.
- `tts-lf-qwen3-tts-12hz-0.6b-customvoice` — <https://www.modelscope.cn/models/PassByYou888/tts-lf-qwen3-tts-12hz-0.6b-customvoice> — optional group `qwen3-tts-12hz-0.6b-customvoice` (10 files, 2.33 GiB), Apache-2.0.
- `tts-lf-qwen3-tts-tokenizer-12hz` — <https://www.modelscope.cn/models/PassByYou888/tts-lf-qwen3-tts-tokenizer-12hz> — optional support group `qwen3-tts-tokenizer-12hz` (3 files, 0.64 GiB), Apache-2.0.

Existing engine repositories extended by the batch:

- `tts-lf-melotts` — prefixes `melotts-en-base`, `melotts-en-v2` (optional groups, MIT).
- `tts-lf-indextts2` — prefix `indextts-1` (optional group, Apache-2.0).
- `tts-lf-cosyvoice2` — prefixes `cosyvoice-300m`, `cosyvoice-300m-sft`, `cosyvoice-300m-instruct` (optional groups, Apache-2.0).
- `tts-lf-f5-tts` — prefix `f5-tts-base` (optional group, CC-BY-NC-4.0, non-commercial only).
- `tts-lf-chatterbox` — prefixes `chatterbox-pt-br`, `chatterbox-es-mx-latam`, `chatterbox-es-es`, `chatterbox-pt-pt`, `chatterbox-hi` (optional groups, MIT).

The earlier standalone survey repositories remain public, but are still not part of either manifest list:

- <https://www.modelscope.cn/models/PassByYou888/tts-lf-cosyvoice3>
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-openaudio-s1-mini>
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-fish-speech-1.5>
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-openvoice-v2>
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-chattts>
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-s2-pro>

Their licenses follow the upstream projects; several are non-commercial or research-only. Check each model card and upstream LICENSE before use.

## 6. Legacy collection repository

The earlier single-repository backup remains public:

- <https://www.modelscope.cn/models/PassByYou888/tts-lf-models>

It contains the 11 original model groups and checksum metadata. New installations should use the per-engine repositories in section 2, because those are the default source in `config/models.json`.

## 7. Troubleshooting

- **Download stops halfway**: run the same command again. Existing files with matching sizes are skipped and `.part` files resume with HTTP Range requests.
- **Verification fails for a file**: run `python -X utf8 scripts\download_all_tts_models.py --models <name>` to repair that model group, or add `--force` to re-download all selected files.
- **`Unknown model` error**: run `python -X utf8 scripts\download_all_tts_models.py --list` and use an exact name from the runtime or optional list.
- **Need a different storage folder**: set `TTS_LAB_ROOT` before running the downloader, or pass `--dest <path>` for a one-off download. Keep the runtime configuration pointed at the same data root.
- **ModelScope is unavailable**: retry later. The core downloader also supports `--source upstream` for original ModelScope repositories; the self-hosted default source is recommended because it matches the tested manifest exactly.
- **License questions**: read [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) and the linked ModelScope model card before redistribution or commercial use.