# TTS-LF 模型部署说明（MODEL_DEPLOYMENT）

TTS-LF 的模型权重**不入 Git 仓库**。仓库只保存 `config\models.json`（清单）、`docs\MODEL_DEPLOYMENT.md`（本文件）与 `scripts\download_models.py`（下载/校验脚本）。

## 1. 目录与配置约定

- 数据根目录 `<TTS_LAB_ROOT>` 默认取 `config\service.json` 的 `data_root`（作者机器为 `D:/TTS_Lab`），可用环境变量 `TTS_LAB_ROOT` 覆盖。
- 每个模型放到 `<TTS_LAB_ROOT>/models/<name>`，与 `config\service.json` 中 `${TTS_LAB_ROOT}/models/...` 对应。
- `config\models.json` 中每个文件记录 `path`、`size`、`sha256`（以作者机器从 ModelScope 上游下载并实测的副本为基准）；`kokoro` 是 sherpa-onnx GitHub Release 的 `tar.bz2` 发行包，记录整包 SHA256 与解压后关键文件/目录。

## 2. 模型清单（11 组，约 26.6 GiB）

- **`kokoro`（`models\kokoro`）** — 说明: Kokoro-82M v1.1 多语言 ONNX 包（发行包 `kokoro-multi-lang-v1_1.tar.bz2`，解压得 `kokoro-multi-lang-v1_1\`）；上游（ModelScope / HF 镜像）: GitHub `k2-fsa/sherpa-onnx` Release `tts-models`；清单内文件: 1 个 tar.bz2（364,855,331 B）+ 解压目录；许可: Apache-2.0；使用引擎: `kokoro`（enabled）；状态: 已实测
- **`melotts-zh`（`models\melotts-zh`）** — 说明: MeloTTS 中文 checkpoint 与配置；上游（ModelScope / HF 镜像）: `myshell-ai/MeloTTS-Chinese` / `myshell-ai/MeloTTS-Chinese`；清单内文件: 2 个 / 198.1 MB；许可: MIT；使用引擎: `melotts`（enabled）；状态: 已实测
- **`bert-base-multilingual-uncased`（`models\bert-base-multilingual-uncased`）** — 说明: BERT 多语言底座（MeloTTS 的 ZH_MIX_EN 与英文 BERT 特征）；上游（ModelScope / HF 镜像）: `AI-ModelScope/bert-base-multilingual-uncased` / `google-bert/bert-base-multilingual-uncased`；清单内文件: 6 个 / 1284 MB；许可: Apache-2.0；使用引擎: `melotts` 运行时依赖；状态: 已实测
- **`bert-base-uncased`（`models\bert-base-uncased`）** — 说明: BERT 英文底座（MeloTTS 英文 BERT 特征）；上游（ModelScope / HF 镜像）: `AI-ModelScope/bert-base-uncased` / `google-bert/bert-base-uncased`；清单内文件: 6 个 / 840 MB；许可: Apache-2.0；使用引擎: `melotts` 运行时依赖；状态: 已实测
- **`gpt-sovits`（`models\gpt-sovits`）** — 说明: GPT-SoVITS v2 预训练权重（含 `chinese-roberta-wwm-ext-large`，MeloTTS 中文 BERT 也从这里加载）；上游（ModelScope / HF 镜像）: `AI-ModelScope/GPT-SoVITS` / `lj1995/GPT-SoVITS`；清单内文件: 10 个 / 1242 MB；许可: MIT（权重与仓库标注，详见上游卡片）；使用引擎: `melotts` 运行时依赖；`gpt-sovits`（disabled）；状态: 模型已就绪；引擎未接入
- **`cosyvoice2`（`models\cosyvoice2`）** — 说明: CosyVoice2-0.5B（零样本克隆）；上游（ModelScope / HF 镜像）: `iic/CosyVoice2-0.5B` / `FunAudioLLM/CosyVoice2-0.5B`；清单内文件: 12 个 / 3885 MB；许可: Apache-2.0；使用引擎: `cosyvoice2`（disabled）；状态: 模型已就绪；引擎未接入
- **`indextts2`（`models\indextts2`）** — 说明: IndexTTS-2（情感/时长可控零样本克隆）；上游（ModelScope / HF 镜像）: `IndexTeam/IndexTTS-2` / `IndexTeam/IndexTTS-2`；清单内文件: 18 个 / 5622 MB；许可: 代码 Apache-2.0；权重适用《bilibili 模型使用许可协议》；使用引擎: `indextts2`（disabled）；状态: 模型已就绪；引擎未接入
- **`spark-tts`（`models\spark-tts`）** — 说明: Spark-TTS-0.5B（Qwen2.5 骨干）；上游（ModelScope / HF 镜像）: `SparkAudio/Spark-TTS-0.5B` / `SparkAudio/Spark-TTS-0.5B`；清单内文件: 15 个 / 3760 MB；许可: **CC-BY-NC-SA-4.0（仅非商业）**；使用引擎: `spark-tts`（disabled）；状态: 模型已就绪；引擎未接入
- **`voxcpm2`（`models\voxcpm2`）** — 说明: VoxCPM2（OpenBMB）；上游（ModelScope / HF 镜像）: `OpenBMB/VoxCPM2` / `OpenBMB/VoxCPM2`；清单内文件: 7 个 / 4730 MB；许可: Apache-2.0；使用引擎: `voxcpm2`（disabled）；状态: 模型已就绪；引擎未接入
- **`chatterbox`（`models\chatterbox`）** — 说明: Chatterbox Multilingual（Resemble AI）；上游（ModelScope / HF 镜像）: `ResembleAI/chatterbox` / `ResembleAI/chatterbox`；清单内文件: 8 个 / 3059 MB；许可: MIT；使用引擎: `chatterbox`（disabled）；状态: 模型已就绪；引擎未接入
- **`w2v-bert-2.0`（`models\w2v-bert-2.0`）** — 说明: w2v-BERT 2.0 声学编码器（IndexTTS-2 依赖）；上游（ModelScope / HF 镜像）: `AI-ModelScope/w2v-bert-2.0` / `facebook/w2v-bert-2.0`；清单内文件: 3 个 / 2214 MB；许可: MIT；使用引擎: `indextts2` 依赖；状态: 模型已就绪；引擎未接入


说明：

- “清单内文件”不含 `configuration.json`（ModelScope 平台元数据）、`.gitattributes`、`README.md`、`LICENSE*` 与训练框架冗余权重（TF/Flax/ONNX/CoreML 等），只保留运行需要的权重、配置、分词器与少量辅助文件。
- 作者本机 `D:\TTS_Lab\models\kokoro-zh-pth`（376 MB，HF `hexgrad/Kokoro-82M-v1.1-zh` 的 PyTorch 参考权重）是调研阶段的参考副本，当前任何引擎适配器都不加载它，因此**不在** `config\models.json` 与下载脚本范围内。
- 作者机器 `D:\TTS_Lab\models` 的剩余文件（README、LICENSE、`configuration.json`、TF/Flax 权重等）不在清单中，但保留在本地。
- **重要许可提示**：`spark-tts` 上游 README 已声明许可证由 Apache-2.0 变更为 **CC-BY-NC-SA-4.0，仅限非商业用途**；`indextts2` 权重适用 bilibili 的单独模型使用许可（月活或年收入超 1 亿需申请商业许可，并限制高风险场景与用于改进其他 AI 模型）。`config\service.json` 与 `THIRD_PARTY_NOTICES.md` 已按此更正。

## 3. 下载与校验

```powershell
# 离线检查（只比对文件存在性与字节数）
python scripts\download_models.py --check

