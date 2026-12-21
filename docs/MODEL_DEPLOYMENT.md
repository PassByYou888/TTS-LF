# TTS-LF 模型部署说明（MODEL_DEPLOYMENT）

TTS-LF 的模型权重**不入 Git 仓库**。仓库只保存 `config\models.json`（清单）、`docs\MODEL_DEPLOYMENT.md`（本文件）与 `scripts\download_models.py`（下载/校验脚本）。

## 1. 目录与配置约定

- 数据根目录 `<TTS_LAB_ROOT>` 默认取 `config\service.json` 的 `data_root`（作者机器为 `<tts-workspace>`），可用环境变量 `TTS_LAB_ROOT` 覆盖。
- 每个模型放到 `<TTS_LAB_ROOT>/models/<name>`，与 `config\service.json` 中 `${TTS_LAB_ROOT}/models/...` 对应。
- `config\models.json` 中每个文件记录 `path`、`size`、`sha256`（以作者机器从 ModelScope 上游下载并实测的副本为基准）；`kokoro` 记录解压后全部 377 个文件的路径/大小/SHA256（自有 ModelScope 仓库直接提供解压目录），上游来源仍可用 sherpa-onnx GitHub Release 的 `tar.bz2` 发行包。
- 来源：默认 `modelscope` = 自有 ModelScope 每引擎独立仓库（revision `master`，公开；仓库 ID 见各模型 `sources.modelscope.repo`）；`upstream` = 各模型原始 ModelScope 上游仓库；`hf` = hf-mirror.com 镜像。`config\models.json` 的 `sources.modelscope.prefix` 记录每个模型在对应仓库中的子目录（根目录为空字符串）。旧合集仓 `PassByYou888/tts-lf-models` 保留作备份。

## 2. 模型清单（11 组，约 26.6 GiB）

