# TTS-LF — 多引擎文本转语音 × LingoFuse 服务（接入 Pascal）

> **开发理念：以人类为中心，借助 AI 的力量。** 老张的所有项目都坚持这一原则：离开 AI 之后，人类仍然可以胜任并接手现有的开发。例如，你现在使用一个仓库的代码继续开发，可以完全脱离 AI，依靠源码、文档和常规工程流程独立完成；AI 只是加速开发的力量，不是接手项目的门槛。

> **状态（2026-12-22，v0.1.0，已开源并推送到 GitHub：<https://github.com/PassByYou888/TTS-LF>）**：
> 服务骨架 + 8 个现代高人气 TTS 引擎注册表已落地；
> **Kokoro-82M v1.1（sherpa-onnx，C++ ONNX 运行时）与 MeloTTS 中文 两个引擎已实测跑通**
> （Python LingoFuse 客户端 + Pascal 客户端 + 图形 Demo 目录命令行自检 Demo 11/11 PASS，2026-12-22 00:03 推送前复测）。
> 其余 6 个引擎（CosyVoice2 / GPT-SoVITS v2 / IndexTTS-2 / Spark-TTS / VoxCPM2 / Chatterbox）
> 模型权重已下载在校验清单中，适配器与环境待补齐（`enabled=false`）。
> Python 服务源码、`vendor/lingofuse` 绑定、模型清单/下载脚本、依赖清单、构建运行指南、平台兼容性规范均已入库；模型权重与 LingoFuse 原生 DLL 不入库。

TTS-LF 把多个开源 TTS 引擎统一成一个 **LingoFuse 服务节点**（App `TTS`，默认端点 `ipc:tts`）：
调用方只发「文本 + 引擎 + 音色 + 速度」，拿到「WAV 路径 + 采样率 + 时长 + 耗时」。任意语言的 LingoFuse 绑定
（Pascal / Python / C# / ... / HTTP Bridge）都可直接调用，不必关心各引擎的 Python 依赖、模型路径与加载细节。

---

## 1. 架构

