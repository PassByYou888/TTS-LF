# TTS-LF Build and Run Guide

This guide is for developers placing TTS-LF on a local machine for the first time. It covers the runtime, obtaining the LingoFuse runtime, Python engine environments and dependencies, model download, service self-test, Pascal (FPC / Delphi-compatible) compilation, and demo execution. Measured versions come from the 2026-12-21 and 2026-12-22 validation runs on a Windows x64 machine with a CUDA-capable GPU and CPU-only paths, using the local root `<tts-workspace>`.

## 1. Prerequisites

- Operating system: Windows x64 (Windows 10/11 or Windows Server on the same architecture; verification was performed on Windows x64).
- Git (clone the repository and fetch engine sources such as MeloTTS).
- Python 3.10+ for the LingoFuse service `tts_lf_service.py` (standard library only; tested with 3.14.7) and the model downloaders `download_models.py` / `scripts/download_all_tts_models.py`.
- Python 3.11 (64-bit) for the isolated virtual environment of each enabled engine (tested with 3.11.18).
- LingoFuse runtime (4 native DLLs: `LingoFuse64.dll`, `z_ipc_64.dll`, `mimalloc64.dll`, `mimalloc-redirect.dll`). The repository includes the Python bindings `vendor/lingofuse` (MIT, pure Python). Native DLLs are not stored in Git; copy them from a LingoFuse distribution or local build.
- Pascal compiler (one or both):
  - Lazarus 4.8 / FPC 3.2.2 (`fpc.exe`, Windows x64 native/cross compiler) for building and running the CLI and LCL GUI demos.
  - RAD Studio 37.0 (Delphi 13) `dcc32.exe` / `dcc64.exe` for compile-compatibility verification only (no Delphi runtime demo is provided).
- Disk space: the default runtime model set totals about 27.8 GiB (12 groups, 475 files; plus extraction/runtime headroom); optional variant groups add up to about 167.1 GiB if selected. The isolated Python 3.11 environments total roughly 25–35 GB; reserve at least 70 GB free for the default installation and at least 260 GB if optional groups will be downloaded.

## 2. Directory conventions

TTS-LF separates source and data. The data root placeholder is `<TTS_LAB_ROOT>`, defined by `data_root` in `config/service.json` (for example `<tts-workspace>`) and overridable with the `TTS_LAB_ROOT` environment variable (highest priority).

```text
<repo>/                               repository root (any path, for example <repos>/TTS-LF)
├─ tts_lf_service.py                  service entry point
├─ download_models.py                 manifest-driven model downloader/verifier (forwards to scripts/download_models.py)
├─ scripts/download_all_tts_models.py beginner-friendly one-command downloader for all runtime models
├─ config/service.json                service configuration (paths use ${TTS_LAB_ROOT})
├─ config/models.json                 model manifest (sources, file sizes, SHA-256)
├─ src/ttslf/                         service implementation and worker adapters
├─ clients/pascal/                    Pascal client units, LingoFuse bindings, and CLI demo project
├─ demos/pascal/                      two LCL GUI demos and shared UI kit
├─ vendor/lingofuse/                  vendored LingoFuse Python bindings (MIT)
├─ deploy/                            LingoFuse native DLLs (not in Git; see step 3)
├─ patches/melotts/                   reusable MeloTTS patch
├─ requirements/                      pip freeze dependency lists per engine environment
├─ scripts/                           startup, self-test, model download, engine setup, runtime copy helpers
└─ source-data/                       verification evidence (Delphi compile logs, demo results/logs, smoke logs)
```

Every path in `service.json` uses `${TTS_LAB_ROOT}/...`; relative paths such as `logs` resolve against the repository root. Configuration precedence: `TTS_LAB_ROOT` environment variable > `data_root` in `config/service.json` > `<repo>/data`.

```text
<TTS_LAB_ROOT>/
├─ envs/sherpa/Scripts/python.exe     Kokoro environment (Python 3.11 + sherpa-onnx 2.0.4)
├─ envs/torchbase/Scripts/python.exe  MeloTTS environment (Python 3.11 + torch 2.6.0 + transformers 4.27.4)
├─ repos/MeloTTS                      pinned MeloTTS source + patch
├─ models/                            model directories (runtime manifest groups, see section 5 and docs/MODEL_DEPLOYMENT.md)
└─ out/                              synthesized WAV output directory
```

## 3. Get the code and LingoFuse runtime

```powershell
git clone https://gitee.com/passbyyou888/TTS-LF.git <repos>/TTS-LF
cd <repos>/TTS-LF

# Copy the 4 LingoFuse runtime DLLs into ./deploy
powershell -ExecutionPolicy Bypass -File scripts\fetch_runtime.ps1 -Source <directory-with-4-dlls>
# Alternatively set LF_RUNTIME_DIR, or place the LingoFuse Binary directory beside the repository
```

