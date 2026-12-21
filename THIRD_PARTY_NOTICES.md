# Third-Party Notices

TTS-LF 自有代码（`tts_lf_service.py`、`src/ttslf/`、`clients/pascal/` 中的 `TTS.*.pas` 与 demo、`scripts/`、`patches/`、文档）以 Apache-2.0 发布（见 `LICENSE`）。

## 1. 随仓库包含的第三方源码

- **LingoFuse Python 绑定 `lingofuse`（43 个文件，约 857 KB；上游 `Bridge_User_Guide.md` 因宽表格不符合 Gitee 排版规范未入库）** — 位置: `vendor/lingofuse/`；来源: `<lingofuse-root>\py\lingofuse`（LingoFuse 项目）；许可: MIT（Copyright (c) 2026 老张）；说明: 仅 Python 源码，供服务进程调用 LingoFuse 原生 DLL；与上游逐文件 SHA256 一致，未修改
- **上游 TTS 引擎源码副本（6 个引擎，868 个文件，约 76.27 MB）** — 位置: `engines/<引擎名>/`；来源: 本地构建工作区（`<tts-workspace>\repos`）中通过 Python 语法编译检查的 checkouts（去掉 `.git` 与缓存）：`chatterbox`（`ab55923`，MIT）、`CosyVoice`（`06becc8`，Apache-2.0）、`GPT-SoVITS`（`6d51ffc`，MIT）、`MeloTTS`（`2091453` + 本仓库补丁，MIT）、`Spark-TTS`（`2f1ea90`，代码 Apache-2.0）、`VoxCPM`（`300e426`，Apache-2.0）；许可证原文在 `LICENSES/`；说明: 仅作为源码副本与离线构建参考分发，版权归各上游作者，详见 `engines/README.md`
- **MeloTTS 兼容补丁** — 位置: `patches/melotts/0001-lazy-language-imports.patch`；来源: 本仓库编写（针对 `myshell-ai/MeloTTS` 提交 `2091453`）；许可: Apache-2.0（同本仓库）；说明: 只改导入逻辑，不包含本机绝对路径；`engines/MeloTTS/` 已应用该补丁


## 2. 不随仓库分发的二进制与模型

- LingoFuse 原生运行时：`LingoFuse64.dll`、`z_ipc_64.dll`、`mimalloc64.dll`、`mimalloc-redirect.dll`（`deploy/` 被 `.gitignore` 忽略，由 `scripts/fetch_runtime.ps1` 从 LingoFuse 发行包或本地构建复制）。LingoFuse 为 MIT；mimalloc 为 MIT（https://github.com/microsoft/mimalloc）。
- 模型权重与分词器：全部不入 Git 仓库；默认由 `scripts/download_models.py` 按 `config/models.json` 从自有 ModelScope「一引擎一仓」独立仓库（`PassByYou888/tts-lf-kokoro`、`tts-lf-melotts`、`tts-lf-cosyvoice2`、`tts-lf-gpt-sovits`、`tts-lf-indextts2`、`tts-lf-spark-tts`、`tts-lf-voxcpm2`、`tts-lf-chatterbox` 等）下载，可用 `--source upstream` 或 `--source hf` 切回上游；旧合集仓 `PassByYou888/tts-lf-models` 仅保留作备份。`config/models.json` 记录了每个文件的大小与 SHA256。自有仓库仅作收集与国内镜像，不主张对第三方模型权重的原创权利，再次分发须保留上游许可与归属。
- MeloTTS 源码：已随仓库提供 `engines/MeloTTS/`（MIT，已应用补丁）；`scripts/setup_engines.py` 仍可在线从 https://github.com/myshell-ai/MeloTTS 克隆到 `<TTS_LAB_ROOT>/repos/MeloTTS` 并应用补丁。

## 3. 已接入引擎（`enabled=true`）