```mermaid
flowchart TD
  P["Pascal 客户端：TTS.Client.pas"] -->|ipc:tts · LingoFuse v5.05| SVC
  O["Python / 其它语言 LingoFuse 客户端"] -->|ipc:tts| SVC
  SVC["tts_lf_service.py：App TTS，仅标准库 + vendor/lingofuse"]
  SVC --> API["tts.info / tts.health / tts.list_engines / tts.list_voices / tts.synthesize / tts.ping / tts.bye / tts.shutdown"]
  SVC --> REG["EngineRegistry：每个引擎一个常驻子进程，独立 Python 环境，JSON 行协议"]
  REG --> K["worker kokoro · envs/sherpa → sherpa-onnx OfflineTts（C++ ONNX，CPU）"]
  REG --> M["worker melotts · envs/torchbase → melo.api.TTS（PyTorch，CPU）"]
  REG --> W["worker … 其余引擎：8 个引擎注册在同一份 config/service.json"]
```
```

设计要点：

- **一引擎一进程**：不同引擎的 torch / transformers / onnxruntime 版本互相冲突，worker 子进程各自使用独立 venv，互不影响；worker 崩溃或显存溢出只杀掉自己。
- **服务本体零第三方依赖**：`tts_lf_service.py` 只依赖 Python 标准库 + `vendor\lingofuse`（已入库，MIT），任何 Python 3.10+ 都能启动。
- **配置可移植**：`config\service.json` 用 `${TTS_LAB_ROOT}/...` 占位符，数据根目录由环境变量 `TTS_LAB_ROOT` 或 `data_root` 字段决定，不绑定盘符。
- **统一 JSON 信封**：`{"ok":true,"v":1,"api":"tts.synthesize","data":{…},"meta":{…}}` / `{"ok":false,"error":{"code":"…","message":"…"}}`，与 CTranslate2-LF / Laya 桥同一约定（UTF-8 JSON，NUL 结尾字符串，Pascal 侧 `WriteStringBytes` / `ReadStringBytes`）。
- **输出文件而非大对象**：合成结果写 WAV 到 `out_dir`（默认 `<TTS_LAB_ROOT>/out`，可由请求 `out` 覆盖），响应只回路径与元数据，LingoFuse 载荷保持很小。

## 2. 目录结构

- `tts_lf_service.py` — 服务入口（--info / --engines / --selftest / 常驻服务）
- `download_models.py` — 模型下载/校验根入口（转发 `scripts/download_models.py`）
- `config/service.json` — 服务配置：端点、data_root、8 引擎注册表（`${TTS_LAB_ROOT}` 占位路径）
- `config/models.json` — 模型清单：11 组模型的上游仓库、每个文件字节数与 SHA256
- `src/ttslf/` — 服务核心：`config.py` / `proto.py` / `engine.py` / `lfbridge.py`
- `src/ttslf/workers/` — `worker_main.py` + `kokoro_sherpa.py` + `melotts.py`（含离线 BERT 重映射）
- `engines/` — 6 个上游 TTS 引擎源码副本（chatterbox / CosyVoice / GPT-SoVITS / MeloTTS / Spark-TTS / VoxCPM；固定提交，来自构建验证副本）
- `vendor/lingofuse/` — LingoFuse Python 绑定（已入库，MIT；原生 DLL 不入库）
- `deploy/` — LingoFuse64.dll / z_ipc_64.dll / mimalloc*.dll（不入库，用脚本复制）
- `patches/melotts/0001-lazy-language-imports.patch` — MeloTTS 懒加载补丁（无本机路径）
- `requirements/` — engine-kokoro-py311.txt / engine-melotts-py311.txt（pip freeze 固定版本）
- `clients/pascal/` — Pascal 接口 5 单元 + lingofuse_import/helper + demo
- `clients/pascal/TTS.*.pas` — TTS.Types.pas、TTS.Json.pas、TTS.Protocol.pas、TTS.Client.pas、TTS.Service.Manager.pas
- `clients/pascal/demo/` — tts_demo_cli.lpr + TTSDelphiCompileTest.dpr
- `scripts/` — start_service.ps1 / run_selftest.ps1 / download_models.py / setup_engines.py / fetch_runtime.ps1
- `tests/lf_client_smoke.py` — 纯 Python LingoFuse 客户端冒烟脚本
- `docs/` — BUILD_AND_RUN.md / MODEL_DEPLOYMENT.md / API.md / TTS开源项目调研与选型.md
- `source-data/` — 实测证据：demo 结果与日志、Delphi 编译日志
- `LICENSES/` — 第三方源码许可证原文（引擎各自 LICENSE）
- `PLATFORM_COMPATIBILITY.md` — 平台、编译器与兼容性统一规范（L1–L4）
- `THIRD_PARTY_NOTICES.md` — 第三方许可与归属
- `LICENSE` — Apache-2.0
```

---

## 3. 快速开始

完整步骤（环境、依赖库版本、引擎源码准备、模型下载、FPC / Delphi 编译、运行指南、常见问题）见 [`docs/BUILD_AND_RUN.md`](docs/BUILD_AND_RUN.md)。

```powershell
# 1) 取 LingoFuse 运行时 DLL（或从 LingoFuse 发行包/本地构建复制到 deploy\）
powershell -ExecutionPolicy Bypass -File scripts\fetch_runtime.ps1 -Source <含 4 个 DLL 的目录>

# 2) 准备模型（先校验，再补缺；默认走自有 ModelScope 每引擎独立仓库，仓库 ID 见 config/models.json，支持 .part 断点续传与 SHA256）
python download_models.py --check
python download_models.py

# 3) 准备 MeloTTS 源码（固定提交 2091453 + 仓库补丁）并安装 requirements\ 下两个引擎依赖
python scripts\setup_engines.py --check

# 4) 查看服务与引擎注册表（不需要启动常驻服务）
python tts_lf_service.py --info
python tts_lf_service.py --engines

# 5) 进程内自检合成（会拉起对应 worker 子进程）
python tts_lf_service.py --selftest --engine kokoro --text "你好，世界"
python tts_lf_service.py --selftest --engine melotts --text "你好，世界"

# 6) 启动常驻服务（App TTS，ipc:tts）并做 Python 客户端冒烟
powershell -File scripts\start_service.ps1
python tests\lf_client_smoke.py ipc:tts kokoro
```

