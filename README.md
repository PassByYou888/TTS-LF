# TTS-LF — 多引擎文本转语音 × LingoFuse 服务（接入 Pascal）

> **状态（2026-12-21，v0.1.0）**：服务骨架 + 8 个现代高人气 TTS 引擎注册表已落地；
> **Kokoro-82M v1.1（sherpa-onnx，C++ ONNX 运行时）与 MeloTTS 中文 两个引擎已实测跑通**
> （Python LingoFuse 客户端 + Pascal 客户端 + Q 盘命令行自检 demo 11/11 PASS）。
> 其余 6 个引擎（CosyVoice2 / GPT-SoVITS v2 / IndexTTS-2 / Spark-TTS / VoxCPM2 / Chatterbox）
> 模型权重已在本机齐备，适配器与环境按 §5 顺序补齐即可上线。

TTS-LF 把多个开源 TTS 引擎统一成一个 **LingoFuse 服务节点**（App `TTS`，默认端点 `ipc:tts`）：
调用方只发「文本 + 引擎 + 音色 + 速度」，拿到「WAV 路径 + 采样率 + 时长 + 耗时」。任意语言的 LingoFuse 绑定
（Pascal / Python / C# / ... / HTTP Bridge）都可直接调用，不必关心各引擎的 Python 依赖、模型路径与加载细节。

## 1. 架构

```text
  Pascal 客户端 (TTS.Client.pas)          Python / 其它语言 LingoFuse 客户端
            │  ipc:tts  (LingoFuse v5.05)           │
            └──────────────┬─────────────────────────┘
                           ▼
              tts_lf_service.py  (App "TTS", 仅标准库 + vendored lingofuse)
              ├─ tts.info / tts.health / tts.list_engines / tts.list_voices
              ├─ tts.synthesize / tts.ping / tts.bye / tts.shutdown
              └─ EngineRegistry（每个引擎一个常驻子进程，独立 Python 环境，JSON 行协议）
                   ├─ worker: kokoro     (envs\sherpa)    → sherpa-onnx OfflineTts (C++ ONNX, CPU)
                   ├─ worker: melotts    (envs\torchbase) → melo.api.TTS (PyTorch, CPU)
                   └─ worker: …          8 个引擎注册在同一份 config\service.json
```

设计要点：

- **一引擎一进程**：不同引擎的 torch / transformers / onnxruntime 版本互相冲突，worker 子进程各自使用独立 venv，互不影响；worker 崩溃或显存溢出只杀掉自己。
- **服务本体零第三方依赖**：`tts_lf_service.py` 只依赖 Python 标准库 + `vendor\lingofuse`，任何 Python 3.10+ 都能启动。
- **统一 JSON 信封**：`{"ok":true,"v":1,"api":"tts.synthesize","data":{…},"meta":{…}}` / `{"ok":false,"error":{"code":"…","message":"…"}}`，与 CTranslate2-LF / Laya 桥同一约定（UTF-8 JSON，NUL 结尾字符串，Pascal 侧 `WriteStringBytes` / `ReadStringBytes`）。
- **输出文件而非大对象**：合成结果写 WAV 到 `out_dir`（默认 `D:\TTS_Lab\out`，可由请求 `out` 覆盖），响应只回路径与元数据，LingoFuse 载荷保持很小。

## 2. 目录结构

```text
D:\git\TTS-LF\
├─ tts_lf_service.py            服务入口（--info / --engines / --selftest / 常驻服务）
├─ config\service.json          机器配置：端点、输出目录、8 引擎注册表（python/model_dir/voices/...）
├─ src\ttslf\
│  ├─ config.py / proto.py / engine.py / lfbridge.py
│  └─ workers\worker_main.py + kokoro_sherpa.py + melotts.py + (后续引擎适配器)
├─ vendor\lingofuse\            LingoFuse Python 绑定（自 X:\LingoFuse\py 拷贝，只读使用；**未入库**，见 .gitignore）
├─ deploy\                      LingoFuse64.dll / z_ipc_64.dll / mimalloc*.dll（**二进制未入库**，从 LingoFuse 发布物拷贝）
├─ clients\pascal\              Pascal 接口 5 单元 + lingofuse_import/helper
│  ├─ TTS.Types.pas  TTS.Json.pas  TTS.Protocol.pas  TTS.Client.pas  TTS.Service.Manager.pas
│  └─ demo\tts_demo_cli.lpr     命令行自检 demo 源码（Q:\TTSPascal_Demo\_1500_TTS_CLI 使用）
├─ tests\lf_client_smoke.py     纯 Python LingoFuse 客户端冒烟脚本
├─ scripts\start_service.ps1    后台启动服务的 PowerShell 脚本
├─ docs\                        API.md、TTS开源项目调研与选型.md
├─ logs\                        服务日志（运行期生成）
├─ THIRD_PARTY_NOTICES.md      第三方许可与归属
└─ LICENSE                      Apache-2.0
```

## 3. 快速开始

