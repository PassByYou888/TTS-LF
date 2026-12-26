# TTS-LF — 面向 LingoFuse 与 Pascal 的多引擎语音合成

> **Z 系开源项目导航**：本项目属于 Z 系开源生态。项目入口 [zpascal.net/capability/tts-studio.html](https://zpascal.net/capability/tts-studio.html) · 能力与下载总览 [zpascal.net](https://zpascal.net/) · 桌面工作台 [Z-Studio](https://zpascal.net/zstudio.html) · 开源主页 [GitHub @PassByYou888](https://github.com/PassByYou888) · 问题反馈 [Issues](https://github.com/PassByYou888/TTS-LF/issues)

> 中文版：[README.md](README.md) | English version: [README_en.md](README_en.md)

> **开发理念：以人为本，AI 只是放大器。** 老张的所有项目都遵循这一原则：没有 AI，人也能接手继续开发。例如，你可以用本仓库的源码、文档和常规工程流程，完全不用 AI 继续开发下去。AI 是加速器，不是接手项目的门槛。

[TTS-LF](https://gitee.com/passbyyou888/TTS-LF) 是面向 Windows x64 的本地、可离线多引擎语音合成服务。它通过 LingoFuse IPC 暴露 UTF-8 JSON 服务，并附带 Pascal 客户端单元与两个 LCL 图形演示。

本仓库文档与代码以中英双语提供（中文 `README.md`、英文 `README_en.md`）；演示界面、文件名与面向开发者的消息为英文。合成本身支持语言，覆盖中文、英文以及各引擎额外暴露的其他语言。

---

## 1. 现状与范围

**当前状态（2026-12-23）：** 已注册 8 个引擎，且**全部 8 个均已启用并通过 Python 服务与 LingoFuse 验证**；Kokoro 与 MeloTTS 还额外通过了 Pascal CLI 与两个 LCL 图形演示的验证：

- `kokoro` —— Kokoro-82M v1.1，经 sherpa-onnx ONNX（CPU）
- `melotts` —— MeloTTS 中/英，基于 PyTorch（CPU）
- `chatterbox` —— Chatterbox 多语言
- `voxcpm2` —— VoxCPM2 48 kHz 端到端 TTS
- `spark-tts` —— Spark-TTS-0.5B
- `gpt-sovits` —— GPT-SoVITS v2
- `cosyvoice2` —— CosyVoice2-0.5B 零样本克隆
- `indextts2` —— IndexTTS-2（Bilibili IndexTTS-2，零样本、可情感控制的克隆）

`indextts2` 已在本地 CUDA GPU 上启用并验证：上游源码随仓放在 `engines/index-tts/`，服务适配器为 `src/ttslf/workers/indextts.py`，Python 3.11 环境见 `requirements/engine-indextts2-py311.txt`。worker 启动时会自动把 `models/w2v-bert-2.0` 暂存到 `models/indextts2/hf_cache/w2v-bert-2.0`。全部 8 个引擎仓库、独立扩展仓库及其可选组都列在 `config/models.json` 中，由项目 ModelScope 主页提供。

**本仓库不存放的内容：**

- 模型权重（可用随附的 Python 下载器从项目 ModelScope 仓库下载；见 §3.3 与 [`docs/MODELSCOPE_DOWNLOAD_LINKS.md`](docs/MODELSCOPE_DOWNLOAD_LINKS.md)）。
- LingoFuse 原生运行时 DLL（`LingoFuse64.dll`、`z_ipc_64.dll`、`mimalloc64.dll`、`mimalloc-redirect.dll`）。Python 绑定随仓在 `vendor/lingofuse`；原生 DLL 须从 LingoFuse 发行包或本地构建复制到 `deploy/`。
- 引擎虚拟环境与生成的 WAV 文件。

---

## 2. 仓库结构

- `tts_lf_service.py` —— 服务入口（Python 标准库运行时；Python 3.10+）。
- `download_models.py` —— 清单驱动的模型下载/校验器，转调 `scripts/download_models.py`。
- `scripts/download_all_tts_models.py` —— 面向新手的一条命令下载器：下载并校验全部运行时模型。
- `config/service.json` —— 服务配置；路径使用 `${TTS_LAB_ROOT}` 占位符。
- `config/models.json` —— 模型清单（来源仓库、大小、SHA-256 哈希）。
- `src/ttslf/` —— 服务实现与各引擎 worker 适配器。
- `clients/pascal/` —— 8 个 Pascal 单元（TTS 客户端/服务门面 + LingoFuse 绑定）以及 Delphi 编译兼容性工程。
- `demos/pascal/` —— 两个 LCL 图形应用加共享的 `common/TTSDemo.Kit.pas` 界面工具包。
- `demos/screenshots/` —— 从运行中演示捕获的真实截图。
- `vendor/lingofuse/` —— 随仓的 LingoFuse Python 绑定（MIT）。
- `deploy/` —— 本地 LingoFuse 原生 DLL，被 Git 忽略。
- `patches/melotts/` —— 可复用的 MeloTTS 补丁。
- `requirements/` —— 各引擎环境锁定的 pip freeze 文件。
- `scripts/` —— 运行时复制、引擎源码准备、模型下载与服务辅助脚本。
- `source-data/` —— 验证证据（演示结果/日志、客户端冒烟日志、Delphi 编译日志、服务自检输出）。
- `docs/` —— `BUILD_AND_RUN.md`、`EXTRACT_SINGLE_ENGINE.md`、`MODEL_DEPLOYMENT.md`、`MODELSCOPE_DOWNLOAD_LINKS.md`、`API.md` 与 `TTS_OPEN_SOURCE_SURVEY.md`。

---

## 3. 快速开始

### 3.1 环境要求

- Windows x64（Windows x64 上的 `fpc`；LCL 图形演示为 Windows x64）。
- 服务与模型下载器需要 Python 3.10+（用 Python 3.14 测试）。各引擎虚拟环境使用 Python 3.11。
- LingoFuse 运行时 DLL 放在 `deploy/` 以及任何已编译演示可执行文件旁。
- LCL 演示需要 FPC 3.2.2 / Lazarus。
- 编译兼容性检查需要 RAD Studio 37.0（Delphi 13）的 `dcc32` / `dcc64`（不提供 Delphi 运行时演示）。
- 全部模型与引擎环境至少需要 70 GB 可用磁盘空间。

### 3.2 克隆并检查服务

```powershell
git clone https://gitee.com/passbyyou888/TTS-LF.git
cd TTS-LF
python -X utf8 tts_lf_service.py --info
python -X utf8 tts_lf_service.py --engines
```

### 3.3 准备模型与引擎环境

完整运行时模型集约 27.8 GiB（12 个模型组、475 个文件）。可选变体权重（43 组、588 个文件，约 167.1 GiB）列在 `config/models.json` 的 `optional_models` 下，只在按名选择或加 `--include-optional` 时才下载。模型存放在 Git 之外，默认从项目自己的 ModelScope 仓库下载。ModelScope 主页为 <https://www.modelscope.cn/models/PassByYou888>。

首次使用可用一条命令的 Python 下载器。它只需 Python 标准库，下载所有缺失的运行时模型、断点续传、校验 SHA-256 哈希并检查完整目录树：

```powershell
# 1. 选择存放模型与运行时文件的工作区
$env:TTS_LAB_ROOT = "<tts-workspace>"

# 2. 查看模型清单、仓库名与大小（不下载）
python -X utf8 scripts\download_all_tts_models.py --list

# 3. 下载全部缺失的运行时模型并校验
python -X utf8 scripts\download_all_tts_models.py

# 4. 稍后再校验（加 --hash 做完整 SHA-256）
python -X utf8 scripts\download_all_tts_models.py --check-only

# 5. 可选：下载变体权重（不属于默认运行时集合）
python -X utf8 scripts\download_all_tts_models.py --models melotts-korean
python -X utf8 scripts\download_all_tts_models.py --include-optional
```

每个仓库链接、各引擎模型清单、手动回退命令与故障排查说明都汇总在 [`docs/MODELSCOPE_DOWNLOAD_LINKS.md`](docs/MODELSCOPE_DOWNLOAD_LINKS.md)。

较低层的清单辅助脚本也可用：

```powershell
# 不下载，仅检查可用性
python -X utf8 download_models.py --check

# 下载全部缺失的模型文件
python -X utf8 download_models.py

# 只下载某一个引擎的模型
python -X utf8 download_models.py --model kokoro
```

设置 `TTS_LAB_ROOT` 可选择数据根目录，或编辑 `config/service.json` 中的 `data_root`。每个引擎都有独立的虚拟环境。完整依赖列表与环境创建步骤见 [`docs/BUILD_AND_RUN.md`](docs/BUILD_AND_RUN.md)；模型来源、许可与校验和见 [`docs/MODEL_DEPLOYMENT.md`](docs/MODEL_DEPLOYMENT.md)。

### 3.4 启动并测试

```powershell
# 进程内单次自检（启动所需 worker）
python -X utf8 tts_lf_service.py --selftest --engine kokoro --text "Hello from TTS-LF."

# 在端点 ipc:tts 上启动后台服务
powershell -ExecutionPolicy Bypass -File scripts\start_service.ps1

# Python LingoFuse 客户端冒烟测试
python -X utf8 tests\lf_client_smoke.py ipc:tts kokoro
```

Python 客户端冒烟测试会发送 `tts.info`、`tts.list_engines`、`tts.list_voices` 与 `tts.synthesize`，校验响应，然后发送 `tts.bye`。中文合成请传中文文本，或用任一 `languages` 列表含 `zh` 的引擎跑自检；协议全程为 UTF-8。

### 3.5 只用一个引擎（单引擎抽取）

如果你想只部署其中一个引擎而不是整套多引擎检出，用规范命令抽取。抽取器保留共享 Python 服务壳，只带所选引擎的适配器、源码、依赖冻结、引擎配置、过滤后的模型清单与许可文件。其他引擎被移除；模型与虚拟环境仍留在 `TTS_LAB_ROOT`。

```powershell
# 1. 列出可抽取的引擎 ID 及其源码要求
python -X utf8 scripts\extract_engine.py --list

# 2. 把一个引擎抽取到新的或空的文件夹
python -X utf8 scripts\extract_engine.py --engine melotts --out <new-empty-folder>

# 3. 可选：本地同时跑多个抽取服务时，给抽取结果独立的端点
python -X utf8 scripts\extract_engine.py --engine melotts --out <new-empty-folder> --endpoint ipc:tts_melotts
```

打开抽取文件夹中生成的 `README.md`，按其六步验收线执行。LingoFuse App、端点契约与 JSON API 保持不变，因此 Pascal 或其他 LingoFuse 客户端只需匹配的端点。完整规则、各引擎细节与维护指引见 [`docs/EXTRACT_SINGLE_ENGINE.md`](docs/EXTRACT_SINGLE_ENGINE.md)。

---

## 4. 服务 API 与 Pascal 客户端

服务通过 LingoFuse 暴露 UTF-8 JSON。主要 API 调用：

- `tts.info` —— 服务身份、引擎数量、输出目录、端点。
- `tts.health` —— `tts.info` 字段加引擎状态、调用方跟踪与存活信息。
- `tts.list_engines` —— 所有已注册引擎的完整状态行。
- `tts.list_voices` —— 某个引擎的音色列表。
- `tts.synthesize` —— 把文本合成为 16 位 PCM WAV 文件，返回路径、时长、采样率与 RTF 指标。
- `tts.ping`、`tts.bye`、`tts.shutdown` —— 存活探测、移除调用方与受控关闭。

请求信封示例：

```json
{"v":1,"seq":7,"data":{"text":"Hello, world.","engine":"kokoro","voice":"3","speed":1.0}}
```

Pascal 客户端使用 `clients/pascal/`：

- `TTS.Client.pas` —— `TTTSClient`：`Connect`、`Info`、`Health`、`ListEngines`、`ListVoices`、`Synthesize`、`Ping`、`Bye`、`ShutdownService`。
- `TTS.Service.Manager.pas` —— `TTTSServiceManager`：附着到已有服务，或自动启动 `tts_lf_service.py`。脚本发现顺序是 `TTS_LF_ROOT`，然后是可执行文件上四级目录，然后是开发仓库。
- `TTS.Facade.pas` —— 高层 `TTTSFacade` 包装，面向不需要了解 LingoFuse 细节的应用代码。
- Pascal Make：`pmmake clients\pascal\pmmake.pms --build --mode=Release` 会生成或校正 `clients/pascal/demo/tts_demo_cli.lpi` 与 `clients/pascal/demo/TTSDelphiCompileTest.dproj`，并构建 FPC/Lazarus 工程。FPC/Lazarus 路径已验证；Delphi 工程仍需外部 Z 核心单元路径。

最小用法：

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

完整请求/响应字段、错误码、worker 协议与配置键见 [`docs/API.md`](docs/API.md)。

---

## 5. 两个图形演示

两个演示都是 LCL 应用，界面文字大而清晰、通过 `TTTSClient` 做真实合成、真实播放 WAV、带实时结果面板。它们面向想立刻看到并听到结果的应用层用户。

### 5.1 `_1501_TTS_LF_Studio` —— TTS-LF 语音工作室

**用途：** 单块文本合成，一键在七张精选引擎卡片间切换，音色选择、语速控制、真实波形预览、时长/采样率/RTF 指标、播放以及打开输出文件夹。

**点击路径：** 打开程序 → 在脚本区输入文字 → 点击引擎卡片（如 **Kokoro**） → 点击 **Voice** 切换可用音色 → 拖动 **Speed** → 点击 **Synthesize** → 点击右侧 **Audition Voice** → 点击 **Open Folder**。

截图：`demos/screenshots/1501_tts_lf_studio.jpg`。

### 5.2 `_1502_TTS_LF_Dubbing` —— 配音工作室

**用途：** 多角色对白合成、逐行顺序生成、按比例的时长时间线、总时长/平均 RTF 指标、逐行试听以及无间隙整集播放。

**点击路径：** 打开程序 → 在三个角色卡片中编辑对白 → 点击 **Synthesize All** → 点击角色卡片的播放按钮或 **Rendered Lines** 中的一行试听单行 → 点击 **Play Episode** → 点击 **Open Folder**。

截图：`demos/screenshots/1502_tts_lf_dubbing.jpg`。

构建与运行命令见 [`docs/BUILD_AND_RUN.md`](docs/BUILD_AND_RUN.md) §7.3。

---

## 6. 验证摘要

- **Python 服务**：8 个已启用引擎均通过 `tts_lf_service.py --selftest --engine <id>`，结果 `ok: true`。
- **Python 客户端冒烟**：8/8 引擎通过 `tests/lf_client_smoke.py`；证据在 `source-data/lingofuse_smoke/`。
- **Kokoro**：典型短提示约产出 4.8 秒 24 kHz 音频；推理 RTF 约 0.30。
- **MeloTTS**：约 5.6 秒 44.1 kHz 音频；CPU RTF 约 1.8。
- **GPU 引擎**：Chatterbox、VoxCPM2、Spark-TTS、GPT-SoVITS、CosyVoice2 与 IndexTTS-2 在支持 CUDA 的 GPU 上通过自检与客户端冒烟；实测指标记录在 `docs/BUILD_AND_RUN.md` §10。
- **Pascal CLI**：`_1500_TTS_CLI.exe --auto` 通过 11/11 项检查，且在 `TTS_LF_ROOT` 指向服务根目录时自动启动服务。
- **Pascal 图形演示**：两个演示对真实本地服务均退出码 0。`_1501_TTS_LF_Studio` 合成 3.492 秒 24 kHz 音频（RTF 0.364，62 个波形峰值）。`_1502_TTS_LF_Dubbing` 完成 3/3 行（合计 10.057 秒，平均 RTF 1.428）。新截图 1280×840，捕获时无鼠标指针。
- **Delphi 兼容性**：`dcc32` 与 `dcc64` 编译 Pascal 客户端单元（含 `TTS.Facade`）退出码 0。这只是编译兼容性声明；运行时验证使用 FPC 3.2.2。

---

## 7. 限制与说明

- `indextts2` 已启用并在 CUDA GPU 上验证（Python 3.11，torch 2.6.0+cu124）；其主权重、4 个 `hf_cache/` 辅助文件与 w2v-BERT 2.0 已发布在 ModelScope 并纳入运行时清单。worker 启动时会把 `w2v-bert-2.0` 暂存到预期的 `hf_cache/` 路径。
- GPT-SoVITS 中文合成使用 `g2pw-model` 清单组（G2PWModel，607.8 MB），发布在 `PassByYou888/tts-lf-gpt-sovits`，由模型下载器自动下载。
- 可选变体权重列在 `config/models.json` 的 `optional_models` 下（43 组、588 个文件，约 167.1 GiB）：早期七组（MeloTTS 韩语、VoxCPM-0.5B、IndexTTS-1.5/2.5、GPT-SoVITS v2Pro/v3/v4/v5、Chatterbox 上游权重、CosyVoice2 ONNX 组件），2026-12-22 扩展组（MeloTTS 英文 base/v2、IndexTTS-1、CosyVoice-300M/SFT/Instruct、F5-TTS Base、五个 Chatterbox 多语言变体、Drama-3 以及 Qwen3-TTS 12 Hz 家族），以及 2026-12-23 补齐组（MeloTTS 英文/西班牙语/法语/日语、Kokoro v1.0/zh-pth/zh-v1.1、VoxCPM1.5、Chatterbox Turbo 与普通话，外加独立扩展模型 CosyVoice3、OpenAudio S1 Mini、Fish Speech 1.5、F5-TTS Emilia-ZH-EN、OpenVoiceV2、ChatTTS 与 Fish S2 Pro）。它们可在下载器中选择，默认跳过，且尚未集成进运行时 worker。
- ModelScope 仓库集成已完成：全部 43 个可选组与 12 个运行时组都列在 `config/models.json` 中，带自托管仓库与逐文件哈希；独立扩展模型下载到 `models/extended/<name>`，文档见 [`docs/MODELSCOPE_DOWNLOAD_LINKS.md`](docs/MODELSCOPE_DOWNLOAD_LINKS.md)。
- GPU 显存说明：所有引擎都惰性加载并由服务保留。在 24 GB CUDA GPU 上，7 个常驻 worker 占用约 20.6 GiB，同时加载全部 8 个会超出显存。要在常驻 8 个引擎请用 32 GB+ 的 GPU；显存有限时把吃显存的引擎放到单独的服务配置里运行。
- 8 个已启用引擎是在当前 Windows x64 环境中验证的；其他平台可能需要重新构建运行时 DLL 与引擎环境。
- `spark-tts` 权重以 **CC-BY-NC-SA-4.0（仅限非商业）** 发布；可选 `f5-tts-base` 组为 **CC-BY-NC-4.0（仅限非商业）**；`indextts2` / IndexTTS-2.5 权重遵循 Bilibili 单独的模型许可；IndexTTS-2 的 `hf_cache/semantic_codec_model.safetensors` 辅助文件为 **CC-BY-NC-4.0（仅限非商业）**；可选 `drama-3` 使用 Fish Audio Community License（任何使用前请读其上游 LICENSE）。商业使用前请查看 `THIRD_PARTY_NOTICES.md`。
- 演示截图取自真实运行的应用，不含鼠标指针或内部主机信息。

---

## 8. 许可

TTS-LF 原创代码与文档使用 Apache-2.0 许可。第三方引擎、绑定与模型权重保留各自的许可；见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。

---

## 9. 文档

- [`docs/BUILD_AND_RUN.md`](docs/BUILD_AND_RUN.md) —— 完整构建、环境、运行时、CLI、Delphi 与 GUI 演示说明。
- [`docs/EXTRACT_SINGLE_ENGINE.md`](docs/EXTRACT_SINGLE_ENGINE.md) —— 一条命令单引擎抽取规则、引擎列表、六步验收线与端点共享。
- [`docs/MODELSCOPE_DOWNLOAD_LINKS.md`](docs/MODELSCOPE_DOWNLOAD_LINKS.md) —— 每个 ModelScope 仓库链接、新手下载指引与故障排查。
- [`docs/MODEL_DEPLOYMENT.md`](docs/MODEL_DEPLOYMENT.md) —— 模型清单、ModelScope 仓库、许可与校验和流程。
- [`docs/API.md`](docs/API.md) —— 协议、错误码、Pascal/Python 客户端与配置参考。
- [`docs/TTS_OPEN_SOURCE_SURVEY.md`](docs/TTS_OPEN_SOURCE_SURVEY.md) —— 上游项目调研与选型理由。
- [`PLATFORM_COMPATIBILITY.md`](PLATFORM_COMPATIBILITY.md) —— 逐引擎验证矩阵与平台说明。

---

## 依赖

- 本仓库是独立项目，不声明对家族内其他仓库的强制依赖；工具链、第三方组件、模型与其他构建/运行要求见上文对应章节。

---

## 10. 技术体系

按项目源码文件归类：

- 音频编解码与语音体系（S16）
- 跨语言 RPC 与分布式体系（S07）
- AI 系统（S17）

---

## 11. 代码量统计

- 代码行（非空、非注释）：119,698
- 物理行：150,972
- 代码文件：625
- 语言分布：Python 112,212 行（93.7%）；Pascal 5,163 行（4.3%）；Shell/Bat/PS 2,323 行（1.9%）
- 统计口径：代码行为非空、非注释行；不含二进制、窗体与工程描述文件。

---

## 12. AI 重生成成本假设估算

> 说明：本仓库的代码不一定全部由 AI 生成，很多可能是人工编写的。以下只是“如果把整个项目交给 AI 从零重生成”的假设性估算，不代表实际支出。价格按 2026 年 12 月的 API 标价（1 美元 ≈ 7.1 元人民币）；假设白天工作（不用 DeepSeek 夜间空闲折扣），从统计上看平均每个项目会失败 3 次以上；这里保守按 3 次失败计算（1 次成功 + 3 次失败重试 = 4 次尝试），每次尝试按源 token 的 5 倍计输入、2 倍计输出，不含缓存与 Batch 折扣。
>
> 项目不是凭空造出来的，而是在一次次失败、挫折与重试中长出来的——这是 AI 智能体项目开发的常态。在智能体和 AI 普及之前，作者也常常推翻自己的设计与架构；每一次推翻都是进步，每一次都意味着重新开始。这一点从 ZServer4D 的演进、以及从 ZNet 到 ZNetV2 的变化中都能看到痕迹。

- 源码规模：约 1,721,159 tokens（按 3.34 字符/token 抽样换算）
- 假设 token 消耗：输入约 34,423,180 tokens，输出约 13,769,272 tokens
- DeepSeek（deepseek-v4-pro 白天价）：约 682 元人民币（96.00 美元）
- Claude（Claude Sonnet 5.5/5.6）：约 1,466 元人民币（207 美元）
- GPT（GPT-6.2 Sol）：约 1,466 元人民币（207 美元）

---

## 13. 截图

运行中的 LCL 演示的真实截图（1280×840，无鼠标指针）。

`_1501_TTS_LF_Studio` —— 语音工作室：

![TTS-LF 语音工作室](demos/screenshots/1501_tts_lf_studio.jpg)

`_1502_TTS_LF_Dubbing` —— 配音工作室：

![TTS-LF 配音工作室](demos/screenshots/1502_tts_lf_dubbing.jpg)

---

## 许可与法律风险自查清单

> 本清单是工程自查，不是法律意见，也不保证权属无瑕疵；使用或分发前请阅读根目录 `LICENSE`、`THIRD_PARTY_NOTICES.md` 与 `LICENSES/`。

- **根许可**：Apache-2.0（见根目录 `LICENSE`）；第三方组件保留各自许可。
- **源码再分发**：保留根 `LICENSE`、版权声明、源文件文件头与第三方许可声明；修改第三方文件时保留原始声明并说明改动。
- **二进制与模型分发**：随包附带本仓库许可与第三方声明；如果 Release 资产含第三方库或模型，按上游要求附上完整许可文本与署名。
- **商业 / 闭源分发**：核查根许可与每一个第三方许可的署名、源码可得性、专利与再分发义务。
- **专利与标准**：涉及编解码器、算法、模型或行业标准时，本仓库许可不授予专利许可；商业分发前请自行做 FTO / 专利评估。
- **不提供担保**：软件按“原样”提供，不担保适销性、特定用途适用性或非侵权；使用风险自负。
- **结论**：如果无法接受上述任何残余风险，请替换相关组件、取得许可，或停止使用或分发本项目。

## 关于作者

**老张（QQ：600585）** —— 独立开发者（PassByYou888），长期维护 Z 系开源项目。项目与反馈：<https://github.com/PassByYou888>。

<!-- ZMODELS:START -->
## 可用大模型（ModelScope PassByYou888）

本项目的本地大模型由 [PassByYou888](https://www.modelscope.cn/organization/PassByYou888) 托管在 ModelScope，共 4 个适用模型；每个模型在本项目中的作用、原始发源地（上游）、许可与下载命令见 [MODELS.md](MODELS.md)，网站存档见 [zpascal.net/models.html](https://zpascal.net/models.html)。

适用模型：`moss-tts-nano-100m`、`vibevoice-1.5b`、`moss-ttsd-v0.5`、`step-audio-tts-3b`
<!-- ZMODELS:END -->