Pascal 自检 Demo（`clients\pascal\demo\tts_demo_cli.lpr`，作者机器工程在 `<demos>\TTSPascal_Demo`）共 11 项检查：
服务拉起/附着 → 客户端连接 → `tts.info` → `tts.list_engines` → `tts.list_voices` → Kokoro 合成（校验 RIFF/WAVE 头与大小）→
MeloTTS 合成 → 未知引擎错误码 → 空文本错误码 → 两个 worker 状态 `ready` → 停止服务。
最新结果：2026-12-21 23:47（提交后复测），`_1500_TTS_CLI.exe --auto` → **11/11 PASS**，exit 0；
证据见 `source-data\demo\_1500_TTS_CLI_result.json` 与 `_1500_TTS_CLI_run.log`。
当前 Demo 是命令行程序，**尚无图形自检台与截图**（见 §8）。

---

## 4. LingoFuse API（App `TTS`，默认端点 `ipc:tts`）

- **`tts.info`** — 请求 data（JSON）: `{}`；返回 data（JSON）: `service, version, protocol, app, default_engine, engines_total, engines_ready[], uptime_s, synth_count, fail_count, out_dir, clients, endpoint`
- **`tts.health`** — 请求 data（JSON）: `{}`；返回 data（JSON）: `tts.info` 字段 + `engines{id:引擎状态}` + `callers[]`
- **`tts.list_engines`** — 请求 data（JSON）: `{}`；返回 data（JSON）: `default` + `engines[{id,title,upstream,license,languages,device,enabled,python_ok,model_ok,running,status,default_voice,voice_count,notes}]`
- **`tts.list_voices`** — 请求 data（JSON）: `{"engine":"kokoro"}`；返回 data（JSON）: `engine, default, count, voices[{id,name}]`
- **`tts.synthesize`** — 请求 data（JSON）: `{"text":"...","engine":"kokoro","voice":"3","speed":1.0,"out":"可选绝对路径或 out_dir 下相对名"}`；返回 data（JSON）: `audio_path, engine, voice, sample_rate, duration_s, channels, synth_s, rtf, speaker_id, text_chars, file_bytes, wall_ms, speed`
- **`tts.ping`** — 请求 data（JSON）: `{"note":"..."}`；返回 data（JSON）: `pong, uptime_s`
- **`tts.bye`** — 请求 data（JSON）: `{"reason":"..."}`；返回 data（JSON）: `bye, removed, callers_left`（只从调用方列表移除，不退出服务）
- **`tts.shutdown`** — 请求 data（JSON）: `{"reason":"..."}`；返回 data（JSON）: `accepted:true`，约 0.3 s 后服务与全部 worker 退出


错误码：`BAD_REQUEST`、`UNKNOWN_ENGINE`、`ENGINE_DISABLED`、`ENGINE_NOT_READY`、`MODEL_MISSING`、`MODEL_LOAD_FAILED`、
`TEXT_EMPTY`、`TEXT_TOO_LONG`（默认上限 2000 字）、`INFERENCE_FAILED`、`INTERNAL`。完整报文示例见 [`docs/API.md`](docs/API.md)。

引擎别名/默认值：`engine` 可省略或 `auto` → `default_engine`（`kokoro`）；`voice` 省略 → 该引擎 `default_voice`；
`speed` 钳制在 0.5–2.0；`tts.synthesize` 首次调用某个引擎时会冷启动其 worker（加载模型，需等待，Pascal 客户端默认超时 300 s）。

---

## 5. 引擎注册表（`config\service.json`）

