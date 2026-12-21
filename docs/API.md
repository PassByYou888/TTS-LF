# TTS-LF 服务 API 参考（协议 v1）

服务标识：LingoFuse App 名 `TTS`（`TTS-LF multi-engine text-to-speech service`），默认端点 `ipc:tts`。
线协议与 CTranslate2-LF / Laya 桥相同：**UTF-8 JSON 文本**，Pascal 侧 `LF.TDataHandle.WriteStringBytes` 写入、`ReadStringBytes` 读回；
Python 侧 `server.expose(api, with_input=True)`，入参为 `dict`（或 JSON 文本 / `None`）。

## 1. 信封

请求（除 `data` 外均可选；也允许直接把参数对象当 `data` 传入）：

```json
{"v":1, "seq":7, "data":{"text":"你好，世界","engine":"kokoro","voice":"3","speed":1.0}}
```

成功响应：

```json
{"ok":true,"v":1,"api":"tts.synthesize",
 "data":{"audio_path":"<tts-workspace>\out\pascal_kokoro_demo.wav","engine":"kokoro","voice":"3",
         "sample_rate":24000,"duration_s":4.813,"synth_s":1.434,"rtf":0.298,
         "file_bytes":231078,"wall_ms":5942.1,"speed":1.0,"text_chars":32,"num_written":231032},
 "meta":{"elapsed_ms":5947.2,"uid":"a1b2c3d4…","ts":1797861692,"api":"tts.synthesize"}}
```

失败响应：

```json
{"ok":false,"v":1,"api":"tts.synthesize",
 "error":{"code":"UNKNOWN_ENGINE","message":"unknown engine 'no_such_engine' (known: chatterbox, cosyvoice2, gpt-sovits, indextts2, kokoro, melotts, spark-tts, voxcpm2)"},
 "meta":{"elapsed_ms":0.4,"uid":"a1b2c3d4…","ts":1797861692,"api":"tts.synthesize"}}
```

- `meta.uid` 是调用方 mesh UID 的前 16 位十六进制，用于服务端调用方跟踪。
- `error.detail` 只在服务端有堆栈/子进程 stderr 摘要时出现（给运维看，不面向 UI）。
- 服务端永远不会因为一次模型/子进程异常而退出：异常统一转成 `ok:false` 信封。

## 2. API 一览

- **`tts.info`**：服务身份、引擎计数、已 ready 引擎列表、运行统计、输出目录、端点、当前客户端数
- **`tts.health`**：`tts.info` 全部字段 + `engines{id:状态}` + `callers[]`（uid/peer/首末时间/调用次数/最近 API）+ `liveness_probe`
- **`tts.list_engines`**：8 个引擎的完整状态行（enabled 排前）
- **`tts.list_voices`**：指定引擎的音色表（配置里没写 voices 时会拉起 worker 问一次）
- **`tts.synthesize`**：语音合成，写 WAV 文件，返回路径与时长/采样率/耗时指标
- **`tts.ping`**：存活探测 `{pong:true, uptime_s, note}`
- **`tts.bye`**：调用方从服务端跟踪表移除自己（不退出服务）`{bye, removed, callers_left}`
- **`tts.shutdown`**：请求服务退出：立即回 `{accepted:true}`，约 0.3 s 后服务与全部 worker 退出


未知 API 会由 LingoFuse 路由层返回错误；服务层错误码全集见 §6。

### 2.1 `tts.info`

请求 `data: {}`。`data` 字段：