```powershell
# 1) 查看服务与引擎注册表（不需要启动常驻服务）
C:\Python314\python.exe D:\git\TTS-LF\tts_lf_service.py --info
C:\Python314\python.exe D:\git\TTS-LF\tts_lf_service.py --engines

# 2) 进程内自检合成（会拉起对应 worker 子进程）
C:\Python314\python.exe D:\git\TTS-LF\tts_lf_service.py --selftest --engine kokoro --text "你好，世界"
C:\Python314\python.exe D:\git\TTS-LF\tts_lf_service.py --selftest --engine melotts --text "你好，世界"

# 3) 启动常驻服务（App TTS，ipc:tts）
C:\Python314\python.exe D:\git\TTS-LF\tts_lf_service.py
# 或后台启动：powershell -File D:\git\TTS-LF\scripts\start_service.ps1

# 4) Python 客户端冒烟（info / list_engines / list_voices / synthesize → tts.bye → C4.full_cleanup → os._exit）
C:\Python314\python.exe D:\git\TTS-LF\tests\lf_client_smoke.py ipc:tts kokoro

# 5) Pascal 端：Q:\TTSPascal_Demo\Binary\_1500_TTS_CLI.exe --auto
```

Pascal 自检 demo（`Q:\TTSPascal_Demo\Binary\_1500_TTS_CLI.exe --auto`）共 11 项检查：
服务拉起/附着 → 客户端连接 → `tts.info` → `tts.list_engines` → `tts.list_voices` → Kokoro 合成（校验 RIFF/WAVE 头与大小）→
MeloTTS 合成 → 未知引擎错误码 → 空文本错误码 → 两个 worker 状态 `ready` → 停止服务。
产物：`Binary\_1500_TTS_CLI_result.json`、`Binary\_1500_TTS_CLI_run.log`、`Binary\tts_service_stdout.log`，
WAV 在 `D:\TTS_Lab\out\pascal_kokoro_demo.wav` 与 `pascal_melotts_demo.wav`。

## 4. LingoFuse API（App `TTS`，默认端点 `ipc:tts`）

| API | 请求 data（JSON） | 返回 data（JSON） |
|---|---|---|
| `tts.info` | `{}` | `service, version, protocol, app, default_engine, engines_total, engines_ready[], uptime_s, synth_count, fail_count, out_dir, clients, endpoint` |
| `tts.health` | `{}` | `tts.info` 字段 + `engines{id:引擎状态}` + `callers[]` |
| `tts.list_engines` | `{}` | `default` + `engines[{id,title,upstream,license,languages,device,enabled,python_ok,model_ok,running,status,default_voice,voice_count,notes}]` |
| `tts.list_voices` | `{"engine":"kokoro"}` | `engine, default, count, voices[{id,name}]` |
| `tts.synthesize` | `{"text":"...","engine":"kokoro","voice":"3","speed":1.0,"out":"可选绝对路径或 out_dir 下相对名"}` | `audio_path, engine, voice, sample_rate, duration_s, channels, synth_s, rtf, speaker_id, text_chars, file_bytes, wall_ms, speed` |
| `tts.ping` | `{"note":"..."}` | `pong, uptime_s` |
| `tts.bye` | `{"reason":"..."}` | `bye, removed, callers_left`（只从调用方列表移除，不退出服务） |
| `tts.shutdown` | `{"reason":"..."}` | `accepted:true`，约 0.3 s 后服务与全部 worker 退出 |

错误码：`BAD_REQUEST`、`UNKNOWN_ENGINE`、`ENGINE_DISABLED`、`ENGINE_NOT_READY`、`MODEL_MISSING`、`MODEL_LOAD_FAILED`、
`TEXT_EMPTY`、`TEXT_TOO_LONG`（默认上限 2000 字）、`INFERENCE_FAILED`、`INTERNAL`。完整报文示例见 [`docs/API.md`](docs/API.md)。

引擎别名/默认值：`engine` 可省略或 `auto` → `default_engine`（`kokoro`）；`voice` 省略 → 该引擎 `default_voice`；
`speed` 钳制在 0.5–2.0；`tts.synthesize` 首次调用某个引擎时会冷启动其 worker（加载模型，需等待，Pascal 客户端默认超时 300 s）。

## 5. 引擎注册表（`config\service.json`）