`vendor/lingofuse` is provided with the repository and needs no extra installation. The 4 DLLs under `deploy` are for local runtime use; for Pascal demos, copy them beside each executable as described in section 7.

## 4. Prepare Python engine environments

The service itself needs no virtual environment; any Python 3.10+ can run `tts_lf_service.py`. The environments below are only for worker child processes. Commands assume the Python 3.11 launcher is `py -3.11` (substitute `<Python>\python.exe` or the actual path when needed).

### 4.1 Kokoro environment (sherpa-onnx ONNX, C++ runtime)

```powershell
py -3.11 -m venv <tts-workspace>\envs\sherpa
<tts-workspace>\envs\sherpa\Scripts\python.exe -m pip install --upgrade pip
<tts-workspace>\envs\sherpa\Scripts\python.exe -m pip install -r requirements\engine-kokoro-py311.txt
```

Main dependencies (full 19 pinned packages are in `requirements/engine-kokoro-py311.txt`):

- `sherpa-onnx==2.0.4`, `sherpa-onnx-core==2.0.4`: offline TTS inference (Python bindings to the C++ ONNX Runtime; the wheel bundles the engine and espeak-ng data).
- `numpy==2.4.6`, `soundfile==0.14.0`: audio arrays and WAV I/O.
- `modelscope`, `requests`, and `tqdm` are download helpers retained by the freeze.

Verify:

```powershell
<tts-workspace>\envs\sherpa\Scripts\python.exe -c "import sherpa_onnx, numpy, soundfile; print('sherpa-onnx', sherpa_onnx.__version__)"
```

### 4.2 MeloTTS environment (PyTorch, CPU inference)

Install PyTorch 2.6.0 first (choose CUDA 12.4 or CPU-only wheels for the machine):

```powershell
py -3.11 -m venv <tts-workspace>\envs\torchbase
<tts-workspace>\envs\torchbase\Scripts\python.exe -m pip install --upgrade pip

# Choose one:
# CUDA 12.4 build (tested: torch 2.6.0+cu124 with a CUDA-capable GPU)
<tts-workspace>\envs\torchbase\Scripts\python.exe -m pip install torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cu124
# CPU-only build
# <tts-workspace>\envs\torchbase\Scripts\python.exe -m pip install torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cpu

# Then install the remaining dependencies (transformers 4.27.4, tokenizers 0.13.3, librosa 0.9.1, etc.)
<tts-workspace>\envs\torchbase\Scripts\python.exe -m pip install -r requirements\engine-melotts-py311.txt
```

Notes:

- `requirements/engine-melotts-py311.txt` intentionally omits `torch` and `torchaudio` so the local `+cu124` or `+cpu` build tag does not block installation. PyTorch is pinned to 2.6.0 and `transformers` to 4.27.4; do not upgrade casually because MeloTTS relies on the older `AutoModelForMaskedLM` calling pattern.
- MeloTTS does **not** run `pip install .`; the worker adds the source directory to `sys.path`. Its `requirements.txt` contains Japanese/Korean/French/Spanish G2P dependencies that are not needed for Chinese/English usage.

Verify:

```powershell
<tts-workspace>\envs\torchbase\Scripts\python.exe -c "import torch, transformers, librosa; print(torch.__version__, transformers.__version__, librosa.__version__)"
```

### 4.3 Prepare MeloTTS source (pinned commit + repository patch)

```powershell
<python> -X utf8 scripts\setup_engines.py --check
<python> -X utf8 scripts\setup_engines.py
```

The script will:

1. Clone `https://github.com/myshell-ai/MeloTTS.git` to `<TTS_LAB_ROOT>/repos/MeloTTS` (use `--git-url` for a mirror) and check out pinned commit `209145371cff8fc3bd60d7be902ea69cbdb7965a`.
2. Apply `patches/melotts/0001-lazy-language-imports.patch`, which changes only 3 files:
   - `melo/text/__init__.py`: `get_bert()` lazily imports BERT modules per language.
   - `melo/text/cleaner.py`: `language_module_map` lazy-loads only ZH / EN / ZH_MIX_EN.
   - `melo/text/english.py`: replaces `from .japanese import distribute_phone` with the local `distribute_phone`, removing the hard dependency on the Japanese G2P package.

The patch contains **no machine-specific absolute paths**. MeloTTS upstream uses HuggingFace BERT ids (`bert-base-multilingual-uncased`, `bert-base-uncased`, `hfl/chinese-roberta-wwm-ext-large`). The `_install_offline_bert()` helper in `src/ttslf/workers/melotts.py` remaps `AutoTokenizer.from_pretrained` and `AutoModelForMaskedLM.from_pretrained` names to local model directories (`bert_map`) before `from melo.api import TTS`, enabling fully offline loading without editing upstream files.

