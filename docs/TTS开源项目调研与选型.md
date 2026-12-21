# TTS 开源项目调研与选型（2026-12-21）

> 数据口径：GitHub REST API `GET /repos/{owner}/{repo}` 实时快照（2026-12-21 22:00 CST 左右），
> stars / forks / language / license / pushed_at / archived 均为接口原值；星数随时间变化，本文只代表当日快照。
> 筛选目标：**人气高（stars 多、用的人多、实际案例多）、现代化（2024 年以后仍活跃、现代架构）、许可证清晰、
> 支持中文、可本地推理**；语言不限 Python / C / C++。
> 本地落盘：`D:\TTS_Lab\repos\`（源码）与 `D:\TTS_Lab\models\`（权重，ModelScope / HuggingFace 镜像）。

## 1. 候选总表（按 stars 降序）

| 项目 | Stars | Forks | 主语言 | 许可证 | 最近提交 | 状态 | 结论 |
|---|---:|---:|---|---|---|---|---|
| coqui-ai/TTS (XTTS v2) | 46,357 | 6,171 | Python | MPL-2.0 | 2024-08-16 | 停止维护 | 排除（"古代"：公司停摆、两年未更新） |
| **OpenBMB/VoxCPM (VoxCPM2)** | **44,381** | 5,069 | Python | Apache-2.0 | 2026-11-09 | 活跃 | **收录**（模型 4.96 GB 全量） |
| 2noise/ChatTTS | 40,076 | 4,244 | Python | AGPL-3.0 | 2026-04-10 | 活跃 | 排除（AGPL-3.0 传染性许可，不适合再分发集成） |
| suno-ai/bark | 39,419 | 4,655 | Jupyter/Python | MIT | 2024-08-19 | 停更 | 排除（2023 年一代模型，已过时） |
| myshell-ai/OpenVoice | 38,461 | 4,320 | Python | MIT | 2025-04-19 | 半停更 | 排除（音色克隆/转换而非通用 TTS） |
| fishaudio/fish-speech | 34,261 | 2,996 | Python | NOASSERTION | 2026-12-07 | 活跃 | 排除（许可证非标准且限制商用，风险高） |
| **resemble-ai/chatterbox** | **29,067** | 3,924 | Python | MIT | 2026-11-04 | 活跃 | **收录**（多语言 V3，模型 3.21 GB） |
| **index-tts/index-tts (IndexTTS-2)** | **25,624** | 2,978 | Python | Apache-2.0* | 2026-09-29 | 活跃 | **收录**（模型 5.90 GB + w2v-bert 2.32 GB） |
| **FunAudioLLM/CosyVoice (CosyVoice2-0.5B)** | **24,830** | 2,864 | Python | Apache-2.0 | 2026-12-11 | 活跃 | **收录**（模型 4.07 GB） |
| nari-labs/dia | 19,450 | 1,697 | Python | Apache-2.0 | 2025-11-19 | 较旧 | 排除（以英语对话为主，中文支持弱） |
| KittenML/KittenTTS | 17,315 | 1,098 | Python | Apache-2.0 | 2026-12-14 | 活跃 | 备选（超轻量 8B 级，中文能力有限，未下载） |
| **k2-fsa/sherpa-onnx** | **16,753** | 2,042 | **C++** | Apache-2.0 | 2026-12-20 | 活跃 | **收录（C++ 推理运行时）**：Kokoro/Piper/Matcha/VITS 等 ONNX 部署事实标准 |
| SWivid/F5-TTS | 15,790 | 2,322 | Python | MIT | 2026-12-18 | 活跃 | 备选（未下载；流匹配零样本克隆，与已收 8 个功能重叠） |
| PaddlePaddle/PaddleSpeech | 12,703 | 1,950 | Python | Apache-2.0 | 2026-08-12 | 维护中 | 排除（全家桶训练框架，体量大、依赖重） |
| kyutai-labs/moshi | 11,731 | 1,089 | Python | Apache-2.0 | 2026-09-09 | 活跃 | 排除（全双工语音对话，不是纯 TTS） |
| rhasspy/piper | 11,349 | 1,140 | **C++** | MIT | 2025-08-26 | **已归档** | 不选（上游已归档；继任 OHF-Voice/piper1-gpl ★6,701 GPL-3.0） |
| **SparkAudio/Spark-TTS** | **10,970** | 1,149 | Python | Apache-2.0 | 2025-04-09 | 稳定 | **收录**（Spark-TTS-0.5B，模型 3.95 GB） |
| **hexgrad/kokoro** | **10,947** | 1,265 | Python/JS | Apache-2.0 | 2025-08-06 | 稳定 | **收录**（Kokoro-82M v1.1，经 sherpa-onnx C++ 运行时，包 0.79 GB） |
| boson-ai/higgs-audio | 8,425 | 636 | Python | Apache-2.0 | 2026-12-11 | 活跃 | 备选（未下载） |
| myshell-ai/MeloTTS | 7,749 | 1,081 | Python | MIT | 2024-12-24 | 稳定 | **收录**（中文 checkpoint 208 MB，CPU 即可跑） |
| OHF-Voice/piper1-gpl | 6,701 | 711 | **C++** | GPL-3.0 | 2026-12-20 | 活跃 | 排除（GPL-3.0，不适合闭源/宽松分发） |
| canopyai/Orpheus-TTS | 6,438 | 540 | Python | Apache-2.0 | 2025-12-05 | 稳定 | 备选（英语为主，未下载） |
| neuphonic/neutts | 6,351 | 657 | Python | NOASSERTION | 2026-07-30 | 活跃 | 排除（许可非标准） |
| **bilibili/GPT-SoVITS (v2)** | **65,133** | 6,909 | Python | MIT | 2026-11-11 | 活跃 | **收录**（少样本克隆事实标准，模型 1.30 GB） |
| **SesameAILabs/csm** | 14,764 | 1,472 | Python | Apache-2.0 | 2025-05-27 | 稳定 | 备选（未下载） |
| open-mmlab/Amphion | 10,365 | 859 | Python | MIT | 2026-03-25 | 活跃 | 备选（套件型，未下载） |
| PABannier/bark.cpp | 871 | 78 | C++ | MIT | 2024-11-16 | 停更 | 排除（人气低、停更） |
| mmwillet/TTS.cpp | 253 | 34 | C++ | MIT | 2025-10-05 | 低人气 | 排除（仅作 ggml 路线参考） |
| mudler/magpie-tts.cpp | 18 | 5 | C++ | MIT | 2026-07-24 | 实验 | 排除（星星太少，无实际用户） |
| mudler/moss-tts.cpp | 18 | 9 | C++ | 未标注 | 2026-07-16 | 实验 | 排除（同上） |
| eSpeak-NG/espeak-ng | 7,126 | 1,384 | C | GPL-3.0 | 2026-12-20 | 活跃 | 非神经 TTS（音素化器），仅作 sherpa-onnx 内部 G2P 依赖出现 |

\* IndexTTS-2 的 GitHub 许可字段为 NOASSERTION，README 声明 Apache-2.0；引入前需以 README/LICENSE 原文复核。

**C/C++ 结论**：C/C++ 阵营中真正"人气高 + 活跃 + 宽松许可"的是 **sherpa-onnx**（★16.8k，C++ 运行时，提供
Kokoro/Piper/Matcha/VITS 等 ONNX 推理，Windows pip 包自带原生 C++ 核心），已作为 Kokoro 引擎的后端纳入；
Piper 原仓已归档、继任为 GPL-3.0；bark.cpp / TTS.cpp / moss-tts.cpp 等人气过低不纳入。

## 2. 最终收录的 8 个现代 TTS 引擎（本地已下载）

| # | 引擎（适配器名） | 上游 | Stars | 许可证 | 本地模型目录 | 体积 | 当前接入状态 |
|---|---|---|---:|---|---|---|---|---|
| 1 | **Kokoro-82M v1.1** (`kokoro`) | hexgrad/kokoro × k2-fsa/sherpa-onnx（C++ ONNX） | 10.9k / 16.8k | Apache-2.0 | `models\kokoro\kokoro-multi-lang-v1_1` | 0.79 GB | **已接入**：LingoFuse→Pascal 实测通过，CPU RTF 0.30，24 kHz，103 说话人 |
| 2 | **MeloTTS 中文** (`melotts`) | myshell-ai/MeloTTS | 7.7k | MIT | `models\melotts-zh` | 0.21 GB | **已接入**：实测通过，CPU RTF 1.76，44.1 kHz |
| 3 | **CosyVoice2-0.5B** (`cosyvoice2`) | FunAudioLLM/CosyVoice | 24.8k | Apache-2.0 | `models\cosyvoice2` | 4.07 GB | 模型齐全，Python 依赖环境待建 |
| 4 | **GPT-SoVITS v2** (`gpt-sovits`) | bilibili/GPT-SoVITS | 65.1k | MIT | `models\gpt-sovits` | 1.30 GB | 模型齐全，依赖环境待建 |
| 5 | **IndexTTS-2** (`indextts2`) | index-tts/index-tts | 25.6k | Apache-2.0* | `models\indextts2` + `w2v-bert-2.0` | 5.90 + 2.32 GB | 模型齐全，仓库重新克隆中，依赖环境待建 |
| 6 | **Spark-TTS-0.5B** (`spark-tts`) | SparkAudio/Spark-TTS | 11.0k | Apache-2.0 | `models\spark-tts` | 3.95 GB | 模型齐全（tokenizer_config 已补齐），依赖环境待建 |
| 7 | **VoxCPM2** (`voxcpm2`) | OpenBMB/VoxCPM | 44.4k | Apache-2.0 | `models\voxcpm2` | 4.96 GB | 模型断点续传完成，依赖环境待建 |
| 8 | **Chatterbox Multilingual** (`chatterbox`) | resemble-ai/chatterbox | 29.1k | MIT | `models\chatterbox` | 3.21 GB | 模型齐全，`pip install chatterbox-tts` 环境待建 |

附加公共文本编码器目录（不是 TTS 本体）：`bert-base-uncased`、`bert-base-multilingual-uncased`（MeloTTS 英文用）、
`kokoro-zh-pth`（Kokoro v1.1-zh PyTorch 版备选）、`w2v-bert-2.0`（IndexTTS-2 声纹/语义编码器）。

**下载完整性**：上表 8 套模型均已核对无 `*.incomplete` / `*.part` 残留（VoxCPM2 的 `model.safetensors`
4.37 GB 与 Spark-TTS 的 `LLM/tokenizer_config.json` 已在本轮续传补齐）。

## 3. 下载与核验方式（本轮实际执行）

- 源码：`git clone --depth 1` 到 `D:\TTS_Lab\repos\{CosyVoice,GPT-SoVITS,index-tts,MeloTTS,Spark-TTS,VoxCPM}`；
  CosyVoice 的 `third_party/Matcha-TTS` 子模块单独浅克隆补齐。
- 权重：ModelScope CLI（`modelscope download --model <上游> --local_dir D:\TTS_Lab\models\<name>`）优先（国内直连快），
  其中 Kokoro 多语言包取自 sherpa-onnx GitHub Release（`kokoro-multi-lang-v1_1.tar.bz2`，348 MB）。
- 断点续传：`modelscope download` 对已存在的 `*.incomplete` 自动续传；Spark-TTS 单文件用 `--include` 精确补齐。
- 运行环境：`envs\sherpa`（Python 3.11 + sherpa-onnx 2.0.4 + numpy）、`envs\torchbase`（Python 3.11 + torch 2.6.0+cu124
  + torchaudio + MeloTTS 依赖 + transformers 4.27）。GPU：Tesla P40 24 GB（CUDA 12.6 可用，但 MeloTTS 在 P40 上反而比 CPU 慢）。

## 4. 后续接入顺序建议

1. 已有环境直接接：`kokoro`、`melotts`（已完成，见 README 与 `docs\API.md`）。
2. 单环境可复用 torchbase 的：**Chatterbox**（pip 装 `chatterbox-tts`，transformers 会升级，建议独立 venv）。
3. 0.5B~2B 级别 GPU 引擎（各自独立 venv，适配器名已预留）：
   CosyVoice2（requirements.txt 较重，含 onnxruntime/pyworld/WeTextProcessing）→ Spark-TTS（transformers 4.46）→
   VoxCPM2（`pip install -e repos\VoxCPM`）→ GPT-SoVITS v2 → IndexTTS-2（需 w2v-bert-2.0 与 5.9 GB 权重）。
4. 每接一个引擎：在 `config\service.json` 中把该引擎 `enabled` 置 true 并补 `voices`，用 `--selftest --engine <id>`
   与 Pascal demo 复测即可进入 LingoFuse 统一 API。