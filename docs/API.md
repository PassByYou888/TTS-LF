# TTS-LF Service API Reference (Protocol v1)

Service identity: LingoFuse app name `TTS` (`TTS-LF multi-engine text-to-speech service`), default endpoint `ipc:tts`.
The wire protocol is the same UTF-8 JSON text protocol used by CTranslate2-LF and the Laya bridge: the Pascal side writes with `LF.TDataHandle.WriteStringBytes` and reads with `ReadStringBytes`; the Python side uses `server.expose(api, with_input=True)` and accepts a `dict`, JSON text, or `None`.

## 1. Envelope

Request (all fields except `data` are optional; a parameter object may also be passed directly as `data`):

```json
{"v":1, "seq":7, "data":{"text":"Hello, world.","engine":"kokoro","voice":"3","speed":1.0}}
```

The service accepts UTF-8 text in any language supported by the selected engine, including Chinese and English.

Success response:

```json
{"ok":true,"v":1,"api":"tts.synthesize",
 "data":{"audio_path":"<tts-workspace>/out/pascal_kokoro_demo.wav","engine":"kokoro","voice":"3",
         "sample_rate":24000,"duration_s":4.813,"synth_s":1.434,"rtf":0.298,
         "file_bytes":231078,"wall_ms":5942.1,"speed":1.0,"text_chars":32,"num_written":231032},
 "meta":{"elapsed_ms":5947.2,"uid":"a1b2c3d4…","ts":1797861692,"api":"tts.synthesize"}}
```

Failure response:

```json
{"ok":false,"v":1,"api":"tts.synthesize",
 "error":{"code":"UNKNOWN_ENGINE","message":"unknown engine 'no_such_engine' (known: chatterbox, cosyvoice2, gpt-sovits, indextts2, kokoro, melotts, spark-tts, voxcpm2)"},
 "meta":{"elapsed_ms":0.4,"uid":"a1b2c3d4…","ts":1797861692,"api":"tts.synthesize"}}
```

- `meta.uid` contains the first 16 hexadecimal characters of the caller's mesh UID for server-side caller tracking.
- `error.detail` appears only when the server has a stack trace or child-process stderr summary (for operators, not for UI display).
- The server never exits because of a model or child-process failure: exceptions are converted into an `ok:false` envelope.

## 2. API overview

- **`tts.info`** — service identity, engine counts, ready engines, running statistics, output directory, endpoint, current client count.
- **`tts.health`** — all `tts.info` fields plus `engines{id:status}`, `callers[]` (uid/peer/first and last seen/call count/last API), and `liveness_probe`.
- **`tts.list_engines`** — complete status rows for all eight engines, with enabled engines first.
- **`tts.list_voices`** — voice list for a specified engine; if voices are not configured, the worker is started once and queried.
- **`tts.synthesize`** — synthesize speech to a WAV file and return path, duration, sample rate, and timing metrics.
- **`tts.ping`** — liveness probe `{pong:true, uptime_s, note}`.
- **`tts.bye`** — remove the caller from the server tracking table without stopping the service: `{bye, removed, callers_left}`.
- **`tts.shutdown`** — request service exit: immediately returns `{accepted:true}`, then the service and all workers exit after about 0.3 s.

Unknown APIs are rejected by the LingoFuse routing layer. The complete service error-code set is in §3.

### 2.1 `tts.info`

Request `data: {}`. Response `data` fields:

- **`service` / `version` / `protocol`** — type str / str / int; values `"TTS-LF"` / `"0.1.0"` / `1`.
- **`app`** — type str; LingoFuse app name `"TTS"`.
- **`default_engine`** — type str; `"kokoro"`.
- **`engines_total`** — type int; 8.
- **`engines_ready`** — type str[]; engine ids whose worker is currently loaded (empty before the first synthesis; status is `stopped`).
- **`uptime_s`** — type float; seconds since service start.
- **`synth_count` / `fail_count`** — type int; successful/failed synthesis count.
- **`out_dir`** — type str; `<tts-workspace>/out`.
- **`python`** — type str; server interpreter version (for example `3.14.7`).
- **`clients`** — type int; current tracked caller count (attached by `lfbridge`).
- **`endpoint`** — type str; `ipc:tts` (attached by `lfbridge`).

### 2.2 `tts.health`

Request `data: {}`. Returns `tts.info` plus:

- `engines`: `{ "<id>": {status row, see 2.3} }`.
- `callers`: `[{uid, peer, first_seen, last_seen, calls, last_api}, …]`; `uid` is a 16-character hexadecimal prefix.
- `liveness_probe`: bool; whether LingoFuse supports active liveness probing.

