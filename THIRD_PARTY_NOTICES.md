# Third-Party Notices

TTS-LF 自有代码（`tts_lf_service.py`、`src/ttslf/`、`clients/pascal/` 中的 `TTS.*.pas`、脚本与文档）以 Apache-2.0 发布（见 `LICENSE`）。
以下第三方组件/模型仅通过接口或子进程被引用，**不随本仓库再分发**，其版权与许可归各自作者所有。
本仓库只把实际使用/已登记引擎的上游列出；每个引擎的精确版本以对应上游仓库当前默认分支为准。

## 1. 运行时与桥接

| 组件 | 来源 | 许可 | 说明 |
|---|---|---|---|
| LingoFuse（`LingoFuse64.dll`、`z_ipc_64.dll`、Python 包 `lingofuse`） | `X:\LingoFuse`（本地运行时，未入库） | MIT | 进程间 RPC；`vendored` 副本仅用于本地运行，随 LingoFuse 自身发布 |
| mimalloc（`mimalloc64.dll`、`mimalloc-redirect.dll`） | https://github.com/microsoft/mimalloc | MIT | LingoFuse 内存分配器依赖 |

## 2. 已接入引擎（`enabled=true`）

| 引擎 | 上游 | 代码许可 | 权重/数据 | 备注 |
|---|---|---|---|---|
| Kokoro-82M v1.1 多语言（sherpa-onnx ONNX 导出） | https://github.com/hexgrad/kokoro ；https://github.com/k2-fsa/sherpa-onnx ；ONNX 包 https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models | Apache-2.0（Kokoro）；Apache-2.0（sherpa-onnx） | `kokoro-multi-lang-v1_1`（sherpa-onnx 发布的 ONNX 模型） | 音素化使用 espeak-ng 数据（GPL-3.0 数据/程序，经 sherpa-onnx wheel 内置，仅进程内调用） |
| MeloTTS（中文） | https://github.com/myshell-ai/MeloTTS | MIT | MeloTTS 中文 checkpoint（ModelScope `myshell-ai/MeloTTS-Chinese`） | 依赖 PyTorch（BSD-3-Clause）、librosa、transformers 等，见上游 requirements |

## 3. 已登记、待启用引擎（`enabled=false`，权重已在本机 `D:\TTS_Lab\models`）

| 引擎 | 上游 | 代码许可 | 权重来源（拟用于 ModelScope `PassByYou888/*`） |
|---|---|---|---|
| CosyVoice2-0.5B | https://github.com/FunAudioLLM/CosyVoice | Apache-2.0 | ModelScope `iic/CosyVoice2-0.5B` |
| GPT-SoVITS v2 | https://github.com/bilibili/GPT-SoVITS | MIT | HuggingFace `lj1995/GPT-SoVITS`（`gsv-v2final-pretrained`） |
| IndexTTS-2 | https://github.com/index-tts/index-tts | Apache-2.0（README 声明；GitHub API 显示 NOASSERTION，待以原文复核） | HuggingFace `IndexTeam/IndexTTS-2` + `facebook/w2v-bert-2.0`（MIT） |
| Spark-TTS-0.5B | https://github.com/SparkAudio/Spark-TTS | Apache-2.0 | ModelScope/HuggingFace `SparkAudio/Spark-TTS-0.5B` |
| VoxCPM2 | https://github.com/OpenBMB/VoxCPM | Apache-2.0 | HuggingFace/ModelScope `openbmb/VoxCPM2` |
| Chatterbox Multilingual | https://github.com/resemble-ai/chatterbox | MIT | HuggingFace `ResembleAI/chatterbox` |

模型权重再分发前请逐一核对上游模型卡中的附加条款（尤其 GPT-SoVITS 训练数据声明、VoxCPM2 模型卡使用限制）。

## 4. 调研中出现但未纳入的候选（仅记录，不引入）

coqui-ai/TTS（MPL-2.0，已停更）、2noise/ChatTTS（AGPL-3.0）、suno-ai/bark（MIT，停更）、myshell-ai/OpenVoice（MIT，克隆转换）、
fishaudio/fish-speech（NOASSERTION）、nari-labs/dia（英文对话向）、PaddlePaddle/PaddleSpeech、kyutai-labs/moshi、
rhasspy/piper（MIT，已归档）、OHF-Voice/piper1-gpl（GPL-3.0）、eSpeak-NG（GPL-3.0，音素化非神经 TTS）、
boson-ai/higgs-audio、SWivid/F5-TTS、SesameAILabs/csm、open-mmlab/Amphion、canopyai/Orpheus-TTS、neuphonic/neutts、KittenML/KittenTTS、
PABannier/bark.cpp、mmwillet/TTS.cpp、mudler/magpie-tts.cpp、mudler/moss-tts.cpp。

完整 stars/许可证/取舍理由见 `docs/TTS开源项目调研与选型.md`。