- **`kokoro`** — 上游: hexgrad/kokoro × k2-fsa/sherpa-onnx；许可证: Apache-2.0；stars: 10.9k / 16.8k；模型目录（`<TTS_LAB_ROOT>/models`）: `kokoro\kokoro-multi-lang-v1_1`（发行包 0.36 GB，解压约 0.75 GB）；状态: **已接入**，CPU RTF≈0.28–0.30，24 kHz，103 说话人（id 0..102，默认 3）
- **`melotts`** — 上游: myshell-ai/MeloTTS；许可证: MIT；stars: 7.7k；模型目录（`<TTS_LAB_ROOT>/models`）: `melotts-zh`（0.20 GB）+ BERT 底座 `bert-base-multilingual-uncased`（1.25 GB）、`bert-base-uncased`（0.82 GB）、`gpt-sovits\chinese-roberta-wwm-ext-large`；状态: **已接入**，CPU RTF≈1.8，44.1 kHz，中文女声 ZH
- **`cosyvoice2`** — 上游: FunAudioLLM/CosyVoice；许可证: Apache-2.0；stars: 24.8k；模型目录（`<TTS_LAB_ROOT>/models`）: `cosyvoice2`（3.8 GB）；状态: 模型齐全，适配器/环境待建
- **`gpt-sovits`** — 上游: bilibili/GPT-SoVITS；许可证: MIT；stars: 65.1k；模型目录（`<TTS_LAB_ROOT>/models`）: `gpt-sovits`（1.2 GB）；状态: 模型齐全，适配器/环境待建
- **`indextts2`** — 上游: index-tts/index-tts；许可证: 代码 Apache-2.0；权重 bilibili 模型许可；stars: 25.6k；模型目录（`<TTS_LAB_ROOT>/models`）: `indextts2`（5.5 GB）+ `w2v-bert-2.0`（2.2 GB）；状态: 模型齐全，适配器/环境待建
- **`spark-tts`** — 上游: SparkAudio/Spark-TTS；许可证: **CC-BY-NC-SA-4.0（仅非商业）**；stars: 11.0k；模型目录（`<TTS_LAB_ROOT>/models`）: `spark-tts`（3.7 GB）；状态: 模型齐全，适配器/环境待建
- **`voxcpm2`** — 上游: OpenBMB/VoxCPM；许可证: Apache-2.0；stars: 44.4k；模型目录（`<TTS_LAB_ROOT>/models`）: `voxcpm2`（4.6 GB）；状态: 模型齐全，适配器/环境待建
- **`chatterbox`** — 上游: resemble-ai/chatterbox；许可证: MIT；stars: 29.1k；模型目录（`<TTS_LAB_ROOT>/models`）: `chatterbox`（3.0 GB）；状态: 模型齐全，适配器/环境待建


调研依据（stars/许可证/最近提交/取舍理由）见 [`docs/TTS开源项目调研与选型.md`](docs/TTS开源项目调研与选型.md)；
模型来源、文件哈希、许可证与下载说明见 [`docs/MODEL_DEPLOYMENT.md`](docs/MODEL_DEPLOYMENT.md) 与 `config\models.json`。
每个引擎的 `python` 指向自己的 venv 解释器；接新引擎只需：写 `src\ttslf\workers\<adapter>.py`（`init(spec,cfg)` + `synth(q)` 两个函数）→
在 `service.json` 填 `enabled:true`、`python`、`model_dir`、`voices` → `--selftest --engine <id>` 验证。

### 5.1 自有 ModelScope 模型仓：一引擎一仓 + 扩展模型独立卡

TTS-LF 在 ModelScope 上采用「每个 TTS 模型/引擎一个独立公开仓库 + 独立模型卡（README.md）」，默认分支 `master`。`config\models.json` 的 `sources.modelscope` 已从旧合集仓切换到这些独立仓，`download_models.py` 默认按模型对应的仓库与 `prefix` 下载并逐文件校验 SHA256。