### 4.4 The other six verified engines (common pattern)

TTS-LF currently has 8 verified engines: `kokoro`, `melotts`, `chatterbox`, `voxcpm2`, `spark-tts`, `gpt-sovits`, `cosyvoice2`, and `indextts2`. Six require a GPU and each has its own Python 3.11 virtual environment under `<TTS_LAB_ROOT>/envs/<engine>/Scripts/python.exe`; upstream source directories live under `<TTS_LAB_ROOT>/repos/<repo>`. The repository's `engines/` directory contains 7 upstream source snapshots (`chatterbox`, `CosyVoice`, `GPT-SoVITS`, `index-tts`, `MeloTTS`, `Spark-TTS`, `VoxCPM`); copy them into the data directory on first deployment:

```powershell
$root = '<tts-workspace>'   # adjust to your data root; TTS_LAB_ROOT overrides the config
New-Item -ItemType Directory -Force "$root\repos","$root\envs","$root\models","$root\out","$root\logs" | Out-Null
Copy-Item -Recurse -Force .\engines\* "$root\repos\"
```

All six GPU engines were verified with `Python 3.11 + torch 2.6.0+cu124 / torchaudio 2.6.0+cu124`. To create an environment, install the PyTorch cu124 base wheels first, then install the remaining packages from `requirements/engine-<engine>-py311.txt` (the full freeze contains `torch==2.6.0+cu124` lines; if your platform is not Windows/CUDA 12.4, remove those two lines and install the CPU build instead):

```powershell
# Example: chatterbox; replace the name for voxcpm2 / spark-tts / gpt-sovits / cosyvoice2 / indextts2
py -3.11 -m venv "$root\envs\chatterbox"
& "$root\envs\chatterbox\Scripts\python.exe" -m pip install --upgrade pip
& "$root\envs\chatterbox\Scripts\python.exe" -m pip install torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cu124
& "$root\envs\chatterbox\Scripts\python.exe" -m pip install -r requirements\engine-chatterbox-py311.txt
```

Key dependencies and adapter notes per engine:

- `chatterbox`: environment `envs\chatterbox`; dependency list `requirements\engine-chatterbox-py311.txt` (`transformers==5.2.0`, `diffusers==0.29.0`, `librosa==0.11.0`, `conformer==0.3.2`, `s3tokenizer`, `resemble-perth`, etc.). Adapter `workers\chatterbox.py` imports `chatterbox` from `repo_dir/src`, reads V3 weights from the model directory (`ve.safetensors`, `t3_mtl23ls_v3.safetensors`, `s3gen_v3.safetensors`, `conds.pt`, `Cangjie5_TC.json`, `grapheme_mtl_merged_expanded_v1.json`), and avoids HuggingFace network calls.
- `voxcpm2`: environment `envs\voxcpm`; dependency list `requirements\engine-voxcpm2-py311.txt` (`transformers==4.51.3`, `tokenizers==0.21.4`, `einops`, `librosa`, `numpy==1.26.4`, etc.). Adapter `workers\voxcpm.py` imports `voxcpm` from `repo_dir/src`, loads `models\voxcpm2`, and outputs 48 kHz audio.
- `spark-tts`: environment `envs\sparktts`; dependency list `requirements\engine-spark-tts-py311.txt` (`transformers==4.46.2`, `tokenizers==0.20.3`, `numpy==2.2.3`, `einops`, `omegaconf`, `soxr`, etc.). Adapter `workers\sparktts.py` imports `SparkTTS` from `repo_dir`, loads `models\spark-tts` (LLM + BiCodec + wav2vec2), and outputs 16 kHz audio.
- `gpt-sovits`: environment `envs\gptsovits`; dependency list `requirements\engine-gpt-sovits-py311.txt` (`transformers==4.51.3`, `tokenizers==0.21.4`, `librosa==0.10.2`, `funasr`, `pyopenjtalk`, `g2p_en`, `jieba_fast`, `split-lang`, `fast_langdetect`, `x_transformers`, `onnxruntime`, etc.). Adapter `workers\gptsovits.py` uses upstream `TTS_Config/TTS`, loads `models\gpt-sovits\gsv-v2final-pretrained`, `chinese-hubert-base`, and `chinese-roberta-wwm-ext-large`, and uses `repos\CosyVoice\asset\zero_shot_prompt.wav` as the default reference audio. The Chinese G2PW pinyin directory `GPT_SoVITS\text\G2PWModel` is populated from the `g2pw-model` manifest group at `repos\GPT-SoVITS\GPT_SoVITS\text\G2PWModel`.
- `cosyvoice2`: environment `envs\cosyvoice`; dependency list `requirements\engine-cosyvoice2-py311.txt` (`transformers==4.51.3`, `tokenizers==0.21.4`, `diffusers==0.29.0`, `conformer`, `HyperPyYAML`, `hydra-core`, `lightning==2.2.4`, `onnxruntime==1.18.0`, `onnx==1.16.0`, `librosa==0.10.2`, `wetext==0.0.4`, `pyworld`, `matplotlib`, `pyarrow==18.1.0`, etc.). Adapter `workers\cosyvoice2.py` adds both `repo_dir\third_party\Matcha-TTS` and `repo_dir` to `sys.path`, calls `cosyvoice.cli.cosyvoice.AutoModel` with `models\cosyvoice2`, uses zero-shot cloning for Chinese and cross-lingual cloning for other languages.
- `indextts2`: environment `envs\indextts`; dependency list `requirements\engine-indextts2-py311.txt` (torch 2.6.0+cu124, torchaudio 2.6.0+cu124, transformers 4.51.3, tokenizers 0.21.4, accelerate, modelscope, descript-audiotools 0.7.2, wetext, cn2an, jieba, fugashi, unidic-lite, g2p-en, openai-whisper, etc.). Adapter `workers\indextts.py` imports `indextts.infer_v2.IndexTTS2` from `engines\index-tts`, loads `models\indextts2` on CUDA, stages `models\w2v-bert-2.0` under `models\indextts2\hf_cache\w2v-bert-2.0` at startup, passes `aux_paths` for w2v-BERT, semantic codec, CAM++ and BigVGAN, and outputs 22.05 kHz audio. The tested environment was created from Python 3.11.18; install the PyTorch cu124 wheels first, then `pip install -r requirements\engine-indextts2-py311.txt` (add `wetext` and `descript-audiotools==0.7.2` if building a fresh environment).

