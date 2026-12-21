# TTS-LF 平台、编译器与兼容性统一规范

> 适用项目：`TTS-LF`（多引擎文本转语音 × LingoFuse 服务，Pascal 接入）
> 规范版本：Z 系 Gitee 开源项目《平台与编译器兼容性统一规范》v1.0（2026-12-21）
> 整理基线：`main` 分支提交 `60f78d1`（整理前 HEAD）；证据来自仓库 README、`docs/`、`source-data/` 与本次实际编译/自检记录，整理日期 2026-12-21。

## 1. 规范摘要

- 项目定位：把 Kokoro（sherpa-onnx ONNX）、MeloTTS（PyTorch）等开源 TTS 引擎统一封装为 LingoFuse 服务节点（App `TTS`，默认端点 `ipc:tts`），向 Pascal 及其它 LingoFuse 语言绑定提供「文本 → WAV」接口；附带 Python 模型下载器与 Pascal 命令行自检 Demo。
- 实现语言：Python 3（服务本体 `tts_lf_service.py` 与 `src/ttslf/`，仅标准库 + 仓库内置的 MIT 许可 `vendor/lingofuse`，服务端实测 Python 3.14.7；两个引擎 worker 分别运行在 Python 3.11 虚拟环境）；Object Pascal（`clients/pascal/` 5 个客户端单元 + `lingofuse_import/helper` + FPC 3.2.2 命令行 Demo，Delphi 37.0 仅编译冒烟）；Python 3.8+（模型下载/校验脚本，仅标准库）；PowerShell（启动、自检、运行时复制脚本）。
- 已验证平台与编译器：见第 3 节（只列仓库有记录者）。
- 源码设计或可移植目标：3 条，见第 4 节。
- 明确不支持或未实测：5 条，见第 4 节。
- 统一结论：**Windows x64** 上服务端（Python 3.14.7）、Kokoro / MeloTTS 两个引擎 worker（Python 3.11.18）、Pascal 客户端与命令行 Demo（Lazarus 4.8 / FPC 3.2.2）为 L1 运行级验证；Delphi 37.0（Studio 37.0）Win32 / Win64 为 L2 编译级验证；Linux、macOS、其它 CPU 架构与其余 6 个引擎适配器为未验证。

## 2. 兼容性分级图例

- L1 运行级验证：已在目标 OS/CPU 上编译并实际运行测试、演示或自测通过。
- L2 编译级验证：已在目标 OS/CPU 上编译链接通过，但未运行或仅少量运行。
- L3 源码可用、未记录实测：源码或构建脚本面向该目标，但仓库内没有可核实的构建/运行记录；对外不宣称已支持。
- L4 明确不支持/不适用：编译期拒绝、文档明确不支持或不在项目职责范围。

## 3. 已验证环境

- **Windows x64 — 服务本体（L1）**：Python 3.14.7 直接运行 `tts_lf_service.py`，无第三方服务端依赖；`--info` / `--engines` / `--selftest --engine kokoro` / `--selftest --engine melotts` 均返回 `ok: true`（2026-12-21，AIBASE5：Windows 11 x64 + Tesla P40 24 GB，驱动 551.78）。Python 客户端冒烟 `tests/lf_client_smoke.py ipc:tts kokoro` exit 0。
- **Windows x64 — Kokoro 引擎 worker（L1）**：Python 3.11.18 虚拟环境 + `sherpa-onnx==2.0.4`（`sherpa-onnx-core==2.0.4`、numpy 2.4.6、soundfile 0.14.0）；模型 `kokoro-multi-lang-v1_1`（sherpa-onnx ONNX 发行包）；CPU 推理，24 kHz，103 个说话人（默认 3）；实测 32 字中文 → 4.81 s 音频、synth 1.43 s、RTF 0.30；配置可移植化后复测 12 字 → 2.505 s、synth 0.709 s、RTF 0.283。
- **Windows x64 — MeloTTS 引擎 worker（L1）**：Python 3.11.18 虚拟环境 + `torch 2.6.0+cu124`、`torchaudio 2.6.0+cu124`、`transformers 4.27.4`、`tokenizers 0.13.3`、`librosa 0.9.1`（完整 97 项见 `requirements/engine-melotts-py311.txt`）；MeloTTS 源码固定在提交 `209145371cff8fc3bd60d7be902ea69cbdb7965a` 并应用仓库补丁 `patches/melotts/0001-lazy-language-imports.patch`；BERT 名称→本地目录由 `workers/melotts.py` 的 `bert_map` 在运行时重映射。实测 32 字中文 → 5.63 s 音频 @44.1 kHz、synth 9.92 s、RTF 1.76（默认 CPU；Tesla P40 上 GPU 实测 RTF 3.12 更慢）；干净上游 + 通用补丁 + `bert_map` 改造后复测 19 字 → 3.804 s、synth 7.226 s、RTF 1.9，`ok: true`。
- **Windows x64 — Pascal 客户端与命令行 Demo（L1）**：Lazarus 4.8 / FPC 3.2.2（`x86_64-win64/fpc.exe`）编译 `clients/pascal/demo/tts_demo_cli.lpr`（仓库目录内实测编译 8.5 秒通过）；`_1500_TTS_CLI.exe --auto` 11/11 PASS、exit 0（22:53 复测，53.1 秒；Kokoro 4.81 s @24 kHz synth 1.33 s RTF 0.28，MeloTTS 5.69 s @44.1 kHz synth 10.35 s RTF 1.82），覆盖服务拉起/附着、客户端连接、`tts.info`、`tts.list_engines`、`tts.list_voices`、Kokoro 合成（校验 RIFF/WAVE）、MeloTTS 合成、未知引擎错误码、空文本错误码、两个 worker `ready`、停止服务。证据见 `source-data/demo/`。
- **Windows x64 — Delphi 编译兼容（L2，仅编译）**：RAD Studio 37.0（Delphi 13）`dcc32.exe` 与 `dcc64.exe` 编译 `clients/pascal/demo/TTSDelphiCompileTest.dpr`（`System.SysUtils` + 5 个 `TTS.*` 单元）均 exit 0，日志无 Error/Fatal，生成约 4.1 MB 可执行文件。证据见 `source-data/delphi_compile/dcc32.log`、`dcc64.log`。不提供 Delphi 运行 Demo，不宣称 Delphi 运行期验证。
- **Windows x64 — 模型下载/校验器（L1）**：`scripts/download_models.py`（及根入口 `download_models.py`）仅用 Python 3.14.7 标准库；`--check` 对本地 11/11 组模型通过（缺失 0、异常 0）；在临时目录实测 `melotts-zh` 从 ModelScope 与 hf-mirror.com 两条路径下载 + SHA256 校验 + 离线复核通过；`.part` Range 续传逻辑就绪（单文件实测下载直连完成）。