- **`service` / `version` / `protocol`** — 类型: str / str / int；含义: `"TTS-LF"` / `"0.1.0"` / `1`
- **`app`** — 类型: str；含义: LingoFuse App 名 `"TTS"`
- **`default_engine`** — 类型: str；含义: `"kokoro"`
- **`engines_total`** — 类型: int；含义: 8
- **`engines_ready`** — 类型: str[]；含义: 当前 worker 已加载的引擎 id（没调用过合成前为空，状态为 `stopped`）
- **`uptime_s`** — 类型: float；含义: 服务启动秒数
- **`synth_count` / `fail_count`** — 类型: int；含义: 成功/失败合成次数
- **`out_dir`** — 类型: str；含义: `<tts-workspace>\out`
- **`python`** — 类型: str；含义: 服务端解释器版本（如 `3.14.7`）
- **`clients`** — 类型: int；含义: 当前跟踪到的调用方数量（由 `lfbridge` 附加）
- **`endpoint`** — 类型: str；含义: `ipc:tts`（由 `lfbridge` 附加）


### 2.2 `tts.health`

请求 `data: {}`。= `tts.info` +：

- `engines`: `{ "<id>": {状态行，见 2.3} }`
- `callers`: `[{uid, peer, first_seen, last_seen, calls, last_api}, …]`（`uid` 为 16 位十六进制前缀）
- `liveness_probe`: bool，LingoFuse 是否支持主动探活

### 2.3 `tts.list_engines`

请求 `data: {}`。返回 `{"default":"kokoro","engines":[…8 行…]}`，每行：

- **`id` / `title`**：如 `kokoro` / `Kokoro-82M v1.1 (sherpa-onnx)`
- **`upstream` / `license`**：上游仓库与许可证
- **`languages`**：语言列表，如 `["zh","en"]`
- **`device`**：运行中取 worker 上报值；否则取配置，如 `cpu`
- **`enabled`**：`service.json` 是否启用
- **`python_ok` / `model_ok`**：worker 解释器文件是否存在 / `required_files` 是否齐全
- **`running`**：worker 子进程是否存活且已 ready
- `status` | `disabled` \ | `python_missing` \ | `model_incomplete` \ | `stopped` \ | `ready`
- **`default_voice` / `voice_count`**：默认音色 / 配置内音色数量
- **`notes`**：配置备注（上游说明、接入提示）


排序：`enabled` 的在前，其后按 `id` 升序。`status=stopped` 只表示「已启用但尚未被首次合成唤醒」。

### 2.4 `tts.list_voices`

请求 `data: {"engine":"kokoro"}`（`engine` 可省略 → 默认引擎）。返回：

```json
{"engine":"kokoro","default":"3","count":3,
 "voices":[{"id":"3","name":"zf_xiaoxiao (女 中)"},{"id":"10","name":"…"},{"id":"50","name":"…"}]}
```

MeloTTS：`{"engine":"melotts","default":"ZH","count":1,"voices":[{"id":"ZH","name":"中文 (ZH)"}]}`。

### 2.5 `tts.synthesize`

请求 `data`：

- **`text`** — 必填: 是；说明: 非空 UTF-8 字符串，去首尾空白后 ≤ `max_text_chars`（默认 2000）
- **`engine`** — 必填: 否；说明: 引擎 id 或别名；省略/`auto` → `default_engine`
- **`voice`** — 必填: 否；说明: 引擎内音色 id；省略 → 该引擎 `default_voice`；不存在的音色回退到默认（部分引擎会报 `INFERENCE_FAILED`，以适配器为准）
- **`speed`** — 必填: 否；说明: 0.5–2.0，越界被钳制，默认 1.0
- **`out`** — 必填: 否；说明: 绝对路径，或相对 `out_dir` 的文件名；省略则自动命名 `tts_<engine>_<YYYYMMDD_HHMMSS>_<序号>.wav`


返回 `data`（由 worker 的 synth 结果 + 服务补充字段组成）：

- **`audio_path`** — 来源: 服务；含义: 最终 WAV 绝对路径（16-bit PCM）
- **`engine` / `voice` / `speed` / `text_chars`** — 来源: 服务；含义: 回显实际生效的参数
- **`sample_rate`** — 来源: worker；含义: 24000（Kokoro）/ 44100（MeloTTS）
- **`duration_s`** — 来源: worker；含义: 音频时长（秒）
- **`synth_s` / `rtf`** — 来源: worker；含义: 纯推理秒数 / 实时率（越小越快）
- **`num_written`** — 来源: worker；含义: 采样帧数（Kokoro 单声道；MeloTTS 为写入采样数）
- **`file_bytes`** — 来源: 服务；含义: WAV 文件大小
- **`wall_ms`** — 来源: 服务；含义: 端到端墙钟耗时，**含**首次冷启动 worker 加载模型的时间


实测（2026-12-21，GPU 环境（CUDA） NVIDIA GPU）：

```text
kokoro  voice=3  → pascal_kokoro_demo.wav   4.813 s @24000 Hz  synth 1.434 s  rtf 0.298  wall 5942 ms   231078 B
melotts voice=ZH → pascal_melotts_demo.wav  5.634 s @44100 Hz  synth 9.924 s  rtf 1.761  wall 24636 ms  496998 B
```

超时：服务等 worker 的默认上限 300 s（`worker_call_timeout_s` / 引擎级 `call_timeout_s`）；Pascal 客户端 `Synthesize` 默认同样 300 s。

### 2.6 `tts.ping`

请求 `data` 可选 `{"note":"…"}` → `{"pong":true,"uptime_s":12.3,"note":"…"}`。

### 2.7 `tts.bye`

请求 `data` 可选 `{"reason":"…"}` → `{"bye":true,"removed":true,"callers_left":0}`。

### 2.8 `tts.shutdown`

请求 `data` 可选 `{"reason":"…"}` → `{"accepted":true}`，随后服务 `stop()`：停 LingoFuse 服务器 → 逐个终止 worker → `os._exit(0)`。

## 3. 错误码

- **`BAD_REQUEST`**：请求体不是 JSON 对象 / `data` 不是对象 / `speed` 非数字
- **`ENGINE_DISABLED`**：引擎存在但 `enabled=false`
- **`UNKNOWN_ENGINE`**：引擎 id 不在注册表（消息里给出全部已知 id）
- **`ENGINE_NOT_READY`**：worker 启动失败/中途死亡、`ready` 超时
- **`MODEL_MISSING`**：模型目录缺 `required_files` 之一
- **`MODEL_LOAD_FAILED`**：worker 初始化模型抛异常
- **`TEXT_EMPTY`**：`text` 缺失、非字符串或去空白后为空
- **`TEXT_TOO_LONG`**：超过 `max_text_chars`
- **`INFERENCE_FAILED`**：推理中抛异常 / worker 返回 `ok:false` / 超时
- **`INTERNAL`**：其它未归类的服务端异常


## 4. 子进程 worker 协议（内部）

服务用 `python -u -X utf8 -m ttslf.workers.worker_main --engine <id> --config <service.json>` 拉起 worker（`PYTHONPATH=<repo>\src`）。
worker 启动时把 fd 1 `dup` 成协议流、把 fd 1 重定向到 `logs\worker_<id>.log`（第三方库的 print 不会污染协议）。
stdin/stdout 每行一个 JSON：

- **worker→服务（就绪）**：`{"ready":true,"engine":"kokoro","device":"cpu","sample_rate":24000,"voices":[…],"default_voice":"3"}`
- **服务→worker**：`{"cmd":"synth","text":"…","voice":"3","speed":1.0,"out":"<workspace>\x.wav"}`
- **worker→服务（成功）**：`{"ok":true,"audio_path":"…","sample_rate":24000,"duration_s":4.813,"synth_s":1.434,"rtf":0.298,"num_written":115512}`
- **worker→服务（失败）**：`{"ok":false,"code":"INFERENCE_FAILED","message":"…"}`
- **服务→worker**：`{"cmd":"shutdown"}` → worker 回 `{"ok":true}` 并退出


`logs\worker_<id>.log` 保存该引擎的全部 stderr / 第三方打印；`ENGINE_NOT_READY` 的 `detail` 会带最后 30 行。

## 5. Pascal 客户端用法（`clients\pascal\`）

```pascal
uses TTS.Types, TTS.Json, TTS.Protocol, TTS.Client, TTS.Service.Manager;

// 1) 附着/拉起服务
Mgr := TTTSServiceManager.Create(TTSDefaultServiceConfig('', TTS_DEFAULT_ENDPOINT, ''));
try
  Msg := '';
  if not Mgr.EnsureService(Msg) then   // 先探测 ipc:tts 上已有服务；没有则用 TShellRunner 后台拉起 tts_lf_service.py 并等 tts.info
    raise Exception.Create(string(Msg));
  C := TTTSClient.Create(TTS_DEFAULT_ENDPOINT, TTS_SERVICE_APP_NAME);
  if C.Connect then
  try
    // 2) 查询
    Info := C.Info;                     // TTTSServiceInfo
    Health := C.Health;                 // tts.health（同样汇总为 TTTSServiceInfo）
    Engs := C.ListEngines;              // TTTSEngineList
    Voices := C.ListVoices('kokoro');   // TTTSVoiceList
    // 3) 合成
    R := C.Synthesize('要合成的中文文本', 'kokoro', '', 1.0, '');
    if R.Ok then
      ShowMessage(Format('%s  %.2fs @%dHz', [R.AudioPath, R.DurationS, R.SampleRate]))
    else
      ShowMessage(R.ErrorCode + ': ' + R.ErrorMessage);
    // 4) 可选：只通知服务移除自己，或请求关闭服务
    C.Bye('demo done');                 // tts.bye：只移除调用方，不退出服务
    C.ShutdownService('demo done');     // tts.shutdown：请求服务退出（多客户端场景慎用）
  finally
    C.Disconnect;                       // 发 tts.bye 并释放 mesh 引用
    C.Free;
  end;
finally
  Mgr.Free;
end;
```

要点：

- `TTTSClient` 方法：`Connect / Sync / Disconnect / WaitForApi / ServicePresent / Ping / Info / Health / ListEngines / ListVoices / Synthesize / Bye / ShutdownService / Shutdown`。
  `Connect` 先 `LF_PrepareDone`（每进程仅一次），再建 mesh 连接；`Disconnect` 发 `tts.bye`。同名事件回调里**禁止**再调 `LF_Call`。
- 所有方法不抛异常：失败时返回 `Ok=False` 并填 `ErrorCode` / `ErrorMessage`（代码即 §3 错误码，或客户端侧 `CLIENT_NOT_CONNECTED` / `TIMEOUT` / `BAD_RESPONSE`）。
- `TTTSServiceManager.Create` 需要传入 `TTTSServiceConfig`，通常由 `TTSDefaultServiceConfig(BaseDir, Endpoint, LogFile)` 生成。
- `TTTSServiceManager.EnsureService`（别名 `EnsureRunning`）找服务脚本顺序：**环境变量 `TTS_LF_ROOT` 优先** → exe 目录向上 4 级 → 开发树 `<repos>\TTS-LF`；
  Python 顺序：`TTS_LF_PYTHON` → `<Python>\python.exe` → PATH。日志写 `<exe目录>\tts_service_stdout.log` 与 `tts_service_stderr.log`。
- `StopService`（别名 `ShutdownService`）发 `tts.shutdown` 并等端口释放；若已有其他客户端附着仍会执行（命令行 demo 独占场景）。
- 环境变量 `TTS_LF_ROOT` 已在 FPC 3.2.2 实测验证：指向 `<tts-workspace>\app` 时，`_1500_TTS_CLI.exe --auto` 自动拉起 本地服务并通过 11/11 自检（输出写入 `<tts-workspace>\out\`）。

### 5.1 高层封装 `TTTSFacade`（推荐应用层直接使用）

`clients\pascal\TTS.Facade.pas` 把「探测/拉起服务 → 连接 → 等 `tts.info` → 查询/合成 → 关闭」收敛为一个不抛异常的门面对象，适合不关心 LingoFuse 细节的 Pascal 应用直接使用：

```pascal
uses TTS.Types, TTS.Facade;

var
  F: TTTSFacade;
  Msg: string;
  R: TTTSSynthResult;
  Opt: TTTSSpeakOptions;
begin
  F := TTTSFacade.Create(TTS_DEFAULT_ENDPOINT, True, False); // AutoStart=True, AutoStop=False（共享服务不随程序退出）
  try
    if not F.EnsureReady(Msg) then
      begin
        ShowMessage('TTS-LF 不可用: ' + Msg);
        Exit;
      end;
    // 简写：默认引擎/音色
    R := F.Speak('把想法变成声音，让每一段文字都有温度。');
    // 或显式指定参数：
    Opt := TTSDefaultSpeakOptions('kokoro');
    Opt.Voice := '3';
    Opt.Speed := 1.0;
    R := F.SpeakOptions('你好，这是 TTS.Facade 合成的语音。', Opt);
    if not R.Ok then
      ShowMessage(string(R.ErrorCode) + ': ' + string(R.ErrorMessage));
  finally
    F.Free; // Bye + Disconnect；仅当 AutoStop=True 且服务由本对象拉起时才 ShutdownService
  end;
end;
```

- 构造：`TTTSFacade.Create(const AEndpoint = TTS_DEFAULT_ENDPOINT; AAutoStart = True; AAutoStop = False; const ABaseDir = ''; const ALogFile = '')`。
- 方法：`EnsureReady(out Msg)`、`Info`、`Engines`、`Voices(Engine)`、`Speak(Text, Engine, Voice, Speed, OutPath)`、`SpeakOptions(Text, Opt)`、`Close`。
- 属性：`Ready`、`LastError`、`Client`、`Manager`；`TTTSSpeakOptions` 字段：`Engine`、`Voice`、`Speed`、`OutPath`，可用 `TTSDefaultSpeakOptions(Engine)` 初始化。

## 6. Python 客户端（`tests\lf_client_smoke.py`）

```powershell
<Python>\python.exe <repos>\TTS-LF\tests\lf_client_smoke.py ipc:tts kokoro "你好，我是 LingoFuse 的 Python 客户端。"
```

脚本用 `vendor\lingofuse` 的 `C4` 连接 `ipc:tts`，依次调用 `tts.info` / `tts.list_engines` / `tts.list_voices` / `tts.synthesize`，校验返回后 `tts.bye`，再 `C4.full_cleanup()` 停事件循环并 `os._exit(code)` 退出；实测 exit=0、约 16 s（含服务启动 3 s 与 Kokoro worker 冷启动）。

**退出注意**：LingoFuse C4 有原生读线程，脚本结束前必须 `C4.full_cleanup()`（或 `C4.shutdown()`）+ `os._exit`，否则解释器退出时会挂住。另外**不要用同一个 Python C4 客户端发 `tts.shutdown` 后等它自己退出**：服务在 0.3 s 内消失，客户端的原生 IPC 线程会卡在收尾状态，进程变成单线程残留（`--shutdown-server` 仅保留给不关心进程残留的场景）。正常做法是冒烟脚本发 `tts.bye` 后自行退出；停服务交给 Pascal 的 `ShutdownService`（实测可干净停掉并退出）或外部 `Stop-Process` / 重启机器。

## 7. 配置项（`config\service.json`）

- **`app` / `endpoint` / `default_engine`**：`"TTS"` / `"ipc:tts"` / `"kokoro"`
- **`out_dir` / `log_dir`**：默认输出与日志目录（相对路径按仓库根解析）
- **`max_text_chars` / `worker_ready_timeout_s` / `worker_call_timeout_s`**：文本上限、worker 就绪等待（默认 180 s）、单次调用超时（默认 300 s）
- **`lingofuse_dir`**：可选：显式指定 LingoFuse Python 包目录；省略时依次找 `vendor\lingofuse`、`<lingofuse-root>\py`
- **`engines.<id>`**：`title, upstream, license, languages, enabled, python, model_dir, repo_dir, required_files[], device, voices[{id,name}], default_voice, notes, call_timeout_s?, env?`