- **`kokoro`（`models\kokoro`）** — 说明: Kokoro-82M v1.1 多语言 ONNX 包（发行包 `kokoro-multi-lang-v1_1.tar.bz2`，解压得 `kokoro-multi-lang-v1_1\`）；上游（ModelScope / HF 镜像）: GitHub `k2-fsa/sherpa-onnx` Release `tts-models`；清单内文件: 1 个 tar.bz2（364,855,331 B）+ 解压目录；许可: Apache-2.0；使用引擎: `kokoro`（enabled）；状态: 已实测
- **`melotts-zh`（`models\melotts-zh`）** — 说明: MeloTTS 中文 checkpoint 与配置；上游（ModelScope / HF 镜像）: `myshell-ai/MeloTTS-Chinese` / `myshell-ai/MeloTTS-Chinese`；清单内文件: 2 个 / 198.1 MB；许可: MIT；使用引擎: `melotts`（enabled）；状态: 已实测
- **`bert-base-multilingual-uncased`（`models\bert-base-multilingual-uncased`）** — 说明: BERT 多语言底座（MeloTTS 的 ZH_MIX_EN 与英文 BERT 特征）；上游（ModelScope / HF 镜像）: `AI-ModelScope/bert-base-multilingual-uncased` / `google-bert/bert-base-multilingual-uncased`；清单内文件: 6 个 / 1284 MB；许可: Apache-2.0；使用引擎: `melotts` 运行时依赖；状态: 已实测
- **`bert-base-uncased`（`models\bert-base-uncased`）** — 说明: BERT 英文底座（MeloTTS 英文 BERT 特征）；上游（ModelScope / HF 镜像）: `AI-ModelScope/bert-base-uncased` / `google-bert/bert-base-uncased`；清单内文件: 6 个 / 840 MB；许可: Apache-2.0；使用引擎: `melotts` 运行时依赖；状态: 已实测
- **`gpt-sovits`（`models\gpt-sovits`）** — 说明: GPT-SoVITS v2 预训练权重（含 `chinese-roberta-wwm-ext-large`，MeloTTS 中文 BERT 也从这里加载）；上游（ModelScope / HF 镜像）: `AI-ModelScope/GPT-SoVITS` / `lj1995/GPT-SoVITS`；清单内文件: 10 个 / 1242 MB；许可: MIT（权重与仓库标注，详见上游卡片）；使用引擎: `melotts` 运行时依赖；`gpt-sovits`（enabled）；状态: 已接入并 GPU 实测
- **`cosyvoice2`（`models\cosyvoice2`）** — 说明: CosyVoice2-0.5B（零样本克隆）；上游（ModelScope / HF 镜像）: `iic/CosyVoice2-0.5B` / `FunAudioLLM/CosyVoice2-0.5B`；清单内文件: 12 个 / 3885 MB；许可: Apache-2.0；使用引擎: `cosyvoice2`（enabled）；状态: 已接入并 GPU 实测
- **`indextts2`（`models\indextts2`）** — 说明: IndexTTS-2（情感/时长可控零样本克隆）；上游（ModelScope / HF 镜像）: `IndexTeam/IndexTTS-2` / `IndexTeam/IndexTTS-2`；清单内文件: 18 个 / 5622 MB；许可: 代码 Apache-2.0；权重适用《bilibili 模型使用许可协议》；使用引擎: `indextts2`（disabled）；状态: 缺辅助模型，未启用
- **`spark-tts`（`models\spark-tts`）** — 说明: Spark-TTS-0.5B（Qwen2.5 骨干）；上游（ModelScope / HF 镜像）: `SparkAudio/Spark-TTS-0.5B` / `SparkAudio/Spark-TTS-0.5B`；清单内文件: 15 个 / 3760 MB；许可: **CC-BY-NC-SA-4.0（仅非商业）**；使用引擎: `spark-tts`（enabled）；状态: 已接入并 GPU 实测
- **`voxcpm2`（`models\voxcpm2`）** — 说明: VoxCPM2（OpenBMB）；上游（ModelScope / HF 镜像）: `OpenBMB/VoxCPM2` / `OpenBMB/VoxCPM2`；清单内文件: 7 个 / 4730 MB；许可: Apache-2.0；使用引擎: `voxcpm2`（enabled）；状态: 已接入并 GPU 实测
- **`chatterbox`（`models\chatterbox`）** — 说明: Chatterbox Multilingual（Resemble AI）；上游（ModelScope / HF 镜像）: `ResembleAI/chatterbox` / `ResembleAI/chatterbox`；清单内文件: 8 个 / 3059 MB；许可: MIT；使用引擎: `chatterbox`（enabled）；状态: 已接入并 GPU 实测
- **`w2v-bert-2.0`（`models\w2v-bert-2.0`）** — 说明: w2v-BERT 2.0 声学编码器（IndexTTS-2 依赖）；上游（ModelScope / HF 镜像）: `AI-ModelScope/w2v-bert-2.0` / `facebook/w2v-bert-2.0`；清单内文件: 3 个 / 2214 MB；许可: MIT；使用引擎: `indextts2` 依赖；状态: 模型已就绪；引擎未接入


说明：

- “清单内文件”不含 `configuration.json`（ModelScope 平台元数据）、`.gitattributes`、`README.md`、`LICENSE*` 与训练框架冗余权重（TF/Flax/ONNX/CoreML 等），只保留运行需要的权重、配置、分词器与少量辅助文件。
- 作者本机 `<tts-workspace>\models\kokoro-zh-pth`（376 MB，HF `hexgrad/Kokoro-82M-v1.1-zh` 的 PyTorch 参考权重）是调研阶段的参考副本，当前任何引擎适配器都不加载它，因此**不在** `config\models.json` 与下载脚本范围内。
- 作者机器 `<tts-workspace>\models` 的剩余文件（README、LICENSE、`configuration.json`、TF/Flax 权重等）不在清单中，但保留在本地。
- **重要许可提示**：`spark-tts` 上游 README 已声明许可证由 Apache-2.0 变更为 **CC-BY-NC-SA-4.0，仅限非商业用途**；`indextts2` 权重适用 bilibili 的单独模型使用许可（月活或年收入超 1 亿需申请商业许可，并限制高风险场景与用于改进其他 AI 模型）。`config\service.json` 与 `THIRD_PARTY_NOTICES.md` 已按此更正。

## 3. 下载与校验

```powershell
# 离线检查（只比对文件存在性与字节数）
python scripts\download_models.py --check

# 离线检查 + SHA256
python scripts\download_models.py --check --hash

# 下载全部缺失/损坏文件（默认自有 ModelScope 每引擎独立仓库，见 config/models.json；.part 断点续传，逐文件 SHA256）
python scripts\download_models.py