### 2.3 `tts.list_engines`

Request `data: {}`. Returns `{"default":"kokoro","engines":[…8 rows…]}`. Each row contains:

- **`id` / `title`** — for example `kokoro` / `Kokoro-82M v1.1 (sherpa-onnx)`.
- **`upstream` / `license`** — upstream repository and license.
- **`languages`** — language list, for example `["zh","en"]`.
- **`device`** — from the running worker when available, otherwise from configuration, for example `cpu`.
- **`enabled`** — whether `service.json` enables the engine.
- **`python_ok` / `model_ok`** — whether the worker interpreter exists / whether `required_files` are all present.
- **`running`** — whether the worker child process is alive and ready.
- **`status`** — one of `disabled`, `python_missing`, `model_incomplete`, `stopped`, `ready`.
- **`default_voice` / `voice_count`** — default voice / number of configured voices.
- **`notes`** — configuration note (upstream information or integration hint).

Ordering: enabled engines first, then ascending by `id`. `status=stopped` means "enabled but not yet woken by the first synthesis request".

### 2.4 `tts.list_voices`

Request `data: {"engine":"kokoro"}` (`engine` may be omitted to use the default engine). Response:

```json
{"engine":"kokoro","default":"3","count":3,
 "voices":[{"id":"3","name":"Chinese default #3"},{"id":"10","name":"Chinese voice #10"},{"id":"50","name":"Chinese voice #50"}]}
```

MeloTTS: `{"engine":"melotts","default":"ZH","count":1,"voices":[{"id":"ZH","name":"Chinese female (ZH)"}]}`.

### 2.5 `tts.synthesize`

Request `data`:

- **`text`** — required; non-empty UTF-8 string, trimmed length no greater than `max_text_chars` (default 2000). Chinese and other engine-supported languages are accepted.
- **`engine`** — optional; engine id or alias; omitted/`auto` uses `default_engine`.
- **`voice`** — optional; voice id within the engine; omitted uses the engine's `default_voice`; an unknown voice falls back to the default for adapters that support fallback, otherwise the adapter may return `INFERENCE_FAILED`.
- **`speed`** — optional; 0.5–2.0, clamped when out of range, default 1.0.
- **`out`** — optional; absolute path or filename relative to `out_dir`; omitted auto-generates `tts_<engine>_<YYYYMMDD_HHMMSS>_<sequence>.wav`.

Response `data`:

- **`audio_path`** — from service; final absolute WAV path (16-bit PCM).
- **`engine` / `voice` / `speed` / `text_chars`** — from service; effective parameters echoed back.
- **`sample_rate`** — from worker; 24000 for Kokoro, 44100 for MeloTTS, and the native engine rate for others.
- **`duration_s`** — from worker; audio duration in seconds.
- **`synth_s` / `rtf`** — from worker; pure inference seconds / real-time factor (lower is faster).
- **`num_written`** — from worker; number of sample frames written (Kokoro mono; MeloTTS written sample count).
- **`file_bytes`** — from service; WAV file size.
- **`wall_ms`** — from service; end-to-end wall time including first-call cold start and worker model loading.

Measured example (2026-12-21, CUDA-capable GPU environment):

```text
kokoro  voice=3  -> pascal_kokoro_demo.wav   4.813 s @24000 Hz  synth 1.434 s  rtf 0.298  wall 5942 ms   231078 B
melotts voice=ZH -> pascal_melotts_demo.wav  5.634 s @44100 Hz  synth 9.924 s  rtf 1.761  wall 24636 ms  496998 B
```

Timeouts: the service waits up to 300 s for a worker by default (`worker_call_timeout_s` or per-engine `call_timeout_s`); the Pascal client `Synthesize` default is also 300 s.

### 2.6 `tts.ping`

Request `data` optionally `{"note":"…"}` → `{"pong":true,"uptime_s":12.3,"note":"…"}`.

### 2.7 `tts.bye`

Request `data` optionally `{"reason":"…"}` → `{"bye":true,"removed":true,"callers_left":0}`.

### 2.8 `tts.shutdown`

Request `data` optionally `{"reason":"…"}` → `{"accepted":true}`. The service then runs `stop()`: stop the LingoFuse server, terminate each worker, and call `os._exit(0)`.

## 3. Error codes