## 4. 源码设计目标、未验证平台与不支持项

源码设计或可移植目标：

- 服务本体与模型下载器只依赖 Python 标准库，设计上可在任何提供 Python 3.10+ 的桌面/服务器系统运行；当前只在 Windows x64 + Python 3.14.7 实测。
- Pascal 客户端只依赖 LingoFuse 运行库与 Object Pascal RTL，不链接任何 TTS 原生库；源码按 Delphi / FPC 双编译器模式书写，设计上可移植到其它带 LingoFuse 绑定的平台，当前只在 Windows x64 验证。
- 引擎 worker 采用「一引擎一进程 + 独立 venv」设计，统一适配器接口为 `init(spec, cfg)` / `synth(q)`；Kokoro / MeloTTS / Chatterbox / VoxCPM2 / Spark-TTS / GPT-SoVITS v2 / CosyVoice2 共 7 个引擎已建立独立环境并实测通过，`indextts2` 因缺辅助模型暂未启用。

未验证或明确不支持：

- **Linux、macOS、其它 CPU 架构（ARM/RISC-V 等）**：未编译、未运行、未验证；`vendor/lingofuse` 之外的 LingoFuse 原生库需按目标平台另行提供。
- **Delphi 运行期与 Delphi Demo**：未验证，只做 RAD Studio 37.0 Win32/Win64 单元编译兼容（L2）；Lazarus / FPC 为唯一运行验证编译器。
- **`indextts2`**：`config/service.json` 中 `enabled=false`，缺少 `semantic_codec_model.safetensors`、`campplus_cn_common.bin`、`bigvgan` 辅助模型，尚未做运行验收；其余 7 个引擎的 GPU 推理路径已在 Tesla P40 上实测。
- **长文本分句切分、Delphi VCL 图形 Demo**：未实现；LCL 图形 Demo 仅在 Windows x64 + FPC/Lazarus 验证并已附真实截图（`demos/screenshots/`）。
- **32 位 Windows、Windows on ARM、Python 3.10–3.13 服务端、除作者机器外的 GPU 型号**：未实测。

## 5. 编译器、语言模式与构建链

- 服务端：Python 3.10+ 解释器直接运行（无构建步骤；实测 3.14.7）；`scripts/*.ps1` 使用 PowerShell。
- 引擎 worker：Python 3.11（实测 3.11.18）虚拟环境；Kokoro 依赖 `requirements/engine-kokoro-py311.txt`（19 项固定版本）；MeloTTS 依赖 PyTorch 2.6.0（CUDA 12.4 或 CPU 轮子）+ `requirements/engine-melotts-py311.txt`（97 项固定版本）；MeloTTS 源码由 `scripts/setup_engines.py` 固定提交并打补丁。
- Pascal 客户端：FPC 3.2.2 Delphi 模式（实测 Lazarus 4.8 / FPC 3.2.2 Win64）；Delphi 37.0（Studio 37.0）`dcc32`/`dcc64` 只做编译兼容冒烟。
- 模型下载器：Python 3.8+ 标准库（实测 3.14.7）。

## 6. 运行时与外部依赖