# 只处理指定模型
python scripts\download_models.py --model melotts-zh
python scripts\download_models.py --model kokoro,chatterbox --source upstream
python scripts\download_models.py --model kokoro --source hf

# 数据根目录不在默认位置时
set TTS_LAB_ROOT=<tts-workspace>
python scripts\download_models.py --check
```

- 根目录包装脚本 `download_models.py` 与 `scripts\download_models.py` 等价。
- 下载器仅依赖 Python 标准库（实测 Python 3.14.7），支持 HTTP Range 续传 `.part` 文件、失败重试、下载后 SHA256 校验。
- `--source` 默认 `modelscope`（各模型对应的自有独立仓库，如 `tts-lf-kokoro`、`tts-lf-melotts`）；`--source upstream` 走各模型原始 ModelScope 上游仓库；`--source hf` 走 `hf-mirror.com`（也可用环境变量 `TTS_MODEL_SOURCE` 设置）。个别小元数据文件（如 `tokenizer_config.json`）在 HF 与 ModelScope 的排版不同（内容语义一致），下载器对其哈希不一致只警告并保留；权重等大文件哈希不一致会删除并报错。
- 首次下载后建议执行一次 `--check --hash` 并保存结果作为本机校验基线。

作者机器实测记录（2026-12-21）：

- 本地全量 `--check`：11/11 组模型完整，缺失 0，异常 0；清单内每个文件的 SHA256 均已由构建脚本计算并写入 `config\models.json`。
- 临时目录实测：早先合集仓 `PassByYou888/tts-lf-models` 下载 `melotts-zh`（198.1 MB，约 23 MB/s）+ SHA256 通过；拆分后已用 ModelScope 公开 API 逐文件核对 `config/models.json` 全部 11 组模型在 8 个独立仓中的路径与大小（11/11 通过），`--check` 本地 11/11 通过；`kokoro`（377 个文件，406.8 MB，214.3 s）+ `--check` 通过；上游 ModelScope 与 hf-mirror 路径同样通过；本地全量 `--check` 11/11 通过。
- ModelScope 仓库核验（API）：远端 514 个文件（510 个模型文件 + `README.md`、`SHA256SUMS.txt`、`manifest.json`、`.gitattributes`），共 32,814,147,198 B；与本地清单比对缺失 0、多余 0、大小异常 0，510 个文件 SHA256 全部一致。

## 4. 与运行时配置的对应关系

`config\service.json` 中已启用引擎的路径（节选，以 kokoro / melotts 为例）：

- **`data_root`**：`<tts-workspace>`（可用环境变量 `TTS_LAB_ROOT` 覆盖）
- **`engines.kokoro.python`**：`${TTS_LAB_ROOT}/envs/sherpa/Scripts/python.exe`
- **`engines.kokoro.model_dir`**：`${TTS_LAB_ROOT}/models/kokoro/kokoro-multi-lang-v1_1`
- **`engines.melotts.python`**：`${TTS_LAB_ROOT}/envs/torchbase/Scripts/python.exe`
- **`engines.melotts.repo_dir`**：`${TTS_LAB_ROOT}/repos/MeloTTS`
- **`engines.melotts.model_dir`**：`${TTS_LAB_ROOT}/models/melotts-zh`


MeloTTS worker 的 BERT 重映射规则（`src\ttslf\workers\melotts.py` 的 `_install_offline_bert`，`models_root` 取自 `model_dir` 的父目录，也可在引擎配置里用 `models_root` / `bert_zh_dir` / `bert_en_dir` / `bert_multilingual_dir` 显式指定）：

- **`bert-base-multilingual-uncased`**：`<models_root>\bert-base-multilingual-uncased`
- **`bert-base-uncased`**：`<models_root>\bert-base-uncased`
- **`hfl/chinese-roberta-wwm-ext-large`**：`<models_root>\gpt-sovits\chinese-roberta-wwm-ext-large`


当前 `config\service.json` 已启用 7 个引擎：`kokoro`、`melotts`、`chatterbox`、`voxcpm2`、`spark-tts`、`gpt-sovits`、`cosyvoice2`；仅 `indextts2` 为 `enabled=false`（缺辅助模型，见 §5.4）。各引擎的 `python` 指向独立虚拟环境：`envs\sherpa`、`envs\torchbase`、`envs\chatterbox`、`envs\voxcpm`、`envs\sparktts`、`envs\gptsovits`、`envs\cosyvoice`；`tts.list_engines` 会如实报告启用与就绪状态。

## 5. 自有 ModelScope 模型仓库（一引擎/一模型一卡）

自 2026-12-22 起，TTS-LF 在 ModelScope 上按「每个 TTS 引擎/模型一个独立公开仓库 + 独立 README 模型卡」组织，默认分支均为 `master`。`config\models.json` 中每个模型的 `sources.modelscope` 指向对应独立仓库；旧合集仓 `PassByYou888/tts-lf-models` 保留作单仓备份与 SHA256 对照。

### 5.1 引擎独立仓（`config\models.json` 默认来源）

- <https://www.modelscope.cn/models/PassByYou888/tts-lf-kokoro> — 下载 prefix / 包含内容：根目录 Kokoro-82M v1.1 sherpa-onnx 主包（含 `sherpa-onnx-model-readme.md` 保留的发行包原 README）；子目录 `kokoro-zh-pth/`、`kokoro-v1.0/`、`kokoro-zh-v1.1/`；对应模型条目：`kokoro`
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-melotts> — 下载 prefix / 包含内容：根目录 MeloTTS 中文主模型；子目录 `bert-base-multilingual-uncased/`、`bert-base-uncased/`、`melotts-en/`、`melotts-ja/`、`melotts-es/`、`melotts-fr/`；对应模型条目：`melotts-zh`、`bert-base-multilingual-uncased`、`bert-base-uncased`
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-cosyvoice2> — 下载 prefix / 包含内容：根目录 CosyVoice2-0.5B；对应模型条目：`cosyvoice2`
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-gpt-sovits> — 下载 prefix / 包含内容：根目录 GPT-SoVITS v2 预训练权重；对应模型条目：`gpt-sovits`
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-indextts2> — 下载 prefix / 包含内容：根目录 IndexTTS-2；子目录 `w2v-bert-2.0/`；对应模型条目：`indextts2`、`w2v-bert-2.0`
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-spark-tts> — 下载 prefix / 包含内容：根目录 Spark-TTS-0.5B；对应模型条目：`spark-tts`
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-voxcpm2> — 下载 prefix / 包含内容：根目录 VoxCPM2；子目录 `voxcpm1.5/`；对应模型条目：`voxcpm2`
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-chatterbox> — 下载 prefix / 包含内容：根目录 Chatterbox Multilingual；子目录 `chatterbox-turbo/`、`chatterbox-zh-cmn/`；对应模型条目：`chatterbox`

- 逐文件核对：用公开 API `https://www.modelscope.cn/api/v1/models/PassByYou888/<repo>/repo/files?Revision=master&Recursive=true` 对 `config\models.json` 中 11 组模型的全部文件检查远端路径与字节数 → 缺失 0、大小异常 0（11/11 通过）。
- 下载：`download_models.py` 默认 `--source modelscope` 按 `config\models.json` 从上述独立仓拉取并逐文件校验 SHA256；也可对单仓直接 `modelscope download --model PassByYou888/tts-lf-kokoro --local_dir ./kokoro`。
- 元数据说明：`tts-lf-indextts2` 与 `tts-lf-spark-tts` 的 ModelScope 仓库 license 字段因 CLI 对 `license=other` 缺少 `license_name` 参数未能写入；`tts-lf-s2-pro` 同为 `other` 类许可，仓库已上传但 license 元数据待网页端设置，实际许可以模型卡与上游 LICENSE 为准。

