# TTS-LF Platform Compatibility

This document records the tested platform baseline, engine compatibility, Pascal compiler status, and known constraints for TTS-LF. Paths are written as placeholders: `<repo>` for the cloned repository and `<TTS_LAB_ROOT>` for the data root configured in `config/service.json`.

## 1. Tested baseline

- Operating system: Windows x64 (service, engine workers, LCL demos).
- Service Python: Python 3.10+ (tested with Python 3.14) using standard-library runtime dependencies only.
- Engine Python: Python 3.11 for all isolated engine environments.
- Accelerator: CPU-only execution for Kokoro and MeloTTS; CUDA-capable GPU tested for Chatterbox, VoxCPM2, Spark-TTS, GPT-SoVITS v2, and CosyVoice2.
- Pascal runtime verification: FPC 3.2.2 + Lazarus 4.8 LCL on Windows x64.
- Pascal compile-compatibility verification: RAD Studio 37.0 (Delphi 13) `dcc32.exe` and `dcc64.exe`, exit code 0, warnings/hints only. No Delphi runtime demo is provided; runtime acceptance uses FPC 3.2.2.
- IPC runtime: LingoFuse Python bindings in `vendor/lingofuse`; native runtime DLLs are required under `deploy/` and beside each demo executable.

## 2. Engine status

All enabled engines are reachable through the Python service, LingoFuse IPC, the Python smoke client, and the Pascal client. The model files are not stored in Git; `download_models.py --check` verifies local availability.

- `kokoro` — enabled; Kokoro-82M v1.1 ONNX via sherpa-onnx; CPU; 24 kHz; verified with service selftest, Python smoke, Pascal CLI, and both LCL demos.
- `melotts` — enabled; MeloTTS Chinese/English via PyTorch; CPU; 44.1 kHz; verified with service selftest, Python smoke, Pascal CLI, and Dubbing Studio (Chinese voice).
- `chatterbox` — enabled; Chatterbox Multilingual; CUDA-capable GPU; 24 kHz; verified with service selftest and Python smoke.
- `voxcpm2` — enabled; VoxCPM2; CUDA-capable GPU; 48 kHz; verified with service selftest and Python smoke.
- `spark-tts` — enabled; Spark-TTS-0.5B; CUDA-capable GPU; 16 kHz; verified with service selftest and Python smoke. Weights are CC-BY-NC-SA-4.0 (non-commercial).
- `gpt-sovits` — enabled; GPT-SoVITS v2; CUDA-capable GPU; 32 kHz; verified with service selftest and Python smoke. The G2PW text-front-end resource is published in `PassByYou888/tts-lf-gpt-sovits` and covered by the `g2pw-model` manifest group.
- `cosyvoice2` — enabled; CosyVoice2-0.5B; CUDA-capable GPU; 24 kHz; verified with service selftest and Python smoke. The Pascal Studio demo skips eager voice enumeration for this engine and lets the service use its default voice.
- `indextts2` — disabled by default; the main IndexTTS-2 weights, the four `hf_cache/` auxiliary files (`hf_cache/semantic_codec_model.safetensors`, `hf_cache/campplus_cn_common.bin`, `hf_cache/bigvgan/config.json`, `hf_cache/bigvgan/bigvgan_generator.pt`), and `w2v-bert-2.0` are now published and included in the runtime manifest. The engine remains excluded from the enabled count and GPU runtime verification until the worker and environment integration is completed.

## 3. Pascal compatibility

- **FPC 3.2.2 / Lazarus:** runtime verified. The CLI and both LCL GUI demos compile and run on Windows x64.
- **Delphi 37.0:** compile-compatible only. `dcc32` and `dcc64` build `TTSDelphiCompileTest.dpr` with exit code 0 after the uses clause includes `TTS.Facade`. This verifies syntax and unit availability only.
- **DLL placement:** 4 native LingoFuse DLLs must be present in `deploy/` for the service build and beside each compiled executable. Python bindings are self-contained under `vendor/lingofuse`.
- **Service discovery:** `TTS_LF_ROOT` takes priority, followed by explicit configured paths. `TTTSServiceManager` searches `TTS_LF_ROOT`, then four parent levels of the executable directory, then the development repository root.