- **Kokoro-82M v1.1 多语言（sherpa-onnx ONNX）** — 上游: https://github.com/hexgrad/kokoro ；https://github.com/k2-fsa/sherpa-onnx ；ONNX 发行包 https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models；代码许可: Apache-2.0（Kokoro）；Apache-2.0（sherpa-onnx）；权重/数据与来源: `kokoro-multi-lang-v1_1.tar.bz2`（sherpa-onnx 发行包，Apache-2.0）；备注: 音素化使用 espeak-ng 数据（GPL-3.0，经 sherpa-onnx wheel 内置，仅进程内调用，不随本仓库分发）
- **MeloTTS 中文** — 上游: https://github.com/myshell-ai/MeloTTS；代码许可: MIT；权重/数据与来源: ModelScope `myshell-ai/MeloTTS-Chinese`（MIT）；备注: 运行时 BERT 底座：`bert-base-multilingual-uncased`、`bert-base-uncased`（Apache-2.0）与 `gpt-sovits` 仓库中的 `chinese-roberta-wwm-ext-large`（MIT，随 GPT-SoVITS 仓库发布）；Python 依赖见 `requirements/engine-melotts-py311.txt`（PyTorch BSD-3-Clause、transformers Apache-2.0、librosa ISC 等）
- **CosyVoice2-0.5B** — 上游代码: https://github.com/FunAudioLLM/CosyVoice；代码许可: Apache-2.0；模型权重来源（`config/models.json`）: 自有仓库 `PassByYou888/tts-lf-cosyvoice2`（上游 `iic/CosyVoice2-0.5B`）；权重许可: Apache-2.0；状态: 已接入并 GPU 实测
- **GPT-SoVITS v2** — 上游代码: https://github.com/RVC-Boss/GPT-SoVITS；代码许可: MIT；模型权重来源（`config/models.json`）: 自有仓库 `PassByYou888/tts-lf-gpt-sovits`（上游 `AI-ModelScope/GPT-SoVITS`）；权重许可: MIT（以上游模型卡为准）；中文文本前端 G2PWModel（含 `g2pW.onnx`，约 608 MB）为独立辅助资源，不随 Git 分发，当前 本地目录运行副本由上游代码首次运行时从 ModelScope 第三方仓 `kamiorinn/g2pw` 自动拉取，尚未上传自有仓库；状态: 已接入并 GPU 实测
- **Spark-TTS-0.5B** — 上游代码: https://github.com/SparkAudio/Spark-TTS；代码许可: Apache-2.0；模型权重来源（`config/models.json`）: 自有仓库 `PassByYou888/tts-lf-spark-tts`（上游 `SparkAudio/Spark-TTS-0.5B`）；权重许可: **CC-BY-NC-SA-4.0（仅限非商业用途）**；上游 README 已声明由 Apache-2.0 变更而来；状态: 已接入并 GPU 实测
- **VoxCPM2** — 上游代码: https://github.com/OpenBMB/VoxCPM；代码许可: Apache-2.0；模型权重来源（`config/models.json`）: 自有仓库 `PassByYou888/tts-lf-voxcpm2`（上游 `OpenBMB/VoxCPM2`）；权重许可: Apache-2.0；状态: 已接入并 GPU 实测
- **Chatterbox Multilingual** — 上游代码: https://github.com/resemble-ai/chatterbox；代码许可: MIT；模型权重来源（`config/models.json`）: 自有仓库 `PassByYou888/tts-lf-chatterbox`（上游 `ResembleAI/chatterbox`）；权重许可: MIT；状态: 已接入并 GPU 实测


## 4. 已登记但暂未启用引擎（`enabled=false`，缺辅助模型）

- **IndexTTS-2** — 上游代码: https://github.com/index-tts/index-tts；代码许可: Apache-2.0；模型权重来源（`config/models.json`）: 自有仓库 `PassByYou888/tts-lf-indextts2`（上游 `IndexTeam/IndexTTS-2`）；声学编码器 `AI-ModelScope/w2v-bert-2.0`（HF：`facebook/w2v-bert-2.0`）；权重许可: **权重适用《bilibili 模型使用许可协议》**（见模型目录 `LICENSE_ZH.txt`：月活跃用户数超 1 亿或上一自然年收入超 1 亿人民币需申请商业许可；禁止高风险场景；限制用于改进其他 AI 模型）；w2v-BERT 2.0 为 MIT；未启用原因：本地与自有 ModelScope 仓库均缺 `semantic_codec_model.safetensors`、`campplus_cn_common.bin`、`bigvgan/{config.json,bigvgan_generator.pt}` 辅助模型


附加模型（MeloTTS 的 BERT 依赖，已列入 `config/models.json`）：

- `bert-base-multilingual-uncased`：ModelScope `AI-ModelScope/bert-base-multilingual-uncased` / HF `google-bert/bert-base-multilingual-uncased`，Apache-2.0。
- `bert-base-uncased`：ModelScope `AI-ModelScope/bert-base-uncased` / HF `google-bert/bert-base-uncased`，Apache-2.0。

模型权重再分发前请逐一核对上游模型卡中的附加条款（尤其 GPT-SoVITS 训练数据声明、VoxCPM2 模型卡使用限制与 bilibili 模型许可）。本仓库不随 Git 分发任何模型权重。

## 5. 调研中出现但未纳入的候选（仅记录，不引入）

coqui-ai/TTS（MPL-2.0，已停更）、2noise/ChatTTS（AGPL-3.0）、suno-ai/bark（MIT，停更）、myshell-ai/OpenVoice（MIT，克隆转换）、
fishaudio/fish-speech（NOASSERTION）、nari-labs/dia（英文对话向）、PaddlePaddle/PaddleSpeech、kyutai-labs/moshi、
rhasspy/piper（MIT，已归档）、OHF-Voice/piper1-gpl（GPL-3.0）、eSpeak-NG（GPL-3.0，音素化非神经 TTS）、
boson-ai/higgs-audio、SWivid/F5-TTS、SesameAILabs/csm、open-mmlab/Amphion、canopyai/Orpheus-TTS、neuphonic/neutts、KittenML/KittenTTS、
PABannier/bark.cpp、mmwillet/TTS.cpp、mudler/magpie-tts.cpp、mudler/moss-tts.cpp。

完整 stars/许可证/取舍理由见 `docs/TTS开源项目调研与选型.md`。