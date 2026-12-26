# TTS-LF — Multi-Engine Text-to-Speech for LingoFuse and Pascal

> **Z-series open-source navigation**: this project is part of the Z-series open-source ecosystem. Project entry [zpascal.net/capability/tts-studio.html](https://zpascal.net/capability/tts-studio.html) · Capability and download overview [zpascal.net](https://zpascal.net/) · Desktop workbench [Z-Studio](https://zpascal.net/zstudio.html) · GitHub [@PassByYou888](https://github.com/PassByYou888) · Feedback [Issues](https://github.com/PassByYou888/TTS-LF/issues)

> Chinese version: [README.md](README.md) | English version: [README_en.md](README_en.md)

> **Development philosophy: human-centered, amplified by AI.** All of Lao Zhang's projects follow this principle: without AI, people can still take over and continue development. For example, you can take this repository's code and continue development entirely without AI, using the source code, documentation, and conventional engineering workflows. AI is an accelerator, not a gate to taking over the project.

[TTS-LF](https://gitee.com/passbyyou888/TTS-LF) is a local, offline-friendly multi-engine text-to-speech service for Windows x64. It exposes a UTF-8 JSON service over LingoFuse IPC and ships Pascal client units plus two LCL graphical demos.

The repository is **English-first**: documentation, demo interfaces, filenames, and developer-facing messages are in English. Synthesis itself is language-aware and supports Chinese, English, and the additional languages exposed by each engine.

---

## 1. Status and scope

**Current status (2026-12-23):** 8 engines are registered and **all 8 are enabled and verified** through the Python service and LingoFuse; Kokoro and MeloTTS are additionally verified through the Pascal CLI and both LCL GUI demos:

- `kokoro` — Kokoro-82M v1.1 via sherpa-onnx ONNX (CPU)
- `melotts` — MeloTTS Chinese/English via PyTorch (CPU)
- `chatterbox` — Chatterbox Multilingual
- `voxcpm2` — VoxCPM2 48 kHz end-to-end TTS
- `spark-tts` — Spark-TTS-0.5B
- `gpt-sovits` — GPT-SoVITS v2
- `cosyvoice2` — CosyVoice2-0.5B zero-shot cloning
- `indextts2` — IndexTTS-2 (Bilibili IndexTTS-2, zero-shot and emotion-controllable cloning)

`indextts2` is enabled and verified locally on a CUDA GPU: the upstream source is vendored under `engines/index-tts/`, the service adapter is `src/ttslf/workers/indextts.py`, and the Python 3.11 environment is documented in `requirements/engine-indextts2-py311.txt`. The worker stages `models/w2v-bert-2.0` under `models/indextts2/hf_cache/w2v-bert-2.0` automatically at startup. All eight engine repositories, the standalone extended repositories, and their optional groups are listed in `config/models.json` and served from the project ModelScope profile.

**What is not stored in this repository:**

- Model weights (downloadable from the project's ModelScope repositories through the included Python downloader; see §3.3 and [`docs/MODELSCOPE_DOWNLOAD_LINKS.md`](docs/MODELSCOPE_DOWNLOAD_LINKS.md)).
- LingoFuse native runtime DLLs (`LingoFuse64.dll`, `z_ipc_64.dll`, `mimalloc64.dll`, `mimalloc-redirect.dll`). Python bindings are vendored under `vendor/lingofuse`; native DLLs must be copied to `deploy/` from a LingoFuse distribution or local build.
- Engine virtual environments and generated WAV files.

---

## 2. Repository layout

- `tts_lf_service.py` — service entry point (Python standard library runtime; Python 3.10+).
- `download_models.py` — manifest-driven model downloader/verifier; forwards to `scripts/download_models.py`.
- `scripts/download_all_tts_models.py` — beginner-friendly one-command downloader: downloads all runtime models and verifies them.
- `config/service.json` — service configuration; paths use `${TTS_LAB_ROOT}` placeholders.
- `config/models.json` — model manifest (source repositories, sizes, SHA-256 hashes).
- `src/ttslf/` — service implementation and per-engine worker adapters.
- `clients/pascal/` — 8 Pascal units (TTS client/service facade + LingoFuse bindings) and the Delphi compile-compatibility project.
- `demos/pascal/` — two LCL GUI applications plus the shared `common/TTSDemo.Kit.pas` UI kit.
- `demos/screenshots/` — real screenshots captured from the running demos.
- `vendor/lingofuse/` — vendored LingoFuse Python bindings (MIT).
- `deploy/` — local LingoFuse native DLLs, ignored by Git.
- `patches/melotts/` — reusable MeloTTS patch.
- `requirements/` — pinned pip freeze files for each engine environment.
- `scripts/` — runtime copy, engine source setup, model download, and service helpers.
- `source-data/` — verification evidence (demo results/logs, client smoke logs, Delphi compile logs, service selftest outputs).
- `docs/` — `BUILD_AND_RUN.md`, `EXTRACT_SINGLE_ENGINE.md`, `MODEL_DEPLOYMENT.md`, `MODELSCOPE_DOWNLOAD_LINKS.md`, `API.md`, and `TTS_OPEN_SOURCE_SURVEY.md`.

---

## 3. Quick start

### 3.1 Requirements

- Windows x64 (`fpc` on Windows x64; LCL GUI demos are Windows x64).
- Python 3.10+ for the service and model downloader (tested with Python 3.14). Python 3.11 is used for each engine virtual environment.
- LingoFuse runtime DLLs under `deploy/` and beside any compiled demo executable.
- FPC 3.2.2 / Lazarus for the LCL demos.
- RAD Studio 37.0 (Delphi 13) `dcc32` / `dcc64` for compile-compatibility checks (no Delphi runtime demo is provided).
- At least 70 GB free disk space for all models and engine environments.

### 3.2 Clone and check the service

```powershell
git clone https://gitee.com/passbyyou888/TTS-LF.git
cd TTS-LF
python -X utf8 tts_lf_service.py --info
python -X utf8 tts_lf_service.py --engines
```

### 3.3 Prepare models and engine environments

The complete runtime model set is about 27.8 GiB (12 model groups, 475 files). Optional variant weights (43 groups, 588 files, about 167.1 GiB) are listed under `optional_models` in `config/models.json` and are downloaded only when selected by name or with `--include-optional`. Models are stored outside Git and are downloaded from the project's own ModelScope repositories by default. The ModelScope profile is <https://www.modelscope.cn/models/PassByYou888>.

First-time users can use the one-command Python downloader. It needs only the Python standard library, downloads all missing runtime models, resumes interrupted downloads, verifies SHA-256 hashes, and checks the complete tree:

```powershell
# 1. Choose the workspace that will hold models and runtime files
$env:TTS_LAB_ROOT = "<tts-workspace>"

# 2. Inspect the model list, repository names, and sizes (no download)
python -X utf8 scripts\download_all_tts_models.py --list

# 3. Download every missing runtime model and verify it
python -X utf8 scripts\download_all_tts_models.py

# 4. Verify again later (add --hash for full SHA-256)
python -X utf8 scripts\download_all_tts_models.py --check-only

# 5. Optional: download variant weights (not part of the default runtime set)
python -X utf8 scripts\download_all_tts_models.py --models melotts-korean
python -X utf8 scripts\download_all_tts_models.py --include-optional
```

Every repository link, per-engine model list, manual fallback command, and troubleshooting note is collected in [`docs/MODELSCOPE_DOWNLOAD_LINKS.md`](docs/MODELSCOPE_DOWNLOAD_LINKS.md).

The lower-level manifest helper is also available:

```powershell
# Inspect availability without downloading
python -X utf8 download_models.py --check

# Download all missing model files
python -X utf8 download_models.py

# Download only one engine's models
python -X utf8 download_models.py --model kokoro
```

Set `TTS_LAB_ROOT` to choose the data root, or edit `data_root` in `config/service.json`. Each engine has an isolated virtual environment. Full dependency lists and environment creation steps are in [`docs/BUILD_AND_RUN.md`](docs/BUILD_AND_RUN.md); model sources, licenses, and checksums are documented in [`docs/MODEL_DEPLOYMENT.md`](docs/MODEL_DEPLOYMENT.md).

### 3.4 Start and test

```powershell
# One-shot in-process selftest (starts the needed worker)
python -X utf8 tts_lf_service.py --selftest --engine kokoro --text "Hello from TTS-LF."

# Background service on endpoint ipc:tts
powershell -ExecutionPolicy Bypass -File scripts\start_service.ps1

# Python LingoFuse client smoke test
python -X utf8 tests\lf_client_smoke.py ipc:tts kokoro
```

The Python client smoke test sends `tts.info`, `tts.list_engines`, `tts.list_voices`, and `tts.synthesize`, verifies the response, then sends `tts.bye`. For Chinese synthesis, pass Chinese text or run the selftest with any engine whose `languages` list includes `zh`; the protocol is UTF-8 throughout.

### 3.5 Use only one engine (single-engine extraction)

If you want to deploy only one of the engines instead of the full multi-engine checkout, extract it with the canonical command. The extractor keeps the shared Python service shell and only the selected engine adapter, source, dependency freeze, engine configuration, filtered model manifest, and license files. Other engines are removed; models and virtual environments stay in `TTS_LAB_ROOT`.

```powershell
# 1. List the extractable engine IDs and their source requirements
python -X utf8 scripts\extract_engine.py --list

# 2. Extract one engine into a new or empty folder
python -X utf8 scripts\extract_engine.py --engine melotts --out <new-empty-folder>

# 3. Optional: give the extracted service its own endpoint when several run locally
python -X utf8 scripts\extract_engine.py --engine melotts --out <new-empty-folder> --endpoint ipc:tts_melotts
```

Open the generated `README.md` in the extracted folder and follow its six-step acceptance line. The LingoFuse App, endpoint contract, and JSON API stay unchanged, so Pascal or other LingoFuse clients only need the matching endpoint. Full rules, engine specifics, and maintenance guidance are in [`docs/EXTRACT_SINGLE_ENGINE.md`](docs/EXTRACT_SINGLE_ENGINE.md).

---

## 4. Service API and Pascal client

The service exposes UTF-8 JSON over LingoFuse. The main API calls are:

- `tts.info` — service identity, engine count, output directory, endpoint.
- `tts.health` — `tts.info` fields plus engine status, caller tracking, and liveness information.
- `tts.list_engines` — full status rows for all registered engines.
- `tts.list_voices` — voices for one engine.
- `tts.synthesize` — synthesize text to a 16-bit PCM WAV file and return path, duration, sample rate, and RTF metrics.
- `tts.ping`, `tts.bye`, `tts.shutdown` — liveness, caller removal, and controlled shutdown.

Request envelope example:

```json
{"v":1,"seq":7,"data":{"text":"Hello, world.","engine":"kokoro","voice":"3","speed":1.0}}
```

Pascal clients use `clients/pascal/`:

- `TTS.Client.pas` — `TTTSClient`: `Connect`, `Info`, `Health`, `ListEngines`, `ListVoices`, `Synthesize`, `Ping`, `Bye`, `ShutdownService`.
- `TTS.Service.Manager.pas` — `TTTSServiceManager`: attach to an existing service or start `tts_lf_service.py` automatically. Script discovery order is `TTS_LF_ROOT`, then four levels above the executable, then the development repository.
- `TTS.Facade.pas` — high-level `TTTSFacade` wrapper intended for application code that does not need LingoFuse details.
- Pascal Make: `pmmake clients\pascal\pmmake.pms --build --mode=Release` generates or corrects `clients/pascal/demo/tts_demo_cli.lpi` and `clients/pascal/demo/TTSDelphiCompileTest.dproj` and builds the FPC/Lazarus project. The FPC/Lazarus path is verified; the Delphi project still needs the external Z-core unit paths.

Minimal usage:

```pascal
uses TTS.Types, TTS.Facade;

var
  F: TTTSFacade;
  R: TTTSSynthResult;
begin
  F := TTTSFacade.Create(TTS_DEFAULT_ENDPOINT, True, False);
  try
    if F.EnsureReady then
      begin
        R := F.Speak('Hello from Pascal.', 'kokoro');
        if not R.Ok then
          ShowMessage(string(R.ErrorCode) + ': ' + string(R.ErrorMessage));
      end;
  finally
    F.Free;
  end;
end;
```

Full request/response fields, error codes, worker protocol, and configuration keys are in [`docs/API.md`](docs/API.md).

---

## 5. Two GUI demos

Both demos are LCL applications with large, readable UI text, real synthesis through `TTTSClient`, real WAV playback, and live result panels. They are designed for application-layer users who want to see and hear the result immediately.

### 5.1 `_1501_TTS_LF_Studio` — TTS-LF Voice Studio

**Purpose:** single-block synthesis with one-click engine switching across seven featured engine cards, voice selection, speed control, real waveform preview, duration/sample-rate/RTF metrics, playback, and output-folder navigation.

**Click path:** open the program → enter text in the script area → click an engine card such as **Kokoro** → click **Voice** to cycle through available voices → drag **Speed** → click **Synthesize** → click **Audition Voice** on the right → click **Open Folder**.

Screenshot: `demos/screenshots/1501_tts_lf_studio.jpg`.

### 5.2 `_1502_TTS_LF_Dubbing` — Dubbing Studio

**Purpose:** multi-role dialogue synthesis, sequential per-line generation, proportional timeline, total runtime / average RTF metrics, per-line audition, and gapless episode playback.

**Click path:** open the program → edit dialogue in the three role cards → click **Synthesize All** → click a role-card play button or a **Rendered Lines** row to audition one line → click **Play Episode** → click **Open Folder**.

Screenshot: `demos/screenshots/1502_tts_lf_dubbing.jpg`.

Build and run commands are in [`docs/BUILD_AND_RUN.md`](docs/BUILD_AND_RUN.md) §7.3.

---

## 6. Verification summary

- **Python service:** 8 enabled engines pass `tts_lf_service.py --selftest --engine <id>` with `ok: true`.
- **Python client smoke:** 8/8 engines pass `tests/lf_client_smoke.py`; evidence is in `source-data/lingofuse_smoke/`.
- **Kokoro:** ~4.8 s of 24 kHz audio from a typical short prompt; inference RTF about 0.30.
- **MeloTTS:** ~5.6 s of 44.1 kHz audio; CPU RTF about 1.8.
- **GPU engines:** Chatterbox, VoxCPM2, Spark-TTS, GPT-SoVITS, CosyVoice2, and IndexTTS-2 pass self-test and client smoke on a CUDA-capable GPU; measured metrics are recorded in `docs/BUILD_AND_RUN.md` §10.
- **Pascal CLI:** `_1500_TTS_CLI.exe --auto` passes 11/11 checks and automatically starts the service when `TTS_LF_ROOT` points to the service root.
- **Pascal GUI demos:** both demos exit 0 against the real local service. `_1501_TTS_LF_Studio` synthesizes 3.492 s of 24 kHz audio (RTF 0.364, 62 waveform peaks). `_1502_TTS_LF_Dubbing` completes 3/3 lines (10.057 s total, average RTF 1.428). Fresh screenshots are 1280×840 and captured without a mouse cursor.
- **Delphi compatibility:** `dcc32` and `dcc64` compile the Pascal client units including `TTS.Facade` with exit code 0. This is a compile-compatibility claim only; runtime validation uses FPC 3.2.2.

---

## 7. Limitations and notes

- `indextts2` is enabled and GPU-verified on a CUDA GPU (Python 3.11, torch 2.6.0+cu124); its main weights, four `hf_cache/` auxiliary files, and w2v-BERT 2.0 are published in ModelScope and included in the runtime manifest. The worker stages `w2v-bert-2.0` under the expected `hf_cache/` path at startup.
- GPT-SoVITS Chinese synthesis uses the `g2pw-model` manifest group (G2PWModel, 607.8 MB), published in `PassByYou888/tts-lf-gpt-sovits` and downloaded automatically by the model downloader.
- Optional variant weights are listed under `optional_models` in `config/models.json` (43 groups, 588 files, about 167.1 GiB): the earlier seven groups (MeloTTS Korean, VoxCPM-0.5B, IndexTTS-1.5/2.5, GPT-SoVITS v2Pro/v3/v4/v5, Chatterbox upstream weights, and CosyVoice2 ONNX components), the 2026-12-22 extension groups (MeloTTS English base/v2, IndexTTS-1, CosyVoice-300M/SFT/Instruct, F5-TTS Base, five Chatterbox multilingual variants, Drama-3, and the Qwen3-TTS 12 Hz family), and the 2026-12-23 completion groups (MeloTTS English/Spanish/French/Japanese, Kokoro v1.0/zh-pth/zh-v1.1, VoxCPM1.5, Chatterbox Turbo and Mandarin, plus the standalone extended models CosyVoice3, OpenAudio S1 Mini, Fish Speech 1.5, F5-TTS Emilia-ZH-EN, OpenVoiceV2, ChatTTS, and Fish S2 Pro). They are selectable with the downloader, are skipped by default, and have not been integrated into runtime workers.
- ModelScope repository integration is complete: all 43 optional groups and all 12 runtime groups are listed in `config/models.json` with self-hosted repositories and per-file hashes; the standalone extended models are downloaded into `models/extended/<name>` and are documented in [`docs/MODELSCOPE_DOWNLOAD_LINKS.md`](docs/MODELSCOPE_DOWNLOAD_LINKS.md).
- GPU memory note: all engines are loaded lazily and retained by the service. On the 24 GB CUDA GPU, seven resident workers used about 20.6 GiB and loading all eight together exceeded VRAM. Use a 32 GB+ GPU for all eight resident engines, or run memory-heavy engines in separate service configurations when GPU memory is limited.
- The eight enabled engines were verified in the current Windows x64 environment; other platforms may require rebuilding runtime DLLs and engine environments.
- `spark-tts` weights are published under **CC-BY-NC-SA-4.0 (non-commercial only)**; the optional `f5-tts-base` group is **CC-BY-NC-4.0 (non-commercial only)**; `indextts2` / IndexTTS-2.5 weights follow Bilibili's separate model license; the IndexTTS-2 `hf_cache/semantic_codec_model.safetensors` auxiliary file is **CC-BY-NC-4.0 (non-commercial only)**; and optional `drama-3` uses the Fish Audio Community License (read its upstream LICENSE before any use). Check `THIRD_PARTY_NOTICES.md` before commercial use.
- Demo screenshots are taken from the real running application. They contain no cursor or internal host information.

---

## 8. License

TTS-LF original code and documentation are licensed under Apache-2.0. Third-party engines, bindings, and model weights retain their own licenses; see [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

---

## 9. Documentation

- [`docs/BUILD_AND_RUN.md`](docs/BUILD_AND_RUN.md) — full build, environment, runtime, CLI, Delphi, and GUI demo instructions.
- [`docs/EXTRACT_SINGLE_ENGINE.md`](docs/EXTRACT_SINGLE_ENGINE.md) — one-command single-engine extraction rules, engine list, six-step acceptance line, and endpoint sharing.
- [`docs/MODELSCOPE_DOWNLOAD_LINKS.md`](docs/MODELSCOPE_DOWNLOAD_LINKS.md) — every ModelScope repository link, the beginner download walkthrough, and troubleshooting.
- [`docs/MODEL_DEPLOYMENT.md`](docs/MODEL_DEPLOYMENT.md) — model manifest, ModelScope repositories, licenses, and checksum procedures.
- [`docs/API.md`](docs/API.md) — protocol, error codes, Pascal/Python clients, and configuration reference.
- [`docs/TTS_OPEN_SOURCE_SURVEY.md`](docs/TTS_OPEN_SOURCE_SURVEY.md) — upstream project survey and selection rationale.
- [`PLATFORM_COMPATIBILITY.md`](PLATFORM_COMPATIBILITY.md) — engine-by-engine verification matrix and platform notes.

---

## Dependencies

- This repository is a standalone project and declares no mandatory dependency on other repositories in the family; toolchains, third-party components, models and other build/runtime requirements are described in the corresponding sections above.

---

## 10. Technology systems

Grouped by project source-files:

- Audio codec and speech systems (S16)
- Cross-language RPC and distributed systems (S07)
- AI systems (S17)

---

## 11. Code statistics

- Code lines (non-empty, non-comment): 119,698
- Physical lines: 150,972
- Code files: 625
- Language breakdown: Python 112,212 lines (93.7%); Pascal 5,163 lines (4.3%); Shell/Bat/PS 2,323 lines (1.9%)
- Counting method: code lines are non-empty, non-comment lines; binaries, forms, and project description files are excluded.

---

## 12. Hypothetical AI regeneration cost estimate

> Note: this repository's code was not necessarily generated entirely by AI; much of it may have been written by humans. The following is only a hypothetical estimate of "if the entire project were regenerated from scratch by AI" and does not represent actual expenses. Prices use December 2026 API list prices (USD 1 ≈ CNY 7.1); assume daytime work (no DeepSeek night discount), and statistically an average project fails three or more times; this estimate conservatively assumes 3 failures (1 successful attempt + 3 failed retries = 4 attempts), with each attempt costing input at 5× source tokens and output at 2× source tokens, excluding cache and Batch discounts.
>
> Projects are not built from thin air; they emerge through repeated failures, setbacks, and retries — that is the norm for AI-agent project development. Before agents and AI became widespread, the author often overturned his own designs and architecture; each overturn was progress, and each meant starting again. Traces of this can be seen in the evolution from ZServer4D, and from ZNet to ZNetV2.

- Source size: ~1,721,159 tokens (sampled at 3.34 characters/token)
- Assumed token consumption: input ~34,423,180 tokens, output ~13,769,272 tokens
- DeepSeek (deepseek-v4-pro daytime pricing): ~CNY 682 (USD 96.00)
- Claude (Claude Sonnet 5.5/5.6): ~CNY 1,466 (USD 207)
- GPT (GPT-6.2 Sol): ~CNY 1,466 (USD 207)

---

## 13. Screenshots

Real screenshots from the running LCL demos (1280×840, no mouse cursor).

`_1501_TTS_LF_Studio` — Voice Studio:

![TTS-LF Voice Studio](demos/screenshots/1501_tts_lf_studio.jpg)

`_1502_TTS_LF_Dubbing` — Dubbing Studio:

![TTS-LF Dubbing Studio](demos/screenshots/1502_tts_lf_dubbing.jpg)

---

## Licensing and legal risk self-assessment checklist

> This checklist is an engineering self-assessment. It is not legal advice and does not warrant clean title; read the root `LICENSE`, `THIRD_PARTY_NOTICES.md` and `LICENSES/` before use or distribution.

- **Root license**: Apache-2.0 (see the root `LICENSE`); third-party components retain their own licenses.
- **Source redistribution**: keep the root `LICENSE`, copyright notices, source-file headers and third-party license notices; when modifying third-party files, keep the original notices and state the changes.
- **Binary and model distribution**: ship this repository's license and third-party notices with the package; if Release assets contain third-party libraries or models, attach their full license texts and attribution as required upstream.
- **Commercial / closed-source distribution**: check the attribution, source-code availability, patent and redistribution obligations of the root license and every third-party license.
- **Patents and standards**: where codecs, algorithms, models or industry standards are involved, the repository license grants no patent license; perform your own FTO / patent assessment before commercial distribution.
- **No warranty**: the software is provided "as is", without warranties of merchantability, fitness for a particular purpose or non-infringement; use at your own risk.
- **Conclusion**: if you cannot accept any residual risk above, replace the relevant components, obtain a license, or stop using or distributing the project.

## About the author

**Lao Zhang (QQ: 600585)** — independent developer (PassByYou888), maintaining the Z-family open-source projects. Projects and feedback: <https://github.com/PassByYou888>.

<!-- ZMODELS:START -->
## Available Models (ModelScope PassByYou888)

The local models used by this project are hosted by [PassByYou888](https://www.modelscope.cn/organization/PassByYou888) on ModelScope (4 applicable models). See [MODELS.md](MODELS.md) for each model's role in this project, upstream origin, license and download command. Web archive: [zpascal.net/models.html](https://zpascal.net/models.html).

Applicable models: `moss-tts-nano-100m`, `vibevoice-1.5b`, `moss-ttsd-v0.5`, `step-audio-tts-3b`
<!-- ZMODELS:END -->
