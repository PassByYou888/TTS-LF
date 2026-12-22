# Third-Party Notices

TTS-LF original source code and documentation are licensed under the Apache License 2.0. The repository integrates or references the third-party software, runtime components, and model weights listed below. Each third-party component remains under its own license; nothing in TTS-LF's Apache-2.0 license changes those terms.

Model weights and engine virtual environments are not stored in the Git repository. They are downloaded from the project's self-hosted ModelScope repositories or the upstream sources named in `config/models.json` and `docs/MODEL_DEPLOYMENT.md`. Always check the upstream model card and license files before redistribution or commercial use.

## Runtime and bindings

- **LingoFuse Python bindings** (`vendor/lingofuse/`) — MIT License. The Python binding sources are vendored in this repository. The native runtime DLLs (`LingoFuse64.dll`, `z_ipc_64.dll`, `mimalloc64.dll`, `mimalloc-redirect.dll`) are separate LingoFuse binaries and are not redistributed by TTS-LF; obtain them from a LingoFuse distribution or your own build and comply with their license.
- **mimalloc** — MIT License (as part of the LingoFuse runtime distribution).
- **zNet / z_ipc runtime** — distributed with LingoFuse; see the corresponding LingoFuse notices.

## TTS engines and model weights

- **Kokoro-82M v1.1** and **sherpa-onnx** — Apache-2.0. Upstream projects: `k2-fsa/sherpa-onnx` (including the `tts-models` release archive) and `hexgrad/kokoro`. The ONNX multilingual package is distributed via sherpa-onnx releases.
- **MeloTTS** — MIT License. Upstream: `myshell-ai/MeloTTS`; Chinese checkpoint: `myshell-ai/MeloTTS-Chinese`; optional Korean model: `myshell-ai/MeloTTS-Korean`; optional English models: `myshell-ai/MeloTTS-English` (`melotts-en-base`), `myshell-ai/MeloTTS-English-v2` (`melotts-en-v2`), plus optional language variants `melotts-en`, `melotts-es`, `melotts-fr`, and `melotts-ja`. The runtime also uses BERT tokenizers and weights from `google-bert/bert-base-multilingual-uncased` and `google-bert/bert-base-uncased` (Apache-2.0).
- **Chatterbox Multilingual** — MIT License. Upstream: `resemble-ai/chatterbox`. Optional upstream English/multilingual weights are published in the same self-hosted repository and listed as the `chatterbox-original` optional group. Additional MIT-licensed optional groups: `chatterbox-turbo`, `chatterbox-zh-cmn`, `chatterbox-pt-br`, `chatterbox-es-mx-latam`, `chatterbox-es-es`, `chatterbox-pt-pt`, and `chatterbox-hi`.
- **VoxCPM2** — Apache-2.0. Upstream: `OpenBMB/VoxCPM`. Optional VoxCPM-0.5B (`voxcpm-0.5b`) and VoxCPM 1.5 (`voxcpm1.5`) weights are published in the same self-hosted repository and listed as optional groups.
- **Spark-TTS-0.5B** — **CC-BY-NC-SA-4.0 (non-commercial only)**. Upstream: `SparkAudio/Spark-TTS`. The upstream license changed from Apache-2.0 to CC-BY-NC-SA-4.0; commercial use requires separate permission from the rights holder.
- **GPT-SoVITS** — MIT License for the upstream project (`RVC-Boss/GPT-SoVITS`, also mirrored under `bilibili/GPT-SoVITS`). The v2 pretrained weights include `chinese-roberta-wwm-ext-large` and `chinese-hubert-base`; optional official v2Pro/v3/v4/v5 pretrained variants and BigVGAN 24 kHz components are listed as the `gpt-sovits-variants` optional group. Refer to the upstream model card and license notes for the exact weight terms. The G2PW Chinese grapheme-to-phoneme resource is now published under `PassByYou888/tts-lf-gpt-sovits` (`G2PWModel/`) and listed as the `g2pw-model` manifest group; its upstream model repository is `kamiorinn/g2pw` (Apache-2.0 label) and the upstream attribution also includes `GitYCC/g2pW`, `pypinyin-g2pW`, and PaddleSpeech. Verify the upstream notices before redistribution.
- **CosyVoice2-0.5B** — Apache-2.0. Upstream: `FunAudioLLM/CosyVoice`; model: `iic/CosyVoice2-0.5B` / `FunAudioLLM/CosyVoice2-0.5B`. Optional ONNX export components are published in the same repository and listed as the `cosyvoice2-onnx` optional group. The extension batch adds Apache-2.0 optional groups `cosyvoice-300m`, `cosyvoice-300m-sft`, and `cosyvoice-300m-instruct` (upstream `iic/CosyVoice-300M`, `iic/CosyVoice-300M-SFT`, `iic/CosyVoice-300M-Instruct`; the upstream model cards do not list a separate license, so the FunAudioLLM CosyVoice repository Apache-2.0 license is used as the reference).
- **IndexTTS-2 / IndexTTS-2.5** — Code Apache-2.0 (`index-tts/index-tts`); model weights are subject to Bilibili's separate model license. IndexTTS-2.5 is listed as the `indextts-2.5` optional group. The runtime `indextts2` group now includes the four `hf_cache/` auxiliary files: `semantic_codec_model.safetensors` from `amphion/MaskGCT` is **CC-BY-NC-4.0 (non-commercial only)**; `campplus_cn_common.bin` from `iic/speech_campplus_sv_zh-cn_16k-common` is Apache-2.0; `bigvgan/config.json` and `bigvgan/bigvgan_generator.pt` from `nvidia/bigvgan_v2_22khz_80band_256x` are MIT. The engine is enabled and verified locally; the upstream source is vendored at `engines/index-tts/` and the worker environment is documented in `requirements/engine-indextts2-py311.txt`. Review the upstream license terms before redistribution.
- **IndexTTS-1.5** — Apache-2.0 per the upstream `IndexTeam/IndexTTS-1.5` model repository; listed as the `indextts-1.5` optional group.
- **IndexTTS-1** — Apache-2.0 per the upstream `IndexTeam/Index-TTS` model card; listed as the `indextts-1` optional group.
- **w2v-BERT 2.0** — MIT License. Upstream: `facebook/w2v-bert-2.0`. Loaded by the enabled IndexTTS-2 worker (staged under `models/indextts2/hf_cache/w2v-bert-2.0`); the runtime manifest pins the three files loaded by the model, while the self-hosted repository also mirrors the full seven-file upstream tree.