### 5.2 扩展热门 TTS 模型独立仓（2026-12-22 新增，尚未接入运行时清单）

以下模型先从 ModelScope 上游下载到本地 `<models>\extra\<name>`，再原样上传到各自独立的 `PassByYou888` 仓库并配独立模型卡；尚未写入 `config/models.json` 默认清单，也尚未做 TTS-LF 适配器与 GPU 实测：

- <https://www.modelscope.cn/models/PassByYou888/tts-lf-cosyvoice3> — 上游模型：`FunAudioLLM/Fun-CosyVoice3-0.5B-2512`；内容/语言：Fun-CosyVoice3-0.5B：llm/flow/hift/campplus/onnx 等；中英粤日韩多语言克隆，约 9.1 GiB；许可：上游 FunAudioLLM 仓库 Apache-2.0（本仓库 README 按上游口径标注）
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-openaudio-s1-mini> — 上游模型：`fishaudio/openaudio-s1-mini`；内容/语言：OpenAudio S1 Mini：model.pth + codec.pth 等；13 语言，约 3.4 GiB；许可：CC-BY-NC-SA-4.0（非商业）
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-fish-speech-1.5> — 上游模型：`fishaudio/fish-speech-1.5`；内容/语言：Fish Speech 1.5：model.pth + Firefly GAN codec；多语言，约 1.4 GiB；许可：CC-BY-NC-SA-4.0（非商业）
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-f5-tts> — 上游模型：`SWivid/F5-TTS_Emilia-ZH-EN`；内容/语言：F5-TTS：model_1250000.safetensors + vocab；中英文零样本克隆，约 1.3 GiB；许可：CC-BY-NC-4.0（非商业）
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-openvoice-v2> — 上游模型：`myshell-ai/OpenVoiceV2`；内容/语言：base_speakers/ + converter/；多语言音色转换，约 125 MB；许可：MIT
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-chattts> — 上游模型：`AI-ModelScope/ChatTTS`；内容/语言：ChatTTS：asset/ + config/；中英文对话式 TTS，约 2.2 GiB；许可：CC-BY-NC-4.0（模型卡标注；上游代码 AGPL-3.0）
- <https://www.modelscope.cn/models/PassByYou888/tts-lf-s2-pro> — 上游模型：`fishaudio/s2-pro`；内容/语言：Fish S2 Pro：model 双分片 + 1.87 GB codec + tokenizer；高表现力多语言，约 10.3 GiB；许可：Fish Audio Research License（研究/非商业免费，商用需授权）