- `PassByYou888/tts-lf-kokoro` — 对应引擎/模型：`kokoro`；内容：Kokoro-82M v1.1 sherpa-onnx 主包 + `kokoro-zh-pth/` + 变体 `kokoro-v1.0/`、`kokoro-zh-v1.1/`；概况：约 1.9 GB
- `PassByYou888/tts-lf-melotts` — 对应引擎/模型：`melotts`；内容：MeloTTS 中文主模型 + `bert-base-multilingual-uncased/` + `bert-base-uncased/` + 变体 `melotts-en/ja/es/fr`；概况：约 7.4 GB
- `PassByYou888/tts-lf-cosyvoice2` — 对应引擎/模型：`cosyvoice2`；内容：CosyVoice2-0.5B 零样本克隆权重；概况：约 3.9 GB
- `PassByYou888/tts-lf-gpt-sovits` — 对应引擎/模型：`gpt-sovits`；内容：GPT-SoVITS v2 预训练权重；概况：约 1.3 GB
- `PassByYou888/tts-lf-indextts2` — 对应引擎/模型：`indextts2`；内容：IndexTTS-2 权重 + `w2v-bert-2.0/` 声学编码器；概况：约 8.2 GB
- `PassByYou888/tts-lf-spark-tts` — 对应引擎/模型：`spark-tts`；内容：Spark-TTS-0.5B（Qwen2.5 骨干）；概况：约 3.9 GB
- `PassByYou888/tts-lf-voxcpm2` — 对应引擎/模型：`voxcpm2`；内容：VoxCPM2 权重 + 变体 `voxcpm1.5/`；概况：约 6.8 GB
- `PassByYou888/tts-lf-chatterbox` — 对应引擎/模型：`chatterbox`；内容：Chatterbox Multilingual 权重 + 变体子目录 `chatterbox-turbo/`、`chatterbox-zh-cmn/`；概况：约 11.5 GB（含变体）
- `PassByYou888/tts-lf-cosyvoice3` — 对应引擎/模型：扩展：Fun-CosyVoice3-0.5B-2512；内容：新一代 CosyVoice3 多语言零样本克隆（中英粤日韩）；概况：约 9.1 GiB
- `PassByYou888/tts-lf-openaudio-s1-mini` — 对应引擎/模型：扩展：Fish OpenAudio S1 Mini；内容：13 语言高保真 TTS（含情感标记）；概况：约 3.4 GiB
- `PassByYou888/tts-lf-fish-speech-1.5` — 对应引擎/模型：扩展：Fish Speech 1.5；内容：多语言 TTS（含 Firefly GAN codec）；概况：约 1.4 GiB
- `PassByYou888/tts-lf-f5-tts` — 对应引擎/模型：扩展：F5-TTS Emilia ZH-EN；内容：中英文零样本语音克隆；概况：约 1.3 GiB
- `PassByYou888/tts-lf-openvoice-v2` — 对应引擎/模型：扩展：OpenVoice V2；内容：音色转换器与 base speaker 权重（MIT）；概况：约 125 MB
- `PassByYou888/tts-lf-chattts` — 对应引擎/模型：扩展：ChatTTS；内容：中英文对话式 TTS；概况：约 2.2 GiB
- `PassByYou888/tts-lf-s2-pro` — 对应引擎/模型：扩展：Fish S2 Pro；内容：高表现力多语言 TTS（含 1.87 GB codec；Fish Audio Research License，仅研究/非商业免费）；概况：约 10.3 GiB

- 旧合集仓 `PassByYou888/tts-lf-models`（514 个文件、约 30.56 GiB）保留作为单仓备份/对照，不再作为下载默认来源。
- 扩展模型已下载到本地暂存（`<models>\extra`）并上传到独立 ModelScope 仓库，模型卡写明了上游、目录、许可证与「未接入 TTS-LF 推理适配器、未做 GPU 实测」状态；其中 CosyVoice3/OpenAudio/Fish Speech/F5-TTS/ChatTTS 多为非商业许可，商用前需核对各模型卡。

---

## 6. Pascal 接口（`clients\pascal\`，副本在 `<tts-workspace>\`）

```pascal
uses TTS.Types, TTS.Json, TTS.Protocol, TTS.Client, TTS.Service.Manager;

var C: TTTSClient; R: TTTSSynthResult;
C := TTTSClient.Create(TTS_DEFAULT_ENDPOINT, TTS_SERVICE_APP_NAME);
try
  if C.Connect then
    R := C.Synthesize('你好，这是 Pascal 调用的语音合成。', 'kokoro', '', 1.0, '');
finally
  C.Free;
end;
```

- `TTTSClient`：`Connect / Sync / Disconnect / WaitForApi / ServicePresent / Ping / Info / ListEngines / ListVoices / Synthesize / Shutdown`；
  进程级 mesh 引用计数 + 临界区串行化，与 CTranslate2.Client / Laya.Client 同款实现。不抛异常，失败填 `ErrorCode/ErrorMessage`。
- `TTTSServiceManager`：自动定位 `tts_lf_service.py`（exe 目录向上 4 级 → `TTS_LF_ROOT` 环境变量 → `<repos>\TTS-LF`）
  与 Python（`TTS_LF_PYTHON` 环境变量 → `<Python>\python.exe` 等），用 `TShellRunner` 隐藏启动、把 stdout/stderr 写入日志并轮询 `tts.info`；`StopService` 通过 `tts.shutdown` 优雅退出。