## Extension model weights added on 2026-12-22 (optional groups)

- **F5-TTS Base / v1 Base** — **CC-BY-NC-4.0 (non-commercial only)**. Upstream: `AI-ModelScope/F5-TTS`; published in `PassByYou888/tts-lf-f5-tts` prefix `f5-tts-base` and listed as optional group `f5-tts-base`. Do not use commercially.
- **Drama-3** — Fish Audio Community License (`other` in ModelScope; upstream license name `fish-audio-research-license`). Upstream: `fishaudio/drama-3`; published in `PassByYou888/tts-lf-drama-3` and listed as optional group `drama-3` (38.65 GiB). Read the upstream LICENSE and model card before use, redistribution, or any commercial deployment.
- **Qwen3-TTS 12 Hz family** — Apache-2.0. Upstream: `Qwen/Qwen3-TTS-12Hz-1.7B-Base`, `Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign`, `Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice`, `Qwen/Qwen3-TTS-12Hz-0.6B-Base`, `Qwen/Qwen3-TTS-12Hz-0.6B-CustomVoice`, and `Qwen/Qwen3-TTS-Tokenizer-12Hz`; published as standalone repositories `PassByYou888/tts-lf-qwen3-tts-12hz-*` and `PassByYou888/tts-lf-qwen3-tts-tokenizer-12hz`, listed as optional groups.

## Surveyed models not yet enabled in runtime

The ModelScope survey repositories (`tts-lf-cosyvoice3`, `tts-lf-openaudio-s1-mini`, `tts-lf-fish-speech-1.5`, `tts-lf-openvoice-v2`, `tts-lf-chattts`, `tts-lf-s2-pro`) are published for evaluation and future integration. All seven standalone extended repositories are listed as optional groups in `config/models.json` (`cosyvoice3`, `openaudio-s1-mini`, `fish-speech-1.5`, `f5-tts-base`, `f5-tts`, `openvoice-v2`, `chattts`, and `s2-pro`), and F5-TTS also appears under the standalone `tts-lf-f5-tts` repository. Their licenses remain those of their respective upstream projects, including non-commercial terms where applicable, and none has passed TTS-LF runtime engine acceptance.

## Python and system dependencies

Each engine environment is defined by a pinned `requirements/engine-*.txt` freeze. Third-party Python packages and system libraries installed from those files remain under their own licenses; review the license metadata of each package before redistribution.

## Upstream survey and selection rationale

The survey of open-source TTS projects, including popularity signals, licenses, activity, and selection rationale, is documented in [`docs/TTS_OPEN_SOURCE_SURVEY.md`](docs/TTS_OPEN_SOURCE_SURVEY.md). Model paths, upstream repository IDs, and manifest entries are documented in [`docs/MODEL_DEPLOYMENT.md`](docs/MODEL_DEPLOYMENT.md).

## Warranty and compliance

TTS-LF is provided on an "as is" basis, without warranties of any kind. License summaries in this file are provided for convenience and are not legal advice. Verify the current upstream license text and model card before any redistribution, hosted service, or commercial deployment.