- Windows x64；LingoFuse 原生运行时 DLL：`LingoFuse64.dll`、`z_ipc_64.dll`、`mimalloc64.dll`、`mimalloc-redirect.dll`（不入 Git，由 `scripts/fetch_runtime.ps1` 从 LingoFuse 发行包/本地构建复制到 `deploy/`；Pascal Demo 的 exe 同级目录也需要一份）。
- LingoFuse Python 绑定：仓库内置 `vendor/lingofuse/`（MIT，43 个文件，约 857 KB，纯 Python + 调用本机 DLL；上游 `Bridge_User_Guide.md` 因宽表格不符合 Gitee 排版规范未入库）。
- 模型权重：不入 Git；`config/models.json` 登记 11 组，`scripts/download_models.py` 默认从自有 ModelScope 每引擎独立仓库 `PassByYou888/tts-lf-*` 下载到 `<TTS_LAB_ROOT>/models`（可切换 `upstream`/`hf` 源；扩展模型另有 7 个独立仓，见 README §5.1）。
- Python 服务本体不依赖第三方包；两个 venv 与 `models/` 由 `TTS_LAB_ROOT`（或 `config/service.json` 的 `data_root`）定位，配置文件本身使用 `${TTS_LAB_ROOT}` 占位符，与具体盘符解耦。

## 7. 兼容性边界与已知限制

- 模型列表里 `spark-tts` 权重为 CC-BY-NC-SA-4.0（仅非商业），`indextts2` 权重适用《bilibili 模型使用许可协议》（高营收/高月活需商业许可）；`enabled=true` 的 Kokoro（Apache-2.0）与 MeloTTS（MIT）不存在同类限制，但 espeak-ng 数据为 GPL-3.0（经 sherpa-onnx wheel 内置，仅进程内调用）。
- MeloTTS 中文 BERT 实际加载的是 `chinese-roberta-wwm-ext-large`（位于 `gpt-sovits` 模型目录），不是 `bert-base-multilingual-uncased`；后者仍被 `chinese_mix.py` 引用，因此两者都列为运行必需。
- MeloTTS 上游未打补丁时会导入日语 G2P 依赖，在仅装中文/英文依赖的 Windows 环境直接失败；必须以 `scripts/setup_engines.py` 应用补丁后的工作区为准。
- `--source hf` 下个别小元数据文件（`tokenizer_config.json`）与 ModelScope 基准哈希不同（内容语义一致，下载器警告并保留）；大文件哈希不一致会报错。
- 图形 Demo 仅在 Windows x64 + FPC 3.2.2 / Lazarus 4.8 LCL 上运行验证，真实截图见 `demos/screenshots/`；作者机器上的 Delphi 编译兼容验证不代替 Delphi 运行验证。
- 合成耗时受 CPU 型号与线程数影响；MeloTTS 在作者 Tesla P40 上 GPU 反而比 CPU 慢，默认 `device=cpu` 是实测选择，不是限制。

## 8. 构建与验证入口

- 服务自检：`python tts_lf_service.py --info`、`--engines`、`--selftest --engine kokoro`、`--selftest --engine melotts`。
- 服务启动：`powershell -File scripts/start_service.ps1`；Python 客户端冒烟：`python tests/lf_client_smoke.py ipc:tts kokoro`。
- 模型校验/下载：`python download_models.py --check [--hash]`、`python download_models.py [--source hf]`。
- 引擎源码准备：`python scripts/setup_engines.py --check` / `python scripts/setup_engines.py`。
- LingoFuse 运行时：`powershell -File scripts/fetch_runtime.ps1 -Source <目录>`。
- Pascal Demo 编译：`fpc.exe -Mdelphi -Fu"<repo>\clients\pascal" -Fu"<LingoFuse>\pascal" -FU".\Temp\dcu" -o".\Binary\tts_demo_cli.exe" clients\pascal\demo\tts_demo_cli.lpr`；运行 `tts_demo_cli.exe --auto`。LCL 图形 Demo 用 `lazbuild demos\pascal\_1501_TTS_LF_Studio\_1501_TTS_LF_Studio.lpi` 与 `_1502_TTS_LF_Dubbing.lpi` 编译，支持 `--auto --endpoint=ipc:tts_lf --shot=<png>`。完整步骤与 Delphi 冒烟命令见 `docs/BUILD_AND_RUN.md` §7。

## 9. 复核记录与维护规则

- 本文件整理日期：2026-12-21；复核更新：2026-12-22（7 引擎 U 盘实测、`TTS.Facade`/若干 API、两个 LCL 图形 Demo 与截图、自有 ModelScope 模型仓）。
- 2026-12-22 复核：Pascal 客户端新增 `Health`/`Bye`/`ShutdownService` 与 `TTTSFacade`，`TTS_LF_ROOT` 提升为服务脚本定位最高优先级并在 U 盘服务上实测；两个 LCL 图形 Demo 在真实 U 盘服务上自动实跑 exit 0 并附 1280×840 截图；Delphi 37.0 只维持 L2 编译兼容结论。
- 若在目标平台完成真实运行验证，请补充：OS 与版本、CPU 架构、编译器与版本、构建命令、运行或自测结果、日期，再把相应目标从 L2/L3 上调。
- 新增目标平台、编译器版本、引擎适配器或模型时，须同步更新本文件、README、`config/service.json`、`config/models.json` 与 `THIRD_PARTY_NOTICES.md`。