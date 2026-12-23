# Extracting One Engine from TTS-LF

This guide defines the supported way to take one TTS engine out of the multi-engine TTS-LF repository as a standalone Python service. It is intended for users who want to try all engines from the main checkout, but deploy only one engine for their own application.

The rule is one command, one engine, one new folder. Do not copy files by hand.

## Quick start

From a TTS-LF checkout:

```powershell
python -X utf8 scripts\extract_engine.py --list
python -X utf8 scripts\extract_engine.py --engine melotts --out <new-empty-folder>
```

For example, if the full repository contains five TTS engines and the application needs only MeloTTS, extract only `melotts`. The output folder contains the shared Python service shell plus the MeloTTS adapter, MeloTTS source, MeloTTS dependency list, selected license files, and a filtered model manifest. It does not contain the other four engine adapters, sources, dependency lists, or model groups.

Preview without writing files:

```powershell
python -X utf8 scripts\extract_engine.py --engine melotts --out <new-empty-folder> --dry-run
```

Use a different LingoFuse endpoint if another TTS service already owns `ipc:tts`:

```powershell
python -X utf8 scripts\extract_engine.py --engine melotts --out <new-empty-folder> --endpoint ipc:tts_melotts
```

The destination must be a new or empty folder. The extractor refuses to overwrite a non-empty folder or reuse an existing destination.

## Available engine IDs

- `kokoro`: Kokoro-82M v1.1 via sherpa-onnx ONNX; no upstream Python source folder is needed (`engines/` is not required); adapter `kokoro_sherpa`.
- `melotts`: MeloTTS; includes `engines/MeloTTS`, the `patches/melotts/` patch, and `scripts/setup_engines.py` for the pinned upstream checkout option; adapter `melotts`.
- `cosyvoice2`: CosyVoice2-0.5B; includes `engines/CosyVoice`; adapter `cosyvoice2`.
- `gpt-sovits`: GPT-SoVITS v2; includes `engines/GPT-SoVITS` plus the minimal prompt audio subset `engines/CosyVoice/asset/zero_shot_prompt.wav`; adapter `gptsovits`.
- `indextts2`: IndexTTS-2; includes `engines/index-tts` plus the minimal prompt audio subset `engines/CosyVoice/asset/cross_lingual_prompt.wav` and `engines/CosyVoice/asset/zero_shot_prompt.wav`; adapter `indextts`.
- `spark-tts`: Spark-TTS-0.5B; includes `engines/Spark-TTS`; adapter `sparktts`.
- `voxcpm2`: VoxCPM2; includes `engines/VoxCPM`; adapter `voxcpm`.
- `chatterbox`: Chatterbox Multilingual; includes `engines/chatterbox`; adapter `chatterbox`.

The minimal `engines/CosyVoice/asset` files for `gpt-sovits` and `indextts2` are prompt-reference audio assets only. They do not enable or include the CosyVoice2 engine.

## What the extraction keeps

- Shared Python service entry: `tts_lf_service.py`.
- Shared Python package: `src/ttslf/__init__.py`, `config.py`, `engine.py`, `lfbridge.py`, `proto.py`.
- Shared worker launcher: `src/ttslf/workers/__init__.py` and `worker_main.py`.
- Exactly one engine adapter under `src/ttslf/workers/`.
- Exactly one dependency freeze: `requirements/engine-<engine>-py311.txt`.
- Exactly one engine configuration in `config/service.json`; that engine becomes the default.
- A filtered `config/models.json` containing only model groups whose `used_by` list includes the selected engine. Shared groups are kept when the selected engine needs them.
- The selected engine source under `engines/` and any required minimal prompt assets.
- Model download and service helpers: `download_models.py`, `scripts/download_models.py`, `scripts/download_all_tts_models.py`, `scripts/fetch_runtime.ps1`, `scripts/start_service.ps1`, `scripts/run_selftest.ps1`, `scripts/setup_engines.py` for MeloTTS, and `tests/lf_client_smoke.py`.
- Vendored LingoFuse Python bindings under `vendor/lingofuse`.
- Root `LICENSE`, `THIRD_PARTY_NOTICES.md`, and the selected upstream license files under `LICENSES/`.
- A generated `README.md` with the selected engine details and the six-step workflow.

## What the extraction removes

- Every other engine adapter under `src/ttslf/workers/`.
- Every other engine folder under `engines/`.
- Every other `requirements/engine-*.txt` dependency list.
- Other engines' runtime and optional model groups from `config/models.json`.
- Other engines from `config/service.json`.
- Pascal clients, GUI demos, screenshots, source-data evidence, and multi-engine guides.

Model weights, virtual environments, generated audio, and logs are never copied into the extracted source folder. They remain under the data root selected by `TTS_LAB_ROOT`.

## Six-step acceptance line

After extraction, open the generated `README.md` in the extracted folder and follow its six steps from that folder:

1. Set `TTS_LAB_ROOT` and create the `envs`, `repos`, `models`, `out`, and `logs` directories.
2. Run `scripts/download_all_tts_models.py --list`, download the runtime models, and verify with `--check-only --hash`.
3. Prepare the engine source under `repos/` as described by the generated README. For MeloTTS, either copy the included patched snapshot or run `scripts/setup_engines.py`.
4. Create the isolated Python 3.11 environment named by the engine configuration and install the single retained requirements file. Install a matching PyTorch build first when the requirements file omits or pins a platform-specific PyTorch build.
5. Run `scripts/fetch_runtime.ps1` with a directory containing the four LingoFuse runtime DLLs so they are placed under `deploy/`.
6. Check `tts_lf_service.py --engines`, run the engine selftest, start the service, and run `tests/lf_client_smoke.py <endpoint> <engine>`.

The extraction is accepted when step 6 reports exactly one engine, the selftest produces a WAV, and the LingoFuse smoke test passes on the selected endpoint.

## External language contract

The service keeps the same App name `TTS`, the same endpoint when `--endpoint` is not supplied, and the same UTF-8 JSON APIs: `tts.info`, `tts.health`, `tts.list_engines`, `tts.list_voices`, `tts.synthesize`, `tts.ping`, `tts.bye`, and `tts.shutdown`.

Pascal or other LingoFuse clients do not need a protocol change. The only visible difference is that `tts.list_engines` returns the single extracted engine. If several extracted services run on one machine, give each a unique endpoint with `--endpoint` and point the corresponding client at that endpoint.

## Multiple engines and shared data

- One extraction equals one engine. To use a second engine, extract a second folder; do not merge workers or manifests manually.
- Multiple extracted services may point at the same `TTS_LAB_ROOT` so they share downloaded models and the `repos` layout. Each service still uses its own engine environment name under `envs/` and its own endpoint.
- Shared model groups remain in each manifest when their `used_by` list names the selected engine. The original ModelScope repository, destination path, size, and SHA-256 fields are preserved.
- To upgrade, extract a fresh folder and point `TTS_LAB_ROOT` at the existing models and environments. Keep the previous extracted folder until the new one passes the acceptance line.
- A consumer who only runs one engine may keep only the extracted folder and its `TTS_LAB_ROOT` data; the full multi-engine checkout is needed only for a new extraction or another engine.

## Troubleshooting

- `destination already exists and is not empty`: choose a new empty folder; the extractor will not delete user files.
- `unknown engine`: run `--list` and copy an exact engine ID.
- Endpoint collision with another local service: re-extract with a unique `--endpoint`, then use that endpoint in the smoke test and client.
- Missing prompt audio for `gpt-sovits` or `indextts2`: use the extractor output; do not copy the whole CosyVoice engine to recover those files.