Quick verification of the six GPU engines (ensure `deploy\` has LingoFuse DLLs and models are prepared per section 5):

```powershell
$env:TTS_LAB_ROOT = '<tts-workspace>'
foreach ($e in 'chatterbox','voxcpm2','spark-tts','gpt-sovits','cosyvoice2','indextts2') {
  <Python>\python.exe -X utf8 tts_lf_service.py --selftest --engine $e --text "Hello from TTS-LF multi-engine self-test."
}
```

## 5. Download models

Model weights are not stored in Git. `config/models.json` records 12 runtime manifest groups (475 files, about 27.8 GiB; runtime model directories plus one release archive; `g2pw-model` maps to `repos/GPT-SoVITS/GPT_SoVITS/text/G2PWModel`) and a separate `optional_models` list of 43 selectable variant groups (588 files, about 167.1 GiB). Each group records its self-hosted ModelScope repository, per-file byte size, and SHA-256. The default downloader processes only `models`.

For a first-time user, run the one-command wrapper, which downloads all missing runtime model files and then checks the complete tree:

```powershell
$env:TTS_LAB_ROOT = '<tts-workspace>'
<python> -X utf8 scripts\download_all_tts_models.py --list
<python> -X utf8 scripts\download_all_tts_models.py
```

All repository links, per-engine sizes, a beginner walkthrough, and troubleshooting are in `docs/MODELSCOPE_DOWNLOAD_LINKS.md`.

Direct control through the manifest helper:

```powershell
# 1) Check local availability without downloading
<python> -X utf8 download_models.py --check

# 2) Check required runtime files (all 12 groups)
<python> -X utf8 download_models.py --check --hash --model kokoro,melotts-zh,bert-base-multilingual-uncased,bert-base-uncased,gpt-sovits,g2pw-model

# 3) Download all missing runtime files (self-hosted per-engine ModelScope repos by default; .part resume supported)
<python> -X utf8 download_models.py
<python> -X utf8 download_models.py --model kokoro --source upstream
<python> -X utf8 download_models.py --model kokoro --source hf
<python> -X utf8 download_models.py --dest <tts-workspace> --check

# 4) Optional variant weights (skipped unless requested by name or with --include-optional)
<python> -X utf8 download_models.py --model melotts-korean
<python> -X utf8 download_models.py --include-optional
```

Options: `--check` verifies only; `--hash` also checks SHA-256 (about 3–4 minutes for the full set); `--model` can be repeated or comma-separated and accepts names from both `models` and `optional_models`; `--include-optional` also processes every optional variant group; `--source modelscope|upstream|hf` selects the source (default `modelscope` = the corresponding self-hosted standalone repository, such as `tts-lf-kokoro` or `tts-lf-melotts`; `upstream` = original upstream ModelScope repositories; `hf` = `hf-mirror.com`, where small metadata files such as `tokenizer_config.json` may differ in formatting and produce a warning while large weight mismatches are deleted and reported; `TTS_MODEL_SOURCE` is also supported); `--dest` sets the data root; `--force` re-downloads; `--retries` sets retry count.

Model manifest details, upstream repository IDs, licenses, and notes are in `docs/MODEL_DEPLOYMENT.md`. Download verification: `melotts-zh` and `kokoro` were downloaded from the earlier collection repository `PassByYou888/tts-lf-models` and passed SHA-256 checks; after splitting into per-engine repositories, the public API was used to verify all 12 runtime groups (475 files) and 43 optional groups (588 files) file by file for remote path, size, and SHA-256; upstream ModelScope and hf-mirror paths were also verified; local `--check --hash` passes for all 12 runtime groups (475 files), including the self-hosted G2PWModel resource and the IndexTTS-2 `hf_cache/` auxiliary files.

## 6. Start the service and self-test

```powershell
# Inspect resolved configuration (data_root, engine table)
<python> -X utf8 tts_lf_service.py --info
<python> -X utf8 tts_lf_service.py --engines

# In-process self-test (starts the corresponding worker; no resident service needed)
<python> -X utf8 tts_lf_service.py --selftest --engine kokoro --text "Hello, world."
<python> -X utf8 tts_lf_service.py --selftest --engine melotts --text "Hello, world."

# Start the resident service in the background (App "TTS", endpoint ipc:tts); logs to logs/service_stdout.log and logs/service_stderr.log
powershell -ExecutionPolicy Bypass -File scripts\start_service.ps1

# Python LingoFuse client smoke (info / list_engines / list_voices / synthesize / bye)
<python> -X utf8 tests\lf_client_smoke.py ipc:tts kokoro
```

Expected: JSON output from the self-test has `"ok": true` and `audio_path` under `<TTS_LAB_ROOT>\out\tts_<engine>_<timestamp>_001.wav`. Kokoro cold start is about 5 s (RTF about 0.30); MeloTTS cold start is about 13–20 s (CPU RTF about 1.8). Stop the resident service with `tts.shutdown` (`tests\lf_client_smoke.py` sends only `tts.bye` by default and does not stop the service). Chinese and other engine-supported languages can be passed as UTF-8 text in `--text` or API requests.

To stop the service through Pascal, use `ShutdownService`; on the Python side only send `tts.shutdown` from a short-lived process and exit immediately after receiving the response.

## 7. Compile and run Pascal clients

### 7.1 FPC 3.2.2 (runtime verified, L1)

Pascal Make entry point: `pmmake clients\pascal\pmmake.pms --build --mode=Release` (omit `--build` to only generate or correct project files). It generates or corrects `clients\pascal\demo\tts_demo_cli.lpi` and `clients\pascal\demo\TTSDelphiCompileTest.dproj`; the Lazarus/FPC LPI build is verified; the complete Z core units are bundled in `clients\pascal\zcore` and referenced by the generated projects, so no external Z core path is needed.

The tested project lives at `<demos>\TTSPascal_Demo`; its `Common` directory is a copy of the 8 Pascal units in `clients\pascal\` (6 TTS client units plus LingoFuse import/helpers). `_1500_TTS_CLI\tts_demo_cli.lpr` matches the repository's `clients\pascal\demo\tts_demo_cli.lpr`. To compile directly in the repository:

```powershell
# Prepare output and DCU directories
New-Item -ItemType Directory -Force -Path .\Temp\dcu, .\Binary | Out-Null

# -Fu paths: clients\pascal, LingoFuse Pascal binding directory (for example <workspace>\rootlink\LingoFuse\pascal)
& '<Lazarus>\fpc\3.2.2\bin\x86_64-win64\fpc.exe' -Mdelphi `
  -Fu"<repos>\TTS-LF\clients\pascal" `
  -Fu'<repos>\TTS-LF\clients\pascal\zcore' `
  -Fu'<workspace>\rootlink\LingoFuse\pascal' `
  -FU"<repos>\TTS-LF\Temp\dcu" `
  -o"<repos>\TTS-LF\Binary\tts_demo_cli.exe" `
  clients\pascal\demo\tts_demo_cli.lpr
```

- Tested command for the CLI project:
  `cd <demos>\TTSPascal_Demo\_1500_TTS_CLI; & '<Lazarus>\fpc\3.2.2\bin\x86_64-win64\fpc.exe' -Mdelphi -Fu'<demos>\TTSPascal_Demo\Common' -Fu'<workspace>\rootlink' -Fu'<workspace>\rootlink\LingoFuse\pascal' -FU'<demos>\TTSPascal_Demo\Temp\dcu\_1500_TTS_CLI' -o'<demos>\TTSPascal_Demo\Binary\_1500_TTS_CLI.exe' tts_demo_cli.lpr`
- Before running, copy the 4 DLLs from `deploy\` beside the executable and set:
  - `TTS_LF_ROOT`: TTS-LF service script directory (**highest priority**: `TTS_LF_ROOT` → exe four parent levels up → development tree `<repos>\TTS-LF`; verified to start the local service automatically and write output to `<tts-workspace>\out\`).
  - `TTS_LF_PYTHON`: service Python (default `<Python>\python.exe`).
- Run the full self-test (starts service → 11 checks → stops service):

```powershell
.\Binary\tts_demo_cli.exe --auto
# Single synthesis
.\Binary\tts_demo_cli.exe --synth --engine=kokoro --text="Hello, world."
```

Expected: `--auto` takes about 50–80 s and passes 11/11 checks (`service_ready`, `client_connect`, `info`, `list_engines`, `list_voices_kokoro`, `synth_kokoro`, `synth_melotts`, `error_unknown_engine`, `error_empty_text`, `workers_ready`, `service_stopped`), generating `_1500_TTS_CLI_result.json` and `_1500_TTS_CLI_run.log`. The latest 11/11 PASS evidence is stored in `source-data\demo\`.

### 7.2 Delphi 37.0 (compile-compatibility verification, L2)

The repository provides the minimal smoke project `clients\pascal\demo\TTSDelphiCompileTest.dpr` (`uses System.SysUtils, TTS.Types, TTS.Json, TTS.Protocol, TTS.Client, TTS.Service.Manager, TTS.Facade`). From a RAD Studio 37.0 command environment (`rsvars.bat`):

```bat
call "<ProgramFiles>\Embarcadero\Studio\37.0\bin\rsvars.bat"
set "BDSLIB=<ProgramFiles>\Embarcadero\Studio\37.0\lib"
cd /d <workdir>\delphi_compile

dcc32.exe -B -Q -NSWinapi;System;System.Win;Data;Xml ^
  -U"%BDSLIB%\win32\release;%BDSLIB%\win32\debug;<repos>\TTS-LF\clients\pascal;<workspace>\rootlink\LingoFuse\pascal\ZNetV2\source" ^
  -I"<repos>\TTS-LF\clients\pascal;<workspace>\rootlink\LingoFuse\pascal\ZNetV2\source" ^
  -NU".\dcu32" -E"." TTSDelphiCompileTest.dpr > dcc32.log 2>&1

dcc64.exe -B -Q -NSWinapi;System;System.Win;Data;Xml ^
  -U"%BDSLIB%\win64\release;%BDSLIB%\win64\debug;<repos>\TTS-LF\clients\pascal;<workspace>\rootlink\LingoFuse\pascal\ZNetV2\source" ^
  -I"<repos>\TTS-LF\clients\pascal;<workspace>\rootlink\LingoFuse\pascal\ZNetV2\source" ^
  -NU".\dcu64" -E"." TTSDelphiCompileTest.dpr > dcc64.log 2>&1
```

Measured (2026-12-22, after adding `TTS.Facade` and removing hard-coded local paths from `TTS.Service.Manager.pas`): both `dcc32` and `dcc64` exit 0 with no Error/Fatal entries (warnings/hints only), covering all 6 TTS client units including `TTS.Facade.pas`. Full logs are in `source-data\delphi_compile\dcc32.log` and `dcc64.log`.

Note: this is a claim of **Delphi 37.0 Win32/Win64 compile compatibility (L2)** only, not Delphi runtime verification. Pascal runtime acceptance uses FPC 3.2.2. If running `dcc32` directly reports `F2613 Unit 'SysUtils' not found`, run `rsvars.bat` first or set `BDSLIB` / `-NS` namespace parameters.

### 7.3 LCL GUI demos (Windows x64 + Lazarus 4.8 / FPC 3.2.2, runtime verified)

`demos\pascal\` provides two graphical demos for application-layer users. Interface text uses 12pt or larger; real screenshots are in `demos\screenshots\` and `README.md` §10.

- **`_1501_TTS_LF_Studio` (TTS-LF Voice Studio):** purpose — single-block synthesis, one-click switching across 7 engines, voice/speed controls, real WAV waveform and duration/sample-rate/RTF preview, audition, and output-folder access. Click path: open app → enter text in the script area → click an engine card such as Kokoro → click Voice to cycle → drag Speed → click Synthesize → click Audition Voice on the right (or the bottom-left play button) → click Open Folder. Screenshot: `demos/screenshots/1501_tts_lf_studio.jpg`.
- **`_1502_TTS_LF_Dubbing` (Dubbing Studio):** purpose — multi-role dialogue synthesis, proportional timeline, total runtime / average RTF metrics, per-line audition, and gapless episode playback. Click path: open app → edit dialogue in the three role cards on the left → click Synthesize All → click a role-card play button or a Rendered Lines row to audition a line → click Play Episode → click Open Folder. Screenshot: `demos/screenshots/1502_tts_lf_dubbing.jpg`.

**Shared dependencies and compilation:**

- Requires Lazarus 4.8 / FPC 3.2.2 (`<Lazarus>\lazbuild.exe`) and the 4 LingoFuse DLLs beside the executable; models, engine environments, and `TTS_LAB_ROOT` per sections 4–5.
- The LPI search path uses relative paths only: `..\..\..\clients\pascal;..\common` with output to `..\Binary\`. For a copied Q-style demo workspace, use `..\Common` and output to `..\Binary\<project>` / `..\Temp\dcu\<project>`. Rootlink and LingoFuse binding paths come from the FPC config or command-line `-Fu` when building outside this workspace.
- Tested compilation (project copy under `<demos>\TTSPascal_Demo`):

```powershell
& '<Lazarus>\lazbuild.exe' '<demos>\TTSPascal_Demo\_1501_TTS_LF_Studio\_1501_TTS_LF_Studio.lpi'
& '<Lazarus>\lazbuild.exe' '<demos>\TTSPascal_Demo\_1502_TTS_LF_Dubbing\_1502_TTS_LF_Dubbing.lpi'
```

**Run and capture screenshots:**

```powershell
# Point TTS_LF_ROOT to the service directory (for local deployment, <tts-workspace>\app) and keep the 4 DLLs beside the exe
$env:TTS_LF_ROOT = '<tts-workspace>\app'
$env:TTS_LF_PYTHON = '<Python>\python.exe'

# Interactive mode: double-click the exe; auto mode: synthesize, capture, write result JSON/log, exit with code 0
.\Binary\_1501_TTS_LF_Studio.exe --auto --endpoint=ipc:tts
.\Binary\_1502_TTS_LF_Dubbing.exe --auto --endpoint=ipc:tts
```

- Both demos embed `TTTSServiceManager`/`TTTSClient`: they can attach to a running LingoFuse service or start one automatically when `TTS_LF_ROOT` points to the right directory. The `1501` auto mode requests service shutdown when it finishes, making unattended tests deterministic.
- Auto mode writes `_1501_TTS_LF_Studio_result.json` / `_1501_TTS_LF_Studio_run.log` or `_1502_TTS_LF_Dubbing_result.json` / `_1502_TTS_LF_Dubbing_run.log` beside the executable. Screenshots are captured with `PrintWindow(PW_RENDERFULLCONTENT)`, are 1280×840, contain no mouse cursor, and are stored as JPG (quality 50).
- Measured on 2026-12-23 against the real local service (`<tts-workspace>\app`, endpoint `ipc:tts`): `_1501_TTS_LF_Studio.exe` exit 0, Kokoro Chinese default voice #3, 3.492 s @24 kHz, synth 1.272 s, RTF 0.364, 62 real waveform peaks; `_1502_TTS_LF_Dubbing.exe` exit 0, 3/3 role segments (Kokoro ×2 + MeloTTS), total 10.057 s, average RTF 1.428. Evidence is under `source-data\demo\`.

## 8. Other scripts and behavior

- `scripts\download_models.py`: see section 5.
- `scripts\setup_engines.py`: prepare MeloTTS source, see §4.3.
- `scripts\fetch_runtime.ps1`: copy LingoFuse DLLs, see section 3.
- `scripts\start_service.ps1`: start the background service; supports `-Python`, `-Endpoint`, `-Foreground`.
- `scripts\run_selftest.ps1 -Engine kokoro|melotts`: in-process self-test wrapper.
- After a client sends `tts.shutdown`, the Python side uses the known exit path: `tts.bye` → LingoFuse `C4.full_cleanup` → `os._exit`, avoiding residual processes. Normal clients should call `tts.bye`; call `tts.shutdown` only when stopping the service is intended.

## 9. Troubleshooting

- **`tts.synthesize` returns `MODEL_MISSING`:** model directory is incomplete or `TTS_LAB_ROOT` points elsewhere. Run `download_models.py --check`.
- **`tts.synthesize` returns `ENGINE_NOT_READY` or `MODEL_LOAD_FAILED`:** the engine's venv interpreter or dependencies are missing. Check the engine `python` path in `config/service.json`, reinstall dependencies per section 4, and inspect `logs\worker_<engine>.log`.
- **MeloTTS reports `ModuleNotFoundError: pyopenjtalk` / `cutlet`:** source was not patched or is not the pinned commit. Run `python scripts\setup_engines.py` and confirm the patch-applied message.
- **MeloTTS tries to access huggingface.co while loading BERT:** check that `_install_offline_bert()` in `src\ttslf\workers\melotts.py` is active (the `bert_map` should list 3 local directories) and that `<TTS_LAB_ROOT>\models\bert-base-uncased`, `bert-base-multilingual-uncased`, and `gpt-sovits\chinese-roberta-wwm-ext-large` exist.
- **`download_models.py --check` reports a SHA-256 mismatch:** delete the file and rerun the downloader; it will fetch it again. Do not edit weight files by hand.
- **Pascal demo cannot connect to `ipc:tts`:** check `logs\service_stderr.log`; verify `TTS_LF_ROOT` and `TTS_LF_PYTHON`; confirm the 4 LingoFuse DLLs are beside the executable.
- **Residual process after service exit:** use `tests\lf_client_smoke.py` or Pascal `Shutdown`; the normal Python path calls `os._exit`. If needed, terminate the residual `python.exe` with Task Manager.
- **MeloTTS is slower on GPU than on CPU:** measured RTF 3.12 on GPU vs 1.76 on CPU, so `config/service.json` defaults to `device: cpu`. Change to `cuda` only after measuring on your machine.

## 10. Verified baseline (2026-12-21 / 2026-12-22, CUDA-capable GPU + Windows x64)

- **Service Python:** 3.14.7; `tts_lf_service.py --selftest` returns `ok: true` for all 8 enabled engines.
- **Kokoro:** 12-character Chinese prompt → 2.505 s @24 kHz, synth 0.709 s, RTF 0.283 (local deployment retest: 3.775 s @24 kHz, synth 1.118 s, RTF 0.296; Pascal real-service demo: 3.49 s, RTF 0.364).
- **MeloTTS:** 19-character Chinese prompt → 3.804 s @44.1 kHz, synth 7.226 s, RTF 1.9 (clean upstream + patch + `bert_map`); local deployment retest: 3.707 s @44.1 kHz, synth 17.626 s, RTF 4.755.
- **Chatterbox:** GPU CUDA test `ok: true`, 24 kHz, 3.12 s, synth 27.87 s, RTF 8.933.
- **VoxCPM2:** GPU CUDA test `ok: true`, 48 kHz, 5.44 s, synth 38.505 s, RTF 7.078.
- **IndexTTS-2:** GPU CUDA test `ok: true` (CUDA GPU, Python 3.11.18, torch 2.6.0+cu124), 22050 Hz, 5.747 s, synth 34.979 s, RTF 6.086, cold-start wall 157.7 s; workspace `w2v-bert-2.0` was staged automatically under `models/indextts2/hf_cache/w2v-bert-2.0`.
- **Spark-TTS:** GPU CUDA test `ok: true`, 16 kHz, 5.68 s, synth 19.6 s, RTF 3.451.
- **GPT-SoVITS v2:** GPU CUDA test `ok: true`, 32 kHz, 5.14 s, synth 21.166 s, RTF 4.118 (cold-start wall 95.1 s).
- **CosyVoice2:** GPU CUDA test `ok: true`, 24 kHz, 3.24 s, synth 7.904 s, RTF 2.440 (cold-start wall 85.3 s).
- **Python client smoke:** `tests\lf_client_smoke.py ipc:tts_lf <engine>` passed 8/8 against the local resident service; evidence in `source-data\lingofuse_smoke\` (`SMOKE_SUMMARY.txt`, `lf_smoke_<engine>.log`).
- **Pascal self-test:** `_1500_TTS_CLI.exe --auto` starts the local service automatically through `TTS_LF_ROOT=<tts-workspace>\app` and passes 11/11 checks with exit 0 (Kokoro and MeloTTS output under `<tts-workspace>\out\`).
- **Pascal LCL GUI demos:** `_1501_TTS_LF_Studio` exit 0 (Kokoro 3.492 s @24 kHz, RTF 0.364, 62 real waveform peaks); `_1502_TTS_LF_Dubbing` exit 0 (3/3 segments, total 10.057 s, average RTF 1.428); both capture 1280×840 screenshots; evidence in `source-data\demo\`, screenshots in `demos\screenshots\`.
- **Delphi compatibility:** Studio 37.0 `dcc32` / `dcc64` compile 6 TTS client units including `TTS.Facade` with exit 0 (L2, compile only).
- **Model verification:** `download_models.py --check` reports 12/12 runtime model groups complete (475 files, about 27.8 GiB); the earlier self-hosted ModelScope collection `PassByYou888/tts-lf-models` (514 files, 32,814,147,198 B) uploaded with 510/510 SHA-256 matches; on 2026-12-22 it was split into 8 per-engine repositories plus 7 extended model repositories, with the public API verifying all 12 runtime groups and 43 optional groups file by file (including `g2pw-model`, the IndexTTS-2 `hf_cache/` auxiliary files, and the 2026-12-22 extension groups); `melotts-zh` and `kokoro` were pulled from the self-hosted repositories successfully.