## 4. Cross-platform notes

- The service logic and engine workers are Python-based and are not intentionally tied to Windows drive letters; `TTS_LAB_ROOT` and `${TTS_LAB_ROOT}` placeholders are used throughout configuration.
- The LCL GUI demos use Windows-specific `winmm` playback and `PrintWindow` capture, so they target Windows x64.
- Engine environments use Windows layout (`Scripts/python.exe`) and Windows CUDA wheels for the GPU engines. Linux support would require rebuilding environments and providing the appropriate native LingoFuse runtime; it has not been verified.
- macOS has not been verified.

## 5. Verification evidence

- `source-data/demo/_1500_TTS_CLI_result.json` — Pascal CLI 11/11 PASS with automatic service start through `TTS_LF_ROOT`.
- `source-data/demo/_1501_TTS_LF_Studio_result.json` — Voice Studio real run: exit 0, Kokoro 3.496 s @ 24 kHz, RTF 0.316, 62 waveform peaks, 1280×840 screenshot.
- `source-data/demo/_1502_TTS_LF_Dubbing_result.json` — Dubbing Studio real run: exit 0, 3/3 segments, total 9.978 s, average RTF 1.484, 1280×840 screenshot.
- `source-data/lingofuse_smoke/` — 7/7 enabled engines pass the Python LingoFuse client smoke test.
- `source-data/delphi_compile/dcc32.log` and `dcc64.log` — Delphi compile-compatibility logs, exit code 0.
- `demos/screenshots/1501_tts_lf_studio.jpg` and `1502_tts_lf_dubbing.jpg` — current real screenshots, 1280×840, no mouse cursor.

## 6. Known limitations

- `indextts2` remains disabled pending engine worker and environment integration; its model files and auxiliary files are published in ModelScope and covered by the runtime manifest.
- Optional variant weights in `optional_models` (26 groups, 220 files, about 128.1 GiB; including MeloTTS English, IndexTTS-1, CosyVoice-300M variants, F5-TTS Base, five more Chatterbox languages, Drama-3, and the Qwen3-TTS 12 Hz family in addition to the earlier seven groups) are selectable and verifiable through the downloader but are not wired into the runtime adapters.
- Among the earlier standalone survey models, F5-TTS is now selectable through the `f5-tts-base` optional group; CosyVoice3, OpenAudio S1 Mini, Fish Speech 1.5, OpenVoiceV2, ChatTTS, and Fish S2 Pro remain standalone repositories outside the manifest and are not wired into the runtime adapters.
- Only FPC runtime behavior is claimed for the Pascal demos. Delphi support is compile compatibility only.
- Model check and hash checks are available through `scripts/download_all_tts_models.py --check-only --hash` or `download_models.py --check --hash`; run them after any manual filesystem change.

## 7. Review record

- 2026-12-22: translated documentation and demo UI to English; re-ran the real U-disk service demos, refreshed screenshots and evidence, and verified the service/manifest/build gates. See `docs/BUILD_AND_RUN.md` §10 and the repository WorkLog for details.
- 2026-12-22: added the beginner all-model downloader and centralized ModelScope link guide; published G2PWModel in the self-hosted GPT-SoVITS repository and verified 12/12 runtime model groups against the public ModelScope API and local files.
- 2026-12-22 (later update): completed the self-hosted ModelScope repositories with the IndexTTS-2 auxiliary files and the initial optional TTS variants; expanded `config/models.json` to 12 runtime groups (475 files) plus the initial 7 optional groups (63 files), added `--include-optional` support to the downloaders, and verified all manifest paths, sizes, and SHA-256 values against the public ModelScope API.
- 2026-12-22 (extension batch): added 19 more optional groups (157 files, about 102.1 GiB) covering MeloTTS English, IndexTTS-1, CosyVoice-300M variants, F5-TTS Base, Chatterbox multilingual variants, Drama-3, and Qwen3-TTS; manifest is now 12 runtime groups (475 files) plus 26 optional groups (220 files, about 128.1 GiB).