- Pascal Make（统一生成/矫正 `.lpi`/`.dproj` 并构建）：`pmmake clients\pascal\pmmake.pms --build --mode=Release`（本机仅 FPC/lpi 可验收；Delphi 端仍需外部 Z-core 路径）
- 编译（FPC 3.2.2，控制台程序，已在仓库目录实测 8.5 秒通过）：
  `fpc -Mdelphi -Fu"<repo>\clients\pascal" -Fu"<LingoFuse>\pascal" -FU".\Temp\dcu" -o".\Binary\tts_demo_cli.exe" clients\pascal\demo\tts_demo_cli.lpr`
- Delphi 编译兼容：RAD Studio 37.0 `dcc32`/`dcc64` 编译 `clients\pascal\demo\TTSDelphiCompileTest.dpr` 均 exit 0（L2 仅编译，不提供 Delphi 运行 demo），证据见 `source-data\delphi_compile\`。完整命令与注意点见 [`docs/BUILD_AND_RUN.md`](docs/BUILD_AND_RUN.md) §7.2。

---

## 7. 实测记录（GPU 环境（CUDA），Windows 11 x64 + GPU 环境（CUDA），2026-12-21）

- **硬件 / 环境**：GPU 环境（CUDA，CUDA 12.6 可用）；Python 3.14.7 服务端；envs\sherpa（3.11.18 + sherpa-onnx 2.0.4）；envs\torchbase（3.11.18 + torch 2.6.0+cu124 + transformers 4.27.4）
- **Kokoro 自检**：12 字中文 → 2.505 s @24 kHz，synth 0.709 s（RTF 0.283），`ok: true`
- **MeloTTS 自检**：干净上游 2091453 + 通用补丁 + 离线 `bert_map`，19 字中文 → 3.804 s @44.1 kHz，synth 7.226 s（RTF 1.9），`ok: true`
- **Pascal 自检**：`_1500_TTS_CLI.exe --auto`（23:47 提交后复测）→ 11/11 PASS，exit 0；Kokoro 4.82 s @24 kHz synth 1.62 s RTF 0.34；MeloTTS 5.73 s @44.1 kHz synth 10.15 s RTF 1.77
- **MeloTTS GPU 对照**：同样文本 NVIDIA GPU 上 10.1 s（RTF 3.12）反而比 CPU 慢，因此默认 `device="cpu"`
- **Delphi 编译兼容**：Studio 37.0 `dcc32` / `dcc64` 编译 5 个 TTS 单元 exit 0（L2，仅编译）
- **模型下载/校验**：本地 `download_models.py --check` 11/11 组模型完整；模型已按引擎拆分上传到 8 个自有 ModelScope 仓库 + 7 个扩展 TTS 模型独立仓（另保留旧合集仓 `PassByYou888/tts-lf-models`）；`config/models.json` 已切到独立仓，逐文件远端路径与大小核对 11/11 通过；`melotts-zh` 与 `kokoro` 早先已从自有仓库实拉 + SHA256 复核通过；上游 `upstream` 与 `hf` 源保留为切换开关

---

## 8. 已知限制 / 后续（开源前待办）

1. 其余 6 个引擎的适配器尚未编写，`enabled=false`；模型文件已列入 `config/models.json` 并校验齐全，`tts.list_engines` 会如实给出 `disabled` / 模型与 Python 的检测状态。
2. 命令行 Demo 为主；**LCL 可视化自检台与截图尚未制作**（参考 `<demos>\CTranslate2Pascal_Demo` 的 `_1499_CTranslate2_LCL`）。
3. 长文本未分句切分（`max_text_chars=2000` 内整段送入引擎）；参考音频克隆（CosyVoice2 / GPT-SoVITS / IndexTTS-2 的 zero-shot）将在对应适配器加入 `reference_audio/ref_text` 参数。
4. 模型已按「一引擎一仓」上传到自有 ModelScope 仓库（见 §5.1 与 `docs/MODEL_DEPLOYMENT.md` §5；旧合集仓 `PassByYou888/tts-lf-models` 保留），下载脚本默认从各模型对应的独立仓拉取，可用 `--source upstream` 或 `--source hf` 切回上游。扩展模型（CosyVoice3、OpenAudio S1 Mini、Fish Speech 1.5、F5-TTS、OpenVoice V2、ChatTTS、Fish S2 Pro、MeloTTS/Kokoro/Chatterbox 多语言变体等）已下载并上传到独立模型仓，但尚未接入 `config/models.json` 的运行时清单，也尚未做 GPU 实测。
5. **GitHub 仓库已公开**：<https://github.com/PassByYou888/TTS-LF>（公开仓库，默认分支 `main`，16 个逻辑分组提交，964 个受控文件，Apache-2.0；2026-12-22 00:03 由 CPU 环境 SSH 推送并复核）。后续更新按 Z-KB《GitHub 更新代码标准流程》推进。
6. 仅 Windows x64 验证；Linux / macOS / 其它编译器未实测，详见 [`PLATFORM_COMPATIBILITY.md`](PLATFORM_COMPATIBILITY.md)。

---

## 9. 许可与归属

本仓库自有代码采用 Apache-2.0（`LICENSE`）。LingoFuse Python 绑定以 MIT 许可内置于 `vendor\lingofuse`（来自 `<lingofuse-root>\py\lingofuse`，未修改）；LingoFuse 原生 DLL 不随仓库分发。
各 TTS 引擎与模型权重不入库，遵循各自上游许可（Apache-2.0 / MIT / CC-BY-NC-SA-4.0 / bilibili 模型使用许可等），详见 `THIRD_PARTY_NOTICES.md`、`docs\MODEL_DEPLOYMENT.md` 与 `config\models.json`。

---

## 项目依赖关系

- 本仓库为独立项目，未声明对其他同系列仓库的强制依赖；构建与运行所需的工具链、第三方组件与模型等条件见上文对应章节。

---

## 技术体系构成

按项目源码文件归类：

- 音频编解码与语音体系（S16）
- 跨语言 RPC 与分布式体系（S07）
- AI 体系（S17）

---

## 代码量统计

- 代码行（非空、非注释）：119,698 行
- 物理行：150,972 行
- 代码文件：625 个
- 语言构成：Python 112,212 行（93.7%）；Pascal 5,163 行（4.3%）；Shell/Bat/PS 2,323 行（1.9%）
- 统计口径：代码行为非空且非注释行，不统计二进制、窗体与工程描述文件。

---

## AI 重生成成本假设估算

> 说明：本仓库代码不一定是全部由 AI 生成，很多可能由人工编写；以下仅为“如果本项目全部代码由 AI 从零重新生成”的假设性估算，不代表实际发生费用。价格按 2026 年 12 月 API 标价（1 美元 ≈ 7.1 元人民币）；假设白天工作（不使用 DeepSeek 夜间空闲折扣），按统计学估算，平均每个项目会失败 3 次以上；这里按 3 次失败保守计算（1 次成功 + 3 次失败重试，共 4 次尝试），每轮尝试按源码 token 的输入 5 倍、输出 2 倍计算，不含缓存与 Batch 折扣。
>
> 所有项目都不是凭空造出来的，而是在反反复复的失败、跌倒与重试中不断尝试做出来的，这也是 AI 智能体开发项目的常态。在智能体与 AI 时代普及之前，作者经常推翻自己的设计与架构；每一次推翻都是一次进步，每一次推翻也都是从头再来。大家可以从 ZServer4D，以及从 ZNet 到 ZNetV2 等项目的演进中看到这种蛛丝马迹。

- 源码规模：约 1,721,159 tokens（按 3.34 字符/token 抽样换算）
- 假设 token 消耗：输入约 34,423,180 tokens、输出约 13,769,272 tokens
- DeepSeek（deepseek-v4-pro 白天价）：约 ¥682（$96.00）
- Claude（Claude Sonnet 5.5/5.6）：约 ¥1,466（$207）
- GPT（GPT-6.2 Sol）：约 ¥1,466（$207）

---

## 关于作者

**老张（QQ: 600585）** — 独立开发者（PassByYou888），长期维护 Z 系开源项目。项目与反馈：<https://github.com/PassByYou888>。