- **`BAD_REQUEST`** — request body is not a JSON object, `data` is not an object, or `speed` is not numeric.
- **`ENGINE_DISABLED`** — engine exists but `enabled=false`.
- **`UNKNOWN_ENGINE`** — engine id is not in the registry (the message lists all known ids).
- **`ENGINE_NOT_READY`** — worker failed to start, died, or timed out during `ready`.
- **`MODEL_MISSING`** — model directory is missing one of `required_files`.
- **`MODEL_LOAD_FAILED`** — worker threw an exception while initializing the model.
- **`TEXT_EMPTY`** — `text` is missing, not a string, or empty after trimming.
- **`TEXT_TOO_LONG`** — text exceeds `max_text_chars`.
- **`INFERENCE_FAILED`** — inference exception, worker returned `ok:false`, or timeout.
- **`INTERNAL`** — other unclassified server exception.

## 4. Child-worker protocol (internal)

The service starts workers with `python -u -X utf8 -m ttslf.workers.worker_main --engine <id> --config <service.json>` and `PYTHONPATH=<repo>/src`. At startup, the worker duplicates fd 1 as the protocol stream and redirects fd 1 to `logs/worker_<id>.log` so third-party prints cannot corrupt the protocol. stdin/stdout carry one JSON object per line:

- **worker → service (ready):** `{"ready":true,"engine":"kokoro","device":"cpu","sample_rate":24000,"voices":[…],"default_voice":"3"}`
- **service → worker:** `{"cmd":"synth","text":"…","voice":"3","speed":1.0,"out":"<workspace>/x.wav"}`
- **worker → service (success):** `{"ok":true,"audio_path":"…","sample_rate":24000,"duration_s":4.813,"synth_s":1.434,"rtf":0.298,"num_written":115512}`
- **worker → service (failure):** `{"ok":false,"code":"INFERENCE_FAILED","message":"…"}`
- **service → worker:** `{"cmd":"shutdown"}` → worker replies `{"ok":true}` and exits.

`logs/worker_<id>.log` stores stderr and third-party prints for that engine; `ENGINE_NOT_READY` includes the last 30 lines in `detail`.

## 5. Pascal client usage (`clients/pascal/`)

```pascal
uses TTS.Types, TTS.Json, TTS.Protocol, TTS.Client, TTS.Service.Manager;

// 1) Attach to or start the service
Mgr := TTTSServiceManager.Create(TTSDefaultServiceConfig('', TTS_DEFAULT_ENDPOINT, ''));
try
  Msg := '';
  if not Mgr.EnsureService(Msg) then   // probe ipc:tts first; if absent, start tts_lf_service.py and wait for tts.info
    raise Exception.Create(string(Msg));
  C := TTTSClient.Create(TTS_DEFAULT_ENDPOINT, TTS_SERVICE_APP_NAME);
  if C.Connect then
  try
    // 2) Query
    Info := C.Info;                     // TTTSServiceInfo
    Health := C.Health;                 // tts.health (also returned as TTTSServiceInfo)
    Engs := C.ListEngines;              // TTTSEngineList
    Voices := C.ListVoices('kokoro');   // TTTSVoiceList
    // 3) Synthesize
    R := C.Synthesize('Hello from TTS-LF.', 'kokoro', '', 1.0, '');
    if R.Ok then
      ShowMessage(Format('%s  %.2fs @%dHz', [R.AudioPath, R.DurationS, R.SampleRate]))
    else
      ShowMessage(R.ErrorCode + ': ' + R.ErrorMessage);
    // 4) Optional: remove this caller or request service shutdown
    C.Bye('demo done');                 // tts.bye: remove caller, keep service running
    C.ShutdownService('demo done');     // tts.shutdown: request service exit (use carefully with multiple clients)
  finally
    C.Disconnect;                       // sends tts.bye and releases mesh references
    C.Free;
  end;
finally
  Mgr.Free;
end;
```

Key points:

- `TTTSClient` methods: `Connect / Sync / Disconnect / WaitForApi / ServicePresent / Ping / Info / Health / ListEngines / ListVoices / Synthesize / Bye / ShutdownService / Shutdown`. `Connect` calls `LF_PrepareDone` once per process, then creates the mesh connection; `Disconnect` sends `tts.bye`. Do not call `LF_Call` again from inside an event callback with the same name.
- No method raises exceptions: failures return `Ok=False` and fill `ErrorCode` / `ErrorMessage` (the error codes in §3, or client-side `CLIENT_NOT_CONNECTED` / `TIMEOUT` / `BAD_RESPONSE`).
- `TTTSServiceManager.Create` requires a `TTTSServiceConfig`, normally produced by `TTSDefaultServiceConfig(BaseDir, Endpoint, LogFile)`.
- `TTTSServiceManager.EnsureService` (alias `EnsureRunning`) searches for the service script in this order: **`TTS_LF_ROOT` environment variable first** → four parent levels above the executable → development tree `<repos>/TTS-LF`. Python selection order: `TTS_LF_PYTHON` → `<Python>/python.exe` → `PATH`. Logs are written to `<exe-dir>/tts_service_stdout.log` and `tts_service_stderr.log`.
- `StopService` (alias `ShutdownService`) sends `tts.shutdown` and waits for the port to close; it executes even if other clients are attached (intended for the CLI demo's exclusive scenario).
- `TTS_LF_ROOT` is verified with FPC 3.2.2: when it points to `<tts-workspace>/app`, `_1500_TTS_CLI.exe --auto` starts the local service automatically and passes 11/11 checks (output in `<tts-workspace>/out/`).

### 5.1 High-level wrapper `TTTSFacade` (recommended for application code)

`clients/pascal/TTS.Facade.pas` wraps "probe/start service → connect → wait for `tts.info` → query/synthesize → close" into an exception-free facade for Pascal applications that do not want to deal with LingoFuse details:

```pascal
uses TTS.Types, TTS.Facade;

var
  F: TTTSFacade;
  Msg: string;
  R: TTTSSynthResult;
  Opt: TTTSSpeakOptions;
begin
  F := TTTSFacade.Create(TTS_DEFAULT_ENDPOINT, True, False); // AutoStart=True, AutoStop=False (shared service stays up)
  try
    if not F.EnsureReady(Msg) then
      begin
        ShowMessage('TTS-LF is unavailable: ' + Msg);
        Exit;
      end;
    // Short form: default engine and voice
    R := F.Speak('Give every idea a voice.');
    // Explicit options:
    Opt := TTSDefaultSpeakOptions('kokoro');
    Opt.Voice := '3';
    Opt.Speed := 1.0;
    R := F.SpeakOptions('Hello from TTTSFacade.', Opt);
    if not R.Ok then
      ShowMessage(string(R.ErrorCode) + ': ' + string(R.ErrorMessage));
  finally
    F.Free; // Bye + Disconnect; calls ShutdownService only when AutoStop=True and this object started the service
  end;
end;
```

- Constructor: `TTTSFacade.Create(const AEndpoint = TTS_DEFAULT_ENDPOINT; AAutoStart = True; AAutoStop = False; const ABaseDir = ''; const ALogFile = '')`.
- Methods: `EnsureReady(out Msg)`, `Info`, `Engines`, `Voices(Engine)`, `Speak(Text, Engine, Voice, Speed, OutPath)`, `SpeakOptions(Text, Opt)`, `Close`.
- Properties: `Ready`, `LastError`, `Client`, `Manager`. `TTTSSpeakOptions` fields: `Engine`, `Voice`, `Speed`, `OutPath`, initialized with `TTSDefaultSpeakOptions(Engine)`.

## 6. Python client (`tests/lf_client_smoke.py`)

```powershell
<python> <repo>\tests\lf_client_smoke.py ipc:tts kokoro "Hello from the LingoFuse Python client."
```

The script connects to `ipc:tts` through `vendor/lingofuse` `C4`, calls `tts.info` / `tts.list_engines` / `tts.list_voices` / `tts.synthesize`, validates the responses, sends `tts.bye`, then calls `C4.full_cleanup()` to stop the event loop and `os._exit(code)`. Measured: exit 0, about 16 s including 3 s service startup and Kokoro worker cold start.

**Exit notes:** LingoFuse C4 has native reader threads. Before exiting, a Python script must call `C4.full_cleanup()` (or `C4.shutdown()`) and then `os._exit`, otherwise interpreter shutdown can hang. Do not send `tts.shutdown` from the same Python C4 client and wait for that client to exit: the service disappears within 0.3 s and the native IPC thread can remain stuck, leaving a single-threaded residual process (`--shutdown-server` is only for cases where residual processes do not matter). The normal pattern is for the smoke script to send `tts.bye` and exit on its own; stop the service through Pascal `ShutdownService` (verified clean) or an external process stop/restart.

## 7. Configuration (`config/service.json`)

- **`app` / `endpoint` / `default_engine`** — `"TTS"` / `"ipc:tts"` / `"kokoro"`.
- **`out_dir` / `log_dir`** — default output and log directories (relative paths resolve against the repository root).
- **`max_text_chars` / `worker_ready_timeout_s` / `worker_call_timeout_s`** — text limit, worker readiness timeout (default 180 s), per-call timeout (default 300 s).
- **`lingofuse_dir`** — optional explicit LingoFuse Python package directory; when omitted, the service tries `vendor/lingofuse`, then `<lingofuse-root>/py`.
- **`engines.<id>`** — `title, upstream, license, languages, enabled, python, model_dir, repo_dir, required_files[], device, voices[{id,name}], default_voice, notes, call_timeout_s?, env?`.