| id | 上游 | 许可证 | stars | 模型目录（`D:\TTS_Lab`） | 状态 |
|---|---|---|---:|---|---|
| `kokoro` | hexgrad/kokoro × k2-fsa/sherpa-onnx | Apache-2.0 | 10.9k / 16.8k | `models\kokoro\kokoro-multi-lang-v1_1` (0.79 GB) | **已接入**，CPU RTF≈0.30，24 kHz，103 说话人（id 0..102，默认 3） |
| `melotts` | myshell-ai/MeloTTS | MIT | 7.7k | `models\melotts-zh` (0.21 GB) | **已接入**，CPU RTF≈1.76，44.1 kHz，中文女声 ZH |
| `cosyvoice2` | FunAudioLLM/CosyVoice | Apache-2.0 | 24.8k | `models\cosyvoice2` (4.07 GB) | 模型齐全，依赖环境待建 |
| `gpt-sovits` | bilibili/GPT-SoVITS | MIT | 65.1k | `models\gpt-sovits` (1.30 GB) | 模型齐全，依赖环境待建 |
| `indextts2` | index-tts/index-tts | Apache-2.0 | 25.6k | `models\indextts2` + `w2v-bert-2.0` (5.90+2.32 GB) | 模型齐全，依赖环境待建 |
| `spark-tts` | SparkAudio/Spark-TTS | Apache-2.0 | 11.0k | `models\spark-tts` (3.95 GB) | 模型齐全，依赖环境待建 |
| `voxcpm2` | OpenBMB/VoxCPM | Apache-2.0 | 44.4k | `models\voxcpm2` (4.96 GB) | 模型齐全，依赖环境待建 |
| `chatterbox` | resemble-ai/chatterbox | MIT | 29.1k | `models\chatterbox` (3.21 GB) | 模型齐全，`chatterbox-tts` 环境待建 |

调研依据（stars/许可证/最近提交/取舍理由）见 [`docs/TTS开源项目调研与选型.md`](docs/TTS开源项目调研与选型.md)。
每个引擎的 `python` 指向自己的 venv 解释器；接新引擎只需：写 `src\ttslf\workers\<adapter>.py`（`init(spec,cfg)` + `synth(q)` 两个函数）→
在 `service.json` 填 `enabled:true`、`python`、`model_dir`、`voices` → `--selftest --engine <id>` 验证。

## 6. Pascal 接口（`clients\pascal\`，副本在 `X:\TTS\`）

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
- `TTTSServiceManager`：自动定位 `tts_lf_service.py`（exe 目录向上 4 级 → `TTS_LF_ROOT` 环境变量 → `D:\git\TTS-LF`）
  与 Python（`TTS_LF_PYTHON` 环境变量 → `C:\Python314\python.exe` 等），用 `TShellRunner` 隐藏启动、把 stdout/stderr 写入日志并轮询 `tts.info`；`StopService` 通过 `tts.shutdown` 优雅退出。
- 编译（FPC 3.2.2，控制台程序）：
  `fpc -Mdelphi -Fu"Q:\TTSPascal_Demo\Common" -Fu"C:\zc\rootlink" -Fu"C:\zc\rootlink\LingoFuse\pascal" -FU"Q:\TTSPascal_Demo\Temp\dcu\_1500_TTS_CLI" -o"Q:\TTSPascal_Demo\Binary\_1500_TTS_CLI.exe" tts_demo_cli.lpr`

## 7. 实测记录（AIBASE5，2026-12-21）

| 项 | 实测值 |
|---|---|
| 硬件 / 环境 | Tesla P40 24 GB（CUDA 12.6 可用，驱动 551.78）；Python 3.14.7 服务端；envs\sherpa（3.11 + sherpa-onnx 2.0.4）；envs\torchbase（3.11 + torch 2.6.0+cu124） |
| Kokoro 合成 | 32 字中文 → 4.81 s @24 kHz，synth 1.43 s（RTF 0.30），231,078 B WAV；冷启动 worker 约 5 s |
| MeloTTS 合成 | 32 字中文 → 5.63 s @44.1 kHz，synth 9.92 s（RTF 1.76），496,998 B WAV；冷启动 worker 约 13 s |
| MeloTTS GPU 对照 | 同样文本 P40 上 10.1 s（RTF 3.12）反而比 CPU 慢，因此默认 `device="cpu"` |
| Pascal 自检 | `_1500_TTS_CLI.exe --auto` → 11/11 PASS，exit 0，约 50 s（含两次冷启动与停止服务） |

## 8. 已知限制 / 后续

1. 其余 6 个引擎的适配器尚未编写，`enabled=false`；`tts.list_engines` 会如实给出 `disabled` / 模型与 Python 的检测状态。
2. 命令行为主；LCL 可视化自检台与截图留待后续版本（参考 `Q:\CTranslate2Pascal_Demo` 的 `_1499_CTranslate2_LCL`）。
3. 长文本未分句切分（`max_text_chars=2000` 内整段送入引擎）；参考音频克隆（CosyVoice2 / GPT-SoVITS / IndexTTS-2 的 zero-shot）将在对应适配器加入 `reference_audio/ref_text` 参数。
4. 模型权重只在本地（`D:\TTS_Lab\models`），尚未上传到 ModelScope `PassByYou888/*`；GitHub 远端仓库尚未创建/推送（按 Z-KB《本地开源项目→GitHub 全流程》与《跨语言模型项目开源规范》执行时再做段 B）。
5. repo 尚未 `git init`（等本地自检与文档定稿后再按逻辑分组提交、建远端）。

## 9. 许可与归属

本仓库自有代码采用 Apache-2.0（`LICENSE`）。LingoFuse 运行时与 Python 绑定来自 `X:\LingoFuse`（只读引用，未修改）。
各 TTS 引擎的代码与权重遵循各自上游许可（Apache-2.0 / MIT），详见 `THIRD_PARTY_NOTICES.md` 与各模型目录的 README/LICENSE。