### 5.3 旧合集仓

- `PassByYou888/tts-lf-models`（公开）：11 组模型的单仓备份（514 个文件、32,814,147,198 B），含根 README 模型卡、`SHA256SUMS.txt`、`manifest.json`；保留但不再是默认下载源。
- 模型上传与核验记录见知识库 `<docs-kb>\WorkLog\20261221_TTS-LF_Pipeline.md` 与 2026-12-22 的分引擎 ModelScope 模型仓 WorkLog。

### 5.4 运行时启用状态（2026-12-22，本地目录 `<tts-workspace>` 实测）

- 已实测启用 7 个引擎：`kokoro`、`melotts`、`chatterbox`、`voxcpm2`、`spark-tts`、`gpt-sovits`、`cosyvoice2`。本地模型全部来自 `<tts-workspace>\models`（由 `config\models.json` 对应自有 ModelScope 仓库落盘副本），7 个引擎均通过 `tts_lf_service.py --selftest --engine <id>` 与 Python LingoFuse 客户端接入测试。
- `indextts2` 仍为 `enabled=false`：除主模型与 `w2v-bert-2.0` 外，其 `ensure_models_available()` 还需要 `hf_cache/semantic_codec_model.safetensors`、`hf_cache/campplus_cn_common.bin`、`hf_cache/bigvgan/config.json`、`hf_cache/bigvgan/bigvgan_generator.pt`；这些文件不在本地，也不在 `PassByYou888/tts-lf-indextts2` 或旧合集仓 `PassByYou888/tts-lf-models` 的文件清单中，因此按「缺失模型只从自有仓库下载」的红线暂不启用、不外源补下载。
- `gpt-sovits` 的中文 G2PW 拼音资源位于上游源码副本 `engines\GPT-SoVITS\GPT_SoVITS\text\G2PWModel` 对应运行目录 `<tts-workspace>\repos\GPT-SoVITS\GPT_SoVITS\text\G2PWModel`（8 个文件、约 608 MB，含 `g2pW.onnx`），属于文本前端辅助资源而非主 TTS 权重，未入 Git、也尚未纳入 `config\models.json`；当前 本地目录运行副本是上游代码首次运行时从 ModelScope 第三方仓 `kamiorinn/g2pw` 自动拉取的 `G2PWModel_1.1.zip` 解压产物，后续可补传自有 `PassByYou888/tts-lf-gpt-sovits` 仓库并从自有源准备。
- Python LingoFuse 客户端逐引擎冒烟的实测日志已归档在 `source-data\lingofuse_smoke\`（7/7 PASS，`SMOKE_SUMMARY.txt` 汇总）。