# 离线检查 + SHA256
python scripts\download_models.py --check --hash

# 下载全部缺失/损坏文件（默认 ModelScope 上游，.part 断点续传，逐文件 SHA256）
python scripts\download_models.py

# 只处理指定模型
python scripts\download_models.py --model melotts-zh
python scripts\download_models.py --model kokoro,chatterbox --source hf

# 数据根目录不在默认位置时
set TTS_LAB_ROOT=E:\TTS_Lab
python scripts\download_models.py --check
```

- 根目录包装脚本 `download_models.py` 与 `scripts\download_models.py` 等价。
- 下载器仅依赖 Python 标准库（实测 Python 3.14.7），支持 HTTP Range 续传 `.part` 文件、失败重试、下载后 SHA256 校验。
- `--source hf` 走 `hf-mirror.com`。个别小元数据文件（如 `tokenizer_config.json`）在 HF 与 ModelScope 的排版不同（内容语义一致），下载器对其哈希不一致只警告并保留；权重等大文件哈希不一致会删除并报错。
- 首次下载后建议执行一次 `--check --hash` 并保存结果作为本机校验基线。

作者机器实测记录（2026-12-21）：

- 本地全量 `--check`：11/11 组模型完整，缺失 0，异常 0；清单内每个文件的 SHA256 均已由构建脚本计算并写入 `config\models.json`。
- 临时目录实测 `melotts-zh`：ModelScope 下载 198.1 MB（约 24 MB/s）+ SHA256 通过；hf-mirror 下载路径同样通过；随后 `--check --hash` 通过。

## 4. 与运行时配置的对应关系

`config\service.json` 中两个已启用引擎的路径（节选）：

- **`data_root`**：`D:/TTS_Lab`（可用环境变量 `TTS_LAB_ROOT` 覆盖）
- **`engines.kokoro.python`**：`${TTS_LAB_ROOT}/envs/sherpa/Scripts/python.exe`
- **`engines.kokoro.model_dir`**：`${TTS_LAB_ROOT}/models/kokoro/kokoro-multi-lang-v1_1`
- **`engines.melotts.python`**：`${TTS_LAB_ROOT}/envs/torchbase/Scripts/python.exe`
- **`engines.melotts.repo_dir`**：`${TTS_LAB_ROOT}/repos/MeloTTS`
- **`engines.melotts.model_dir`**：`${TTS_LAB_ROOT}/models/melotts-zh`


MeloTTS worker 的 BERT 重映射规则（`src\ttslf\workers\melotts.py` 的 `_install_offline_bert`，`models_root` 取自 `model_dir` 的父目录，也可在引擎配置里用 `models_root` / `bert_zh_dir` / `bert_en_dir` / `bert_multilingual_dir` 显式指定）：

- **`bert-base-multilingual-uncased`**：`<models_root>\bert-base-multilingual-uncased`
- **`bert-base-uncased`**：`<models_root>\bert-base-uncased`
- **`hfl/chinese-roberta-wwm-ext-large`**：`<models_root>\gpt-sovits\chinese-roberta-wwm-ext-large`


其余 6 个引擎在 `service.json` 中 `enabled=false`，其 `python` 指向尚未创建的虚拟环境（`envs\cosyvoice`、`envs\gptsovits`、`envs\indextts`、`envs\sparktts`、`envs\voxcpm`、`envs\chatterbox`），适配器也尚未实现；`tts.list_engines` 会如实报告 `disabled`。

## 5. 关于 ModelScope 自建镜像（后续）

截至本文件整理时，模型仅保存在作者机器 `D:\TTS_Lab\models`，**尚未上传**到 ModelScope `PassByYou888/*`。当前下载脚本直接从各上游仓库拉取（已验证可用）。如果后续要在 ModelScope 建立自有镜像仓库，只需在 `config\models.json` 中为相应模型补充 `sources.own`（或调整 `sources.modelscope.repo` 指向自有仓库）并更新文件哈希；下载脚本与配置结构无需改动。