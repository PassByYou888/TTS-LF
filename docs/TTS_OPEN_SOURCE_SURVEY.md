# TTS-LF Open-Source TTS Survey and Selection (2026-12-21)

This document records the upstream TTS project survey used to choose the engines behind TTS-LF. Selection favored projects with strong community adoption, active maintenance, modern architectures, practical usage examples, clear license terms, and a viable path to offline or local inference through LingoFuse.

## 1. Evaluation criteria

- **Popularity and adoption:** GitHub/ModelScope visibility, community activity, downstream demos and integrations, and availability of practical usage examples.
- **Modern architecture:** actively developed models rather than legacy pipeline-only projects; support for current PyTorch/ONNX runtimes and contemporary voice-cloning or multilingual features.
- **License clarity:** explicit license terms. Non-commercial licenses are accepted only when clearly disclosed and kept out of commercial claims.
- **Deployment fit:** ability to pin source revisions, run without forced network calls after model setup, and expose a stable Python adapter boundary.
- **Language coverage:** Chinese support is required for TTS-LF; English and additional languages are preferred.
- **Reproducibility:** fixed revisions, pinned dependency freezes, checksummed model files, and observable startup/inference paths.

## 2. Shortlisted engines

### 2.1 Enabled engines (verified)

- **Kokoro-82M v1.1** — very popular lightweight TTS model; 82M parameters; modern ONNX inference through sherpa-onnx; fast CPU synthesis; Chinese/English/Japanese coverage; Apache-2.0. It is the default engine because it gives the best first-run experience and low resource requirements.
- **MeloTTS** — widely used open-source multilingual TTS from MyShell; MIT license; strong Chinese and English support; CPU-friendly PyTorch inference. Selected as a second CPU engine and for the Chinese female voice in the Dubbing Studio demo.
- **Chatterbox Multilingual** — Resemble AI's modern multilingual TTS; MIT license; expressive English and broad language support; active upstream community. Selected for high-quality multilingual synthesis.
- **VoxCPM2** — OpenBMB's end-to-end tokenizer-free TTS; Apache-2.0; 48 kHz output; modern architecture with strong community interest. Selected for high-fidelity output.
- **Spark-TTS-0.5B** — SparkAudio's Qwen2.5-based TTS; modern LLM-backed architecture; 16 kHz output. Selected for its compact LLM-TTS design and active usage. Its weights use **CC-BY-NC-SA-4.0**, which TTS-LF discloses explicitly.
- **GPT-SoVITS v2** — one of the most widely adopted open-source voice-cloning projects in the Chinese community; MIT code license; few-shot cloning; multilingual support. Selected for cloning workflows and practical community demand.
- **CosyVoice2-0.5B** — Alibaba FunAudioLLM's modern zero-shot TTS; Apache-2.0; strong Chinese/English performance and multilingual cloning; active ecosystem. Selected for zero-shot voice cloning.

### 2.2 Registered but disabled

- **IndexTTS-2** — Bilibili's emotionally and duration-controllable zero-shot TTS; Apache-2.0 code with a separate model license. The main weights are present in the manifest, but auxiliary files are not yet in the project's published model set, so the engine stays disabled rather than downloading from an unapproved source.

## 3. Other projects evaluated for ModelScope publication

The project also downloaded and published standalone ModelScope model repositories for additional popular TTS models. They are not yet wired into the runtime adapters, but are retained for future integration and evaluation:

- **Fun-CosyVoice3-0.5B** — newer CosyVoice generation; multilingual zero-shot cloning; upstream Apache-2.0 terms.
- **OpenAudio S1 Mini** — Fish Audio's expressive multilingual TTS; 13 languages; CC-BY-NC-SA-4.0.
- **Fish Speech 1.5** — widely adopted multilingual TTS and voice conversion; CC-BY-NC-SA-4.0.
- **F5-TTS (Emilia-ZH-EN)** — popular flow-matching zero-shot TTS with strong Chinese/English results; CC-BY-NC-4.0.
- **OpenVoiceV2** — MyShell's tone-color conversion toolkit; MIT license; useful as a voice-style layer.
- **ChatTTS** — conversational Chinese/English TTS with large community attention; model card marks CC-BY-NC-4.0 and upstream code is AGPL-3.0.
- **Fish S2 Pro** — Fish Audio's high-expressiveness multilingual model; Fish Audio Research License (research/non-commercial free; commercial use requires authorization).

## 4. Deferred or rejected directions

- **Legacy single-speaker TTS projects** with little recent activity were not selected as primary engines because they do not meet the modernization requirement.
- **Cloud-only APIs** were excluded because TTS-LF is designed for local, offline-friendly execution.
- **Unclear or incompatible licensing** projects were not enabled in the default runtime; any non-commercial model is clearly separated in documentation and `THIRD_PARTY_NOTICES.md`.
- **Early-stage projects without reproducible packaging or stable interfaces** were kept out of the verified runtime set until they provide a maintainable adapter path.

## 5. Mapping from survey to runtime

The final runtime set enables seven engines (`kokoro`, `melotts`, `chatterbox`, `voxcpm2`, `spark-tts`, `gpt-sovits`, `cosyvoice2`) and keeps `indextts2` registered but disabled. Each enabled engine has an isolated Python virtual environment, a pinned dependency freeze, a service adapter, a self-test path, and LingoFuse client smoke coverage. See `PLATFORM_COMPATIBILITY.md` for the verification matrix and `docs/MODEL_DEPLOYMENT.md` for model source and checksum details.