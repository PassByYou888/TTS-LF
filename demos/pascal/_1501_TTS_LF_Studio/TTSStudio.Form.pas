unit TTSStudio.Form;
{ ============================================================================
  _1501_TTS_LF_Studio - "TTS-LF Voice Studio"

  A self-contained LCL showcase for application developers:
    * seven engines as one-click cards
    * real editable prompt + presets + voice picker + speed slider
    * real TTTSClient synthesis on a worker thread (keeps the UI responsive)
    * real WAV envelope preview, duration / sample-rate / RTF tiles
    * WAV playback (Windows winmm) and output-folder shortcut
    * --auto mode synthesizes a sample, writes JSON/log and captures a PNG

  Build: FPC 3.2.2 + Lazarus LCL (see demo README).
  ============================================================================ }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses
  Classes, SysUtils, Math, TypInfo, Forms, Controls, Graphics, Dialogs, StdCtrls,
  ExtCtrls, Windows, LazUTF8, Z.Core, Z.PascalStrings, Z.Json,
  TTS.Types, TTS.Client, TTS.Protocol, TTS.Json, TTS.Service.Manager,
  TTSDemo.Kit;

var
  GDemoExitCode: Integer = 1;

type
  TStudioSynthThread = class(TThread)
  public
    Endpoint: string;
    FText: string;
    Engine: string;
    Voice: string;
    Speed: Double;
    OutPath: string;
    Result: TTTSSynthResult;
    Msg: string;
    Done: Boolean;
    procedure Execute; override;
  end;

  TTTSStudioForm = class(TForm)
  private
    FMemo: TMemo;
    FTimer: TTimer;
    FWorker: TStudioSynthThread;
    FMgr: TTTSServiceManager;
    FInfo: TTTSServiceInfo;
    FEngines: TTTSEngineList;
    FVoices: array[0..6] of TTTSVoiceList;
    FEnabled: array[0..6] of Boolean;
    FSelectedEngine: Integer;
    FSelectedVoice: Integer;
    FSelectedPreset: Integer;
    FSpeed: Double;
    FEndpoint: string;
    FServiceReady: Boolean;
    FServiceMsg: string;
    FInitDone: Boolean;
    FBusy: Boolean;
    FDraggingSpeed: Boolean;
    FHasResult: Boolean;
    FResult: TTTSSynthResult;
    FPeaks: TDoubleArray;
    FStatus: string;
    FStatusErr: Boolean;
    FStatusOk: Boolean;
    FHoverStart: Boolean;
    FAuto: Boolean;
    FAutoPhase: Integer;
    FAutoTicks: Integer;
    FShotPath: string;
    FLog: string;
    FExitCode: Integer;
    RLeftPanel, RRightPanel: TRect;
    RMemoBox: TRect;
    RPreset: array[0..3] of TRect;
    REngineCard: array[0..6] of TRect;
    RVoiceBtn, RSpeedTrack: TRect;
    RStartBtn, RPlayBtn, RFolderBtn: TRect;
    RWaveBox: TRect;
    RStat: array[0..2] of TRect;
    RPlayBig, RFolderRight: TRect;
    RCloseBtn, RMinBtn: TRect;
    procedure BuildUI;
    procedure InitService;
    procedure LoadSample;
    procedure SetStatus(const S: string; Kind: Integer);
    procedure StartSynth;
    procedure PollWorker;
    procedure FinishAuto;
    procedure SaveAutoEvidence(const ShotDetail: string);
    procedure DoPaint(Sender: TObject);
    procedure DoMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure DoMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure DoMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure DoShow(Sender: TObject);
    procedure DoTimer(Sender: TObject);
    procedure DoMemoChange(Sender: TObject);
    procedure DoClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure DoDestroy(Sender: TObject);
    function CurrentEngineId: string;
    function CurrentVoiceId: string;
    function CurrentVoiceLabel: string;
    function EngineFound(const Id: string): Boolean;
    function OutDir: string;
    procedure SelectEngine(Idx: Integer);
    procedure UpdateSpeedFromX(X: Integer);
    procedure HandleClick(X, Y: Integer);
    procedure DrawEngineCards;
    procedure DrawWaveform;
    procedure DrawStatsAndMeta;
    procedure DrawHeader;
  public
    constructor Create(AOwner: TComponent); override;
    property ExitCode: Integer read FExitCode;
  end;

implementation

const
  C_BG_TOP = TColor($00180C07);
  C_BG_BOT = TColor($000E0704);
  C_PANEL = TColor($002B150E);
  C_PANEL2 = TColor($0024150D);
  C_BORDER = TColor($005A3A22);
  C_BORDER_SOFT = TColor($003B2618);
  C_TEXT = TColor($00FFF8F0);
  C_MUTED = TColor($00B8A08E);
  C_CYAN = TColor($00F8BD38);
  C_TEAL = TColor($00B5D42D);
  C_VIOLET = TColor($00FA8BA7);
  C_ORANGE = TColor($003C8CFF);
  C_RED = TColor($007A5CFF);
  C_GREEN = TColor($008CD34E);

  EngineIds: array[0..6] of string =
    ('kokoro', 'melotts', 'cosyvoice2', 'gpt-sovits', 'spark-tts', 'voxcpm2', 'chatterbox');
  EngineTitles: array[0..6] of string =
    ('Kokoro', 'MeloTTS', 'CosyVoice2', 'GPT-SoVITS', 'Spark-TTS', 'VoxCPM2', 'Chatterbox');
  EngineSubs: array[0..6] of string =
    ('82M · compact', 'ZH voice · steady', 'Zero-shot cloning', 'Few-shot cloning',
     '0.5B · ZH/EN', 'End-to-end 48kHz', '23 langs · vivid');
  EngineBadges: array[0..6] of string =
    ('CPU', 'CPU', 'GPU', 'GPU', 'GPU', 'GPU', 'GPU');
  PresetNames: array[0..3] of string =
    ('Short Video', 'Product Launch', 'Bedtime Story', 'Tech News');
  PresetTexts: array[0..3] of string =
    ('Turn ideas into voice, and give every word a little warmth.',
     'Introducing our next-generation voice assistant, where every idea speaks up.',
     'Moonlight rested on the sill as the story began with goodnight.',
     'Today in tech: our multi-engine speech service is now live.');

function TColorOf(R, G, B: Byte): TColor; inline;
begin
  Result := C32(R, G, B);
end;

function BoolStr(V: Boolean): string;
begin
  if V then Result := 'true' else Result := 'false';
end;

function PickStr(Cond: Boolean; const A, B: string): string;
begin
  if Cond then Result := A else Result := B;
end;

function JsonEscape(const S: string): string;
var
  i: Integer;
  c: Char;
begin
  Result := '';
  for i := 1 to Length(S) do
    begin
      c := S[i];
      case c of
        '"': Result := Result + '\"';
        '\': Result := Result + '\\';
        #13: Result := Result + '\r';
        #10: Result := Result + '\n';
        #9: Result := Result + '\t';
      else
        Result := Result + c;
      end;
    end;
end;

procedure TStudioSynthThread.Execute;
var
  C: TTTSClient;
begin
  Done := False;
  Msg := '';
  FillChar(Result, SizeOf(Result), 0);
  C := TTTSClient.Create(Endpoint, TTS_SERVICE_APP_NAME);
  try
    try
      if not C.Connect then
        begin
          Msg := 'connect failed: ' + string(C.LastError.Text);
          Exit;
        end;
      try
        Result := C.Synthesize(TPascalString(FText), Engine, Voice, Speed, OutPath);
        if not Result.Ok then
          Msg := string(Result.ErrorCode.Text) + ': ' + string(Result.ErrorMessage.Text);
        C.Bye('studio demo', TTS_TIMEOUT_FAST_MS);
      finally
        C.Disconnect;
      end;
    except
      on e: Exception do
        Msg := 'exception: ' + e.Message;
    end;
  finally
    C.Free;
    Done := True;
  end;
end;

constructor TTTSStudioForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BorderStyle := bsNone;
  Position := poScreenCenter;
  ClientWidth := 1280;
  ClientHeight := 840;
  Color := C_BG_BOT;
  DoubleBuffered := True;
  KeyPreview := True;
  Caption := 'TTS-LF Voice Studio';
  FAuto := HasCmd('auto');
  FShotPath := CmdValue('shot', '');
  FSelectedEngine := 0;
  FSelectedVoice := 0;
  FSelectedPreset := 0;
  FSpeed := 1.0;
  FEndpoint := CmdValue('endpoint', TTS_DEFAULT_ENDPOINT);
  FServiceReady := False;
  FServiceMsg := '';
  FInitDone := False;
  FBusy := False;
  FDraggingSpeed := False;
  FHasResult := False;
  FStatusErr := False;
  FStatusOk := False;
  FHoverStart := False;
  FAutoPhase := 0;
  FAutoTicks := 0;
  FExitCode := 1;
  FLog := '';
  SetStatus('Connecting to TTS-LF service...', 0);
  BuildUI;
  LoadSample;
  OnPaint := @DoPaint;
  OnMouseDown := @DoMouseDown;
  OnMouseMove := @DoMouseMove;
  OnMouseUp := @DoMouseUp;
  OnShow := @DoShow;
  OnClose := @DoClose;
  OnDestroy := @DoDestroy;
end;

procedure TTTSStudioForm.BuildUI;
var
  i, col, row: Integer;
begin
  RLeftPanel := MakeRect(32, 96, 784, 820);
  RRightPanel := MakeRect(800, 96, 1248, 820);
  RMemoBox := MakeRect(60, 150, 756, 286);
  RPreset[0] := MakeRect(60, 298, 214, 336);
  RPreset[1] := MakeRect(222, 298, 354, 336);
  RPreset[2] := MakeRect(362, 298, 494, 336);
  RPreset[3] := MakeRect(502, 298, 634, 336);
  for i := 0 to 6 do
    begin
      col := i mod 4;
      row := i div 4;
      REngineCard[i] := MakeRect(60 + col * 176, 380 + row * 84,
        60 + col * 176 + 168, 380 + row * 84 + 76);
      FEnabled[i] := True;
      FVoices[i].Ok := False;
      FVoices[i].Count := 0;
    end;
  RVoiceBtn := MakeRect(116, 544, 414, 592);
  RSpeedTrack := MakeRect(438, 582, 756, 594);
  RStartBtn := MakeRect(60, 704, 360, 760);
  RPlayBtn := MakeRect(376, 704, 530, 760);
  RFolderBtn := MakeRect(546, 704, 756, 760);
  RWaveBox := MakeRect(828, 164, 1220, 344);
  for i := 0 to 2 do
    RStat[i] := MakeRect(828 + i * 135, 364, 828 + i * 135 + 122, 464);
  RPlayBig := MakeRect(828, 704, 1044, 760);
  RFolderRight := MakeRect(1060, 704, 1220, 760);
  RCloseBtn := MakeRect(1224, 20, 1256, 52);
  RMinBtn := MakeRect(1186, 20, 1218, 52);

  FMemo := TMemo.Create(Self);
  FMemo.Parent := Self;
  FMemo.BoundsRect := MakeRect(74, 160, 744, 272);
  FMemo.BorderStyle := bsNone;
  FMemo.Color := TColorOf(9, 15, 29);
  FMemo.Font.Name := 'Microsoft YaHei UI';
  FMemo.Font.Size := 14;
  FMemo.Font.Color := C_TEXT;
  FMemo.WordWrap := True;
  FMemo.ScrollBars := ssNone;
  FMemo.WantReturns := True;
  FMemo.WantTabs := False;
  FMemo.OnChange := @DoMemoChange;

  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 120;
  FTimer.OnTimer := @DoTimer;
end;

procedure TTTSStudioForm.LoadSample;
begin
  FMemo.Text := PresetTexts[FSelectedPreset];
  FMemo.SelStart := Length(FMemo.Text);
  FMemo.SelLength := 0;
end;

procedure TTTSStudioForm.SetStatus(const S: string; Kind: Integer);
begin
  FStatus := S;
  FStatusOk := Kind = 2;
  FStatusErr := Kind = 3;
  Invalidate;
end;

function TTTSStudioForm.EngineFound(const Id: string): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to FEngines.Count - 1 do
    if SameText(string(FEngines.Engines[i].Id.Text), Id) then
      Exit(True);
end;

procedure TTTSStudioForm.InitService;
var
  cfg: TTTSServiceConfig;
  pm: TPascalString;
  C: TTTSClient;
  i: Integer;
begin
  try
    cfg := TTSDefaultServiceConfig(TTSExeDir, FEndpoint, '');
    FMgr := TTTSServiceManager.Create(cfg);
  except
    on e: Exception do
      begin
        FServiceMsg := 'manager: ' + e.Message;
        SetStatus('Service init failed: ' + FServiceMsg, 3);
        AppendLogLine(FLog, 'service init error: ' + FServiceMsg);
        Exit;
      end;
  end;
  if not FMgr.EnsureService(pm) then
    begin
      FServiceMsg := string(pm.Text);
      SetStatus('Service connection failed: ' + FServiceMsg, 3);
      AppendLogLine(FLog, 'service ensure failed: ' + FServiceMsg);
      Exit;
    end;
  C := TTTSClient.Create(FEndpoint, TTS_SERVICE_APP_NAME);
  try
    if not C.Connect then
      begin
        FServiceMsg := 'connect: ' + string(C.LastError.Text);
        SetStatus('Cannot connect to TTS-LF: ' + FServiceMsg, 3);
        Exit;
      end;
    try
      FInfo := C.Health;
      if not FInfo.Ok then
        FInfo := C.Info;
      if not FInfo.Ok then
        begin
          FServiceMsg := string(FInfo.ErrorCode.Text) + ': ' + string(FInfo.ErrorMessage.Text);
          SetStatus('Service did not respond: ' + FServiceMsg, 3);
          Exit;
        end;
      FEngines := C.ListEngines;
      if FEngines.Ok then
        begin
          AppendLogLine(FLog, Format('service version=%s engines=%d default=%s',
            [string(FInfo.Version.Text), FEngines.Count, string(FInfo.DefaultEngine.Text)]));
          for i := 0 to 6 do
            begin
              FEnabled[i] := EngineFound(EngineIds[i]);
              if FEnabled[i] and (EngineIds[i] <> 'cosyvoice2') then
                try
                  FVoices[i] := C.ListVoices(EngineIds[i]);
                except
                  FVoices[i].Ok := False;
                end;
            end;
        end;
      C.Bye('studio init', TTS_TIMEOUT_FAST_MS);
      FServiceReady := True;
      SetStatus('Ready · 7 engines connected. Click Synthesize to listen.', 0);
    finally
      C.Disconnect;
    end;
  except
    on e: Exception do
      begin
        FServiceMsg := 'client: ' + e.Message;
        SetStatus('Service error: ' + FServiceMsg, 3);
        AppendLogLine(FLog, 'client error: ' + FServiceMsg);
      end;
  end;
  C.Free;
end;

function TTTSStudioForm.CurrentEngineId: string;
begin
  Result := EngineIds[FSelectedEngine];
end;

function TTTSStudioForm.CurrentVoiceId: string;
begin
  Result := '';
  if (FSelectedEngine >= 0) and (FSelectedEngine <= 6) and FVoices[FSelectedEngine].Ok and
     (FVoices[FSelectedEngine].Count > 0) then
    begin
      if FSelectedVoice < 0 then FSelectedVoice := 0;
      if FSelectedVoice >= FVoices[FSelectedEngine].Count then
        FSelectedVoice := FVoices[FSelectedEngine].Count - 1;
      Result := string(FVoices[FSelectedEngine].Voices[FSelectedVoice].Id.Text);
    end;
end;

function TTTSStudioForm.CurrentVoiceLabel: string;
begin
  Result := 'Default voice';
  if (FSelectedEngine >= 0) and (FSelectedEngine <= 6) and FVoices[FSelectedEngine].Ok and
     (FVoices[FSelectedEngine].Count > 0) then
    begin
      if FSelectedVoice >= FVoices[FSelectedEngine].Count then
        FSelectedVoice := 0;
      Result := string(FVoices[FSelectedEngine].Voices[FSelectedVoice].Name.Text);
    end
  else
    Result := 'Default voice (selected by engine)';
end;

function TTTSStudioForm.OutDir: string;
begin
  if FServiceReady and FInfo.Ok and (FInfo.OutDir.Text <> '') then
    Result := string(FInfo.OutDir.Text)
  else
    Result := TTSExeDir;
end;

procedure TTTSStudioForm.SelectEngine(Idx: Integer);
begin
  if (Idx < 0) or (Idx > 6) then Exit;
  if not FEnabled[Idx] then
    begin
      SetStatus(EngineTitles[Idx] + ' unavailable', 3);
      Exit;
    end;
  FSelectedEngine := Idx;
  FSelectedVoice := 0;
  SetStatus('Selected ' + EngineTitles[Idx] + ' · Click Synthesize to generate speech', 0);
end;

procedure TTTSStudioForm.UpdateSpeedFromX(X: Integer);
var
  t: Double;
begin
  t := (X - RSpeedTrack.Left) / Max(1, RSpeedTrack.Right - RSpeedTrack.Left);
  if t < 0 then t := 0;
  if t > 1 then t := 1;
  FSpeed := 0.5 + t * 1.5;
  FSpeed := Round(FSpeed * 100) / 100;
  Invalidate;
end;

procedure TTTSStudioForm.StartSynth;
var
  txt, outPath: string;
begin
  if FBusy then Exit;
  if not FServiceReady then
    begin
      SetStatus('Service offline: ' + FServiceMsg, 3);
      Exit;
    end;
  txt := Trim(FMemo.Text);
  if txt = '' then
    begin
      SetStatus('Enter some text to synthesize', 3);
      Exit;
    end;
  FBusy := True;
  FHasResult := False;
  FPeaks := nil;
  FStatusErr := False;
  FStatusOk := False;
  FStatus := 'Synthesizing with ' + EngineTitles[FSelectedEngine] + '...';
  outPath := '';
  FWorker := TStudioSynthThread.Create(True);
  FWorker.Endpoint := FEndpoint;
  FWorker.FText := txt;
  FWorker.Engine := CurrentEngineId;
  FWorker.Voice := CurrentVoiceId;
  FWorker.Speed := FSpeed;
  FWorker.OutPath := outPath;
  FWorker.FreeOnTerminate := False;
  FWorker.Start;
  FTimer.Enabled := True;
  AppendLogLine(FLog, Format('synth start engine=%s voice=%s speed=%.2f chars=%d',
    [FWorker.Engine, FWorker.Voice, FSpeed, UTF8Length(txt)]));
  Invalidate;
end;

procedure TTTSStudioForm.PollWorker;
var
  tmpPeaks: TDoubleArray;
  wavDur: Double;
begin
  if (FWorker = nil) or (not FWorker.Done) then Exit;
  FResult := FWorker.Result;
  FBusy := False;
  if FResult.Ok then
    begin
      FHasResult := True;
      FSelectedPreset := -1;
      if ReadWavPeaks(string(FResult.AudioPath.Text), 62, tmpPeaks, wavDur) then
        FPeaks := tmpPeaks
      else
        FPeaks := nil;
      SetStatus(Format('Done · %s · %.2f s · RTF %.2f · Click Audition Voice',
        [string(FResult.Engine.Text), FResult.DurationS, FResult.Rtf]), 2);
      AppendLogLine(FLog, Format('synth ok engine=%s voice=%s audio=%s duration=%.3f sample_rate=%d synth=%.3f rtf=%.3f bytes=%d',
        [string(FResult.Engine.Text), string(FResult.Voice.Text), string(FResult.AudioPath.Text),
         FResult.DurationS, FResult.SampleRate, FResult.SynthS, FResult.Rtf, FResult.FileBytes]));
    end
  else
    begin
      FHasResult := False;
      SetStatus('Synthesis failed: ' + FWorker.Msg, 3);
      AppendLogLine(FLog, 'synth failed: ' + FWorker.Msg);
    end;
  FreeAndNil(FWorker);
  Invalidate;
end;

procedure TTTSStudioForm.DoShow(Sender: TObject);
begin
  if not FInitDone then
    begin
      FTimer.Enabled := True;
    end;
end;

procedure TTTSStudioForm.DoTimer(Sender: TObject);
begin
  if not FInitDone then
    begin
      FInitDone := True;
      InitService;
      FAutoTicks := 0;
      if not FAuto then
        begin
          FTimer.Enabled := False;
          Invalidate;
          Exit;
        end;
    end;
  if FWorker <> nil then
    begin
      PollWorker;
      if FWorker <> nil then
        Exit;
    end;
  if FAutoPhase = 3 then
    begin
      FTimer.Enabled := False;
      Close;
      Exit;
    end;
  if not FAuto then
    begin
      if not FBusy then FTimer.Enabled := False;
      Exit;
    end;
  Inc(FAutoTicks);
  if FAutoPhase = 0 then
    begin
      if FAutoTicks >= 8 then
        begin
          FAutoTicks := 0;
          FAutoPhase := 1;
          StartSynth;
        end;
    end
  else if FAutoPhase = 1 then
    begin
      if not FBusy then
        begin
          if FHasResult then
            begin
              FAutoPhase := 2;
              FAutoTicks := 0;
            end
          else
            begin
              FExitCode := 1;
              FinishAuto;
            end;
        end;
    end
  else if FAutoPhase = 2 then
    begin
      if FAutoTicks >= 8 then
        FinishAuto;
    end;
end;

procedure TTTSStudioForm.FinishAuto;
var
  shot, detail: string;
begin
  FTimer.Enabled := False;
  shot := FShotPath;
  if shot = '' then
    shot := TTSSideFile('_screen.png');
  try
    if TTSCaptureForm(Self, shot, detail) then
      AppendLogLine(FLog, 'shot ok: ' + shot + ' (' + detail + ')')
    else
      AppendLogLine(FLog, 'shot failed: ' + shot + ' (' + detail + ')');
  except
    on e: Exception do
      AppendLogLine(FLog, 'shot exception: ' + e.Message);
  end;
  SaveAutoEvidence(detail);
  if FHasResult then FExitCode := 0 else FExitCode := 1;
  GDemoExitCode := FExitCode;
  FAutoPhase := 3;
  FAutoTicks := 0;
  FTimer.Enabled := True;
end;

procedure TTTSStudioForm.SaveAutoEvidence(const ShotDetail: string);
var
  root: TZ_JsonObject;
  logFile: string;
begin
  root := TZ_JsonObject.Create;
  try
    root.S['demo'] := '_1501_TTS_LF_Studio';
    root.S['time'] := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
    root.B['ok'] := FHasResult;
    root.S['endpoint'] := FEndpoint;
    root.S['selected_engine'] := EngineTitles[FSelectedEngine];
    root.S['voice'] := CurrentVoiceLabel;
    root.F['speed'] := FSpeed;
    if FHasResult then
      begin
        root.S['audio_path'] := string(FResult.AudioPath.Text);
        root.S['engine'] := string(FResult.Engine.Text);
        root.S['result_voice'] := string(FResult.Voice.Text);
        root.I['sample_rate'] := FResult.SampleRate;
        root.F['duration_s'] := FResult.DurationS;
        root.F['synth_s'] := FResult.SynthS;
        root.F['rtf'] := FResult.Rtf;
        root.F['wall_ms'] := FResult.WallMs;
        root.L['file_bytes'] := FResult.FileBytes;
        root.I['waveform_peak_count'] := Length(FPeaks);
      end;
    root.S['shot_detail'] := ShotDetail;
    root.S['status'] := FStatus;
    root.B['service_ready'] := FServiceReady;
    WriteFileBytes(TTSSideFile('_result.json'), TTSJsonBytes(root));
  finally
    DisposeObject(root);
  end;
  logFile := TTSSideFile('_run.log');
  WriteFileTextUtf8(logFile, FLog);
end;

procedure TTTSStudioForm.DoClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  StopWav;
  FTimer.Enabled := False;
  if not FAuto then GDemoExitCode := 0;
  if FMgr <> nil then
    begin
      DisposeObject(FMgr);
      FMgr := nil;
    end;
end;

procedure TTTSStudioForm.DoDestroy(Sender: TObject);
begin
  if FWorker <> nil then
    begin
      FWorker.WaitFor;
      FreeAndNil(FWorker);
    end;
  if (not FAuto) and (FLog <> '') then
    WriteFileTextUtf8(TTSSideFile('_run.log'), FLog);
end;

procedure TTTSStudioForm.DoMemoChange(Sender: TObject);
begin
  FSelectedPreset := -1;
  Invalidate;
end;

procedure TTTSStudioForm.HandleClick(X, Y: Integer);
var
  i, n: Integer;
begin
  if RectHas(RCloseBtn, X, Y) then
    begin
      Close;
      Exit;
    end;
  if RectHas(RMinBtn, X, Y) then
    begin
      Application.Minimize;
      Exit;
    end;
  if FBusy then Exit;
  for i := 0 to 3 do
    if RectHas(RPreset[i], X, Y) then
      begin
        FSelectedPreset := i;
        FMemo.Text := PresetTexts[i];
        FMemo.SelStart := Length(FMemo.Text);
        SetStatus('Loaded sample script: ' + PresetNames[i], 0);
        AppendLogLine(FLog, 'preset=' + PresetNames[i]);
        Exit;
      end;
  for i := 0 to 6 do
    if RectHas(REngineCard[i], X, Y) then
      begin
        SelectEngine(i);
        Exit;
      end;
  if RectHas(RVoiceBtn, X, Y) then
    begin
      n := 0;
      if FVoices[FSelectedEngine].Ok then n := FVoices[FSelectedEngine].Count;
      if n > 1 then
        begin
          FSelectedVoice := (FSelectedVoice + 1) mod n;
          SetStatus('Voice changed to: ' + CurrentVoiceLabel, 0);
        end
      else
        SetStatus('Using engine default voice (' + CurrentVoiceLabel + ')', 0);
      Exit;
    end;
  if RectHas(MakeRect(RSpeedTrack.Left, RSpeedTrack.Top - 24, RSpeedTrack.Right, RSpeedTrack.Bottom + 18), X, Y) then
    begin
      FDraggingSpeed := True;
      UpdateSpeedFromX(X);
      Exit;
    end;
  if RectHas(RStartBtn, X, Y) then
    begin
      StartSynth;
      Exit;
    end;
  if RectHas(RPlayBtn, X, Y) or RectHas(RPlayBig, X, Y) then
    begin
      if FHasResult and PlayWav(string(FResult.AudioPath.Text)) then
        begin
          SetStatus('Playing: ' + ExtractFileName(string(FResult.AudioPath.Text)), 2);
          AppendLogLine(FLog, 'play ' + string(FResult.AudioPath.Text));
        end
      else if FHasResult then
        SetStatus('No playable audio file found', 3)
      else
        SetStatus('Synthesize a clip first', 3);
      Exit;
    end;
  if RectHas(RFolderBtn, X, Y) or RectHas(RFolderRight, X, Y) then
    begin
      if not OpenFolder(OutDir) then
        SetStatus('Cannot open output folder: ' + OutDir, 3);
      Exit;
    end;
end;

procedure TTTSStudioForm.DoMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbLeft then Exit;
  if (Y < 90) and (not RectHas(RCloseBtn, X, Y)) and (not RectHas(RMinBtn, X, Y)) then
    begin
      ReleaseCapture;
      SendMessage(Handle, WM_NCLBUTTONDOWN, HTCAPTION, 0);
      Exit;
    end;
  HandleClick(X, Y);
  Invalidate;
end;

procedure TTTSStudioForm.DoMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  i: Integer;
  clickable: Boolean;
begin
  if FDraggingSpeed and (ssLeft in Shift) then
    begin
      UpdateSpeedFromX(X);
      Exit;
    end;
  clickable := RectHas(RCloseBtn, X, Y) or RectHas(RMinBtn, X, Y) or
    RectHas(RStartBtn, X, Y) or RectHas(RPlayBtn, X, Y) or RectHas(RFolderBtn, X, Y) or
    RectHas(RVoiceBtn, X, Y) or RectHas(RPlayBig, X, Y) or RectHas(RFolderRight, X, Y);
  for i := 0 to 3 do
    if RectHas(RPreset[i], X, Y) then clickable := True;
  for i := 0 to 6 do
    if RectHas(REngineCard[i], X, Y) then clickable := True;
  if RectHas(MakeRect(RSpeedTrack.Left, RSpeedTrack.Top - 24, RSpeedTrack.Right, RSpeedTrack.Bottom + 18), X, Y) then
    clickable := True;
  if clickable then Cursor := crHandPoint else Cursor := crDefault;
  if RectHas(RStartBtn, X, Y) <> FHoverStart then
    begin
      FHoverStart := RectHas(RStartBtn, X, Y);
      Invalidate;
    end;
end;

procedure TTTSStudioForm.DoMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FDraggingSpeed := False;
end;

procedure TTTSStudioForm.DrawHeader;
var
  r: TRect;
  i, x: Integer;
begin
  // header glow band
  FillGradientV(Canvas, MakeRect(0, 0, ClientWidth, 150), TColorOf(17, 30, 60), TColorOf(8, 12, 25));
  // subtle dot grid on the far right
  for x := 840 to 1230 do
    if x mod 30 = 0 then
      for i := 104 to 800 do
        if i mod 30 = 0 then
          Canvas.Pixels[x, i] := TColorOf(26, 42, 72);
  // logo tile
  r := MakeRect(36, 20, 88, 72);
  FillRoundRect(Canvas, r, 16, TColorOf(30, 58, 104), C_CYAN, 1);
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Width := 4;
  Canvas.Pen.Color := C_CYAN;
  for i := 0 to 4 do
    begin
      x := 48 + i * 7;
      if i mod 2 = 0 then
        begin
          Canvas.MoveTo(x, 54);
          Canvas.LineTo(x, 38);
        end
      else
        begin
          Canvas.MoveTo(x, 58);
          Canvas.LineTo(x, 34);
        end;
    end;
  Canvas.Pen.Width := 1;
  DrawTextAt(Canvas, 104, 16, 'TTS-LF Voice Studio', 24, C_TEXT, True);
  DrawTextAt(Canvas, 106, 52, 'Multi-engine TTS · 7 models ready · LingoFuse × Pascal native client', 12, C_MUTED);
  // status pill
  r := MakeRect(852, 26, 1128, 66);
  FillRoundRect(Canvas, r, 20, TColorOf(15, 32, 48), TColorOf(40, 92, 80), 1);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_GREEN;
  Canvas.Pen.Style := psClear;
  Canvas.Ellipse(872, 42, 882, 52);
  Canvas.Pen.Style := psSolid;
  if FServiceReady then
    DrawTextAt(Canvas, 892, 36, 'Online · 7 engines ready', 12, TColorOf(156, 232, 188))
  else
    DrawTextAt(Canvas, 892, 36, 'Offline · click for status', 12, C_RED);
  // window buttons
  FillRoundRect(Canvas, RCloseBtn, 16, TColorOf(34, 28, 48), TColorOf(78, 54, 90), 1);
  DrawTextAt(Canvas, RCloseBtn.Left + 9, RCloseBtn.Top + 5, '×', 15, C_TEXT, True);
  FillRoundRect(Canvas, RMinBtn, 16, TColorOf(20, 28, 48), TColorOf(50, 70, 108), 1);
  DrawTextAt(Canvas, RMinBtn.Left + 9, RMinBtn.Top + 10, '—', 13, C_MUTED, True);
end;

procedure TTTSStudioForm.DrawEngineCards;
var
  i, x, y, w, h: Integer;
  r, br: TRect;
  sel: Boolean;
  title, sub, badge: string;
begin
  DrawTextAt(Canvas, 60, 352, 'Select Engine', 13, C_TEXT, True);
  DrawTextAt(Canvas, 600, 355, '7 available · click to switch', 12, C_MUTED);
  for i := 0 to 6 do
    begin
      r := REngineCard[i];
      sel := i = FSelectedEngine;
      if sel then
        DrawCard(Canvas, r, 14, TColorOf(22, 44, 76), C_CYAN, True)
      else
        DrawCard(Canvas, r, 14, TColorOf(12, 20, 38), C_BORDER_SOFT, False);
      if sel then
        begin
          Canvas.Brush.Style := bsSolid;
          Canvas.Brush.Color := C_CYAN;
          Canvas.Pen.Style := psClear;
          Canvas.RoundRect(r.Left, r.Top + 14, r.Left + 4, r.Bottom - 14, 4, 4);
          Canvas.Pen.Style := psSolid;
        end;
      title := EngineTitles[i];
      sub := EngineSubs[i];
      badge := EngineBadges[i];
      Canvas.Font.Name := 'Microsoft YaHei UI';
      Canvas.Font.Size := 12;
      Canvas.Font.Style := [fsBold];
      w := TextWidthPx(Canvas, badge) + 10;
      br := MakeRect(r.Right - w - 6, r.Top + 8, r.Right - 6, r.Top + 30);
      Canvas.Font.Size := 11;
      title := Ellipsize(Canvas, title, (br.Left - 4) - (r.Left + 12));
      DrawTextAt(Canvas, r.Left + 12, r.Top + 10, title, 11, C_TEXT, True);
      DrawTextAt(Canvas, r.Left + 14, r.Top + 38, Ellipsize(Canvas, sub, r.Right - r.Left - 22), 12, C_MUTED);
      Canvas.Font.Name := 'Microsoft YaHei UI';
      Canvas.Font.Size := 12;
      Canvas.Font.Style := [fsBold];
      if sel then
        FillRoundRect(Canvas, br, 10, TColorOf(25, 68, 88), C_TEAL, 1)
      else
        FillRoundRect(Canvas, br, 10, TColorOf(18, 30, 52), C_BORDER_SOFT, 1);
      DrawTextAt(Canvas, br.Left + 7, br.Top + 3, badge, 12, C_TEAL, True);
    end;
end;

procedure TTTSStudioForm.DrawWaveform;
var
  n, i, x, cy, h: Integer;
  peak: Double;
  r: TRect;
  labelText: string;
begin
  DrawTextAt(Canvas, 828, 118, 'Live Preview', 17, C_TEXT, True);
  r := MakeRect(1072, 122, 1220, 146);
  FillRoundRect(Canvas, r, 12, TColorOf(14, 30, 48), TColorOf(38, 70, 106), 1);
  DrawTextAt(Canvas, r.Left + 10, r.Top + 4, 'WAV · 16-bit · Hi-Fi', 12, C_TEAL, False);
  DrawCard(Canvas, RWaveBox, 18, TColorOf(8, 14, 28), TColorOf(34, 55, 92), False);
  cy := (RWaveBox.Top + RWaveBox.Bottom) div 2;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Width := 1;
  Canvas.Pen.Color := TColorOf(28, 46, 78);
  Canvas.MoveTo(RWaveBox.Left + 18, cy);
  Canvas.LineTo(RWaveBox.Right - 18, cy);
  n := Length(FPeaks);
  if n > 0 then
    begin
      Canvas.Pen.Width := 4;
      for i := 0 to n - 1 do
        begin
          x := RWaveBox.Left + 28 + Round(i * (RWaveBox.Right - RWaveBox.Left - 56) / Max(1, n - 1));
          peak := FPeaks[i];
          h := Round(peak * 72) + 3;
          Canvas.Pen.Color := BlendColor(C_CYAN, C_VIOLET, i / Max(1, n - 1));
          Canvas.MoveTo(x, cy - h);
          Canvas.LineTo(x, cy + h);
        end;
      Canvas.Pen.Width := 1;
      DrawTextAt(Canvas, RWaveBox.Left + 18, RWaveBox.Top + 14,
        FormatClock(FResult.DurationS), 12, C_MUTED);
    end
  else
    begin
      // subtle placeholder waveform
      Canvas.Pen.Width := 4;
      Canvas.Pen.Color := TColorOf(24, 44, 76);
      for i := 0 to 47 do
        begin
          x := RWaveBox.Left + 32 + i * 7;
          h := Round((0.14 + 0.28 * Abs(Sin(i * 0.63))) * 60);
          Canvas.MoveTo(x, cy - h);
          Canvas.LineTo(x, cy + h);
        end;
      Canvas.Pen.Width := 1;
      DrawTextAt(Canvas, RWaveBox.Left + 18, RWaveBox.Top + 14, 'Waiting for synthesis', 12, C_MUTED);
      labelText := 'Click Synthesize to preview the real waveform';
      DrawTextAt(Canvas, RWaveBox.Left + (RWaveBox.Right - RWaveBox.Left - TextWidthPx(Canvas, labelText)) div 2,
        RWaveBox.Bottom - 32, labelText, 12, TColorOf(90, 112, 148));
    end;
end;

procedure TTTSStudioForm.DrawStatsAndMeta;
var
  i: Integer;
  r: TRect;
  labels, values: array[0..2] of string;
  rows: array[0..3] of string;
  rowLabels: array[0..3] of string;
  y, valueW: Integer;
  valTxt: string;
begin
  if FHasResult then
    begin
      labels[0] := 'Duration';
      values[0] := FormatFloat('0.00', FResult.DurationS) + ' s';
      labels[1] := 'Sample Rate';
      values[1] := IntToStr(FResult.SampleRate) + ' Hz';
      labels[2] := 'RTF';
      values[2] := FormatFloat('0.00', FResult.Rtf);
    end
  else
    begin
      labels[0] := 'Duration';
      values[0] := '—';
      labels[1] := 'Sample Rate';
      values[1] := '—';
      labels[2] := 'RTF';
      values[2] := '—';
    end;
  for i := 0 to 2 do
    begin
      r := RStat[i];
      DrawCard(Canvas, r, 14, TColorOf(10, 18, 34), C_BORDER_SOFT, False);
      DrawTextAt(Canvas, r.Left + 14, r.Top + 14, labels[i], 12, C_MUTED);
      DrawTextAt(Canvas, r.Left + 14, r.Top + 50, Ellipsize(Canvas, values[i], r.Right - r.Left - 24),
        17, C_TEXT, True);
    end;
  DrawTextAt(Canvas, 828, 488, 'Current Synthesis', 13, C_TEXT, True);
  rowLabels[0] := 'Engine'; rowLabels[1] := 'Voice'; rowLabels[2] := 'File Size'; rowLabels[3] := 'Output File';
  if FHasResult then
    begin
      rows[0] := EngineTitles[FSelectedEngine] + '  /  ' + string(FResult.Engine.Text);
      rows[1] := CurrentVoiceLabel;
      rows[2] := FormatBytes(FResult.FileBytes);
      rows[3] := ExtractFileName(string(FResult.AudioPath.Text));
    end
  else
    begin
      rows[0] := 'Not synthesized yet';
      rows[1] := '—';
      rows[2] := '—';
      rows[3] := '—';
    end;
  y := 520;
  for i := 0 to 3 do
    begin
      DrawTextAt(Canvas, 828, y, rowLabels[i], 12, C_MUTED);
      valTxt := Ellipsize(Canvas, rows[i], 244);
      valueW := TextWidthPx(Canvas, valTxt);
      if i = 0 then
        DrawTextAt(Canvas, 1220 - valueW, y, valTxt, 12, C_TEAL, True)
      else
        DrawTextAt(Canvas, 1220 - valueW, y, valTxt, 12, C_TEXT);
      y := y + 30;
    end;
end;

procedure TTTSStudioForm.DoPaint(Sender: TObject);
var
  i, x: Integer;
  r: TRect;
  voiceText, statusText, speedText: string;
  statusColor: TColor;
  counter: string;
begin
  FillGradientV(Canvas, ClientRect, TColorOf(9, 14, 28), TColorOf(5, 9, 18));
  DrawHeader;

  // left composer card
  DrawCard(Canvas, RLeftPanel, 24, TColorOf(14, 21, 40), C_BORDER, True);
  DrawTextAt(Canvas, 60, 118, 'Script', 14, C_TEXT, True);
  counter := IntToStr(UTF8Length(FMemo.Text)) + ' / 2000';
  DrawTextAt(Canvas, 756 - TextWidthPx(Canvas, counter), 121, counter, 12, C_MUTED);
  FillRoundRect(Canvas, RMemoBox, 16, TColorOf(9, 15, 29), TColorOf(34, 56, 94), 1);

  // preset chips
  for i := 0 to 3 do
    begin
      r := RPreset[i];
      if i = FSelectedPreset then
        FillRoundRect(Canvas, r, 15, TColorOf(21, 48, 78), C_CYAN, 1)
      else
        FillRoundRect(Canvas, r, 15, TColorOf(12, 22, 40), C_BORDER_SOFT, 1);
      x := r.Left + (r.Right - r.Left - TextWidthPx(Canvas, PresetNames[i])) div 2;
      DrawTextAt(Canvas, x, r.Top + 7, PresetNames[i], 12,
        IfThen(i = FSelectedPreset, C_CYAN, TColorOf(176, 194, 222)));
    end;

  DrawEngineCards;

  // voice row
  DrawTextAt(Canvas, 60, 556, 'Voice', 13, C_TEXT, True);
  FillRoundRect(Canvas, RVoiceBtn, 14, TColorOf(12, 22, 40), C_BORDER, 1);
  voiceText := 'Voice: ' + CurrentVoiceLabel;
  DrawTextAt(Canvas, RVoiceBtn.Left + 14, RVoiceBtn.Top + 12,
    Ellipsize(Canvas, voiceText, RVoiceBtn.Right - RVoiceBtn.Left - 52), 12, C_TEXT);
  DrawTextAt(Canvas, RVoiceBtn.Right - 24, RVoiceBtn.Top + 10, '›', 16, C_CYAN, True);

  // speed slider
  DrawTextAt(Canvas, 438, 556, 'Speed', 13, C_TEXT, True);
  speedText := FormatFloat('0.00', FSpeed) + '×';
  DrawTextAt(Canvas, 756 - TextWidthPx(Canvas, speedText), 557, speedText, 12, C_TEAL, True);
  FillRoundRect(Canvas, MakeRect(RSpeedTrack.Left, 582, RSpeedTrack.Right, 594), 6,
    TColorOf(28, 44, 76), TColorOf(28, 44, 76));
  x := RSpeedTrack.Left + Round(((FSpeed - 0.5) / 1.5) * (RSpeedTrack.Right - RSpeedTrack.Left));
  if x > RSpeedTrack.Left then
    FillRoundRect(Canvas, MakeRect(RSpeedTrack.Left, 582, x, 594), 6, C_CYAN, C_CYAN);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_TEXT;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := C_CYAN;
  Canvas.Pen.Width := 2;
  Canvas.Ellipse(x - 9, 579, x + 9, 597);
  Canvas.Pen.Width := 1;

  // start button
  if FBusy then
    FillRoundRect(Canvas, RStartBtn, 18, TColorOf(35, 55, 86), TColorOf(61, 92, 132), 1)
  else if FHoverStart then
    FillRoundRect(Canvas, RStartBtn, 18, TColorOf(76, 207, 255), TColorOf(137, 227, 255), 1)
  else
    FillRoundRect(Canvas, RStartBtn, 18, TColorOf(56, 189, 248), TColorOf(125, 211, 252), 1);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TColorOf(8, 20, 36);
  Canvas.Pen.Style := psClear;
  Canvas.Polygon([MakePoint(RStartBtn.Left + 30, RStartBtn.Top + 19),
    MakePoint(RStartBtn.Left + 30, RStartBtn.Bottom - 19),
    MakePoint(RStartBtn.Left + 46, (RStartBtn.Top + RStartBtn.Bottom) div 2)]);
  Canvas.Pen.Style := psSolid;
  if FBusy then
    DrawTextAt(Canvas, RStartBtn.Left + 64, RStartBtn.Top + 14, 'Synthesizing...', 16, C_MUTED, True)
  else
    DrawTextAt(Canvas, RStartBtn.Left + 64, RStartBtn.Top + 14, 'Synthesize', 16, TColorOf(8, 20, 36), True);

  // play / folder small buttons
  FillRoundRect(Canvas, RPlayBtn, 16, TColorOf(14, 26, 46), C_BORDER, 1);
  if FHasResult then
    DrawTextAt(Canvas, RPlayBtn.Left + 50, RPlayBtn.Top + 15, '▶ Audition', 13, C_TEXT, True)
  else
    DrawTextAt(Canvas, RPlayBtn.Left + 50, RPlayBtn.Top + 15, '▶ Audition', 13, TColorOf(88, 104, 132), True);
  FillRoundRect(Canvas, RFolderBtn, 16, TColorOf(14, 26, 46), C_BORDER, 1);
  DrawTextAt(Canvas, RFolderBtn.Left + 48, RFolderBtn.Top + 15, 'Open Folder', 13, C_TEXT, True);

  // bottom status line
  r := MakeRect(RLeftPanel.Left + 28, RLeftPanel.Bottom - 38, RLeftPanel.Right - 28, RLeftPanel.Bottom - 12);
  Canvas.Brush.Style := bsSolid;
  if FStatusErr then statusColor := C_RED
  else if FStatusOk then statusColor := C_GREEN
  else statusColor := C_TEAL;
  Canvas.Pen.Style := psClear;
  Canvas.Brush.Color := statusColor;
  Canvas.Ellipse(r.Left, r.Top + 5, r.Left + 8, r.Top + 13);
  Canvas.Pen.Style := psSolid;
  statusText := Ellipsize(Canvas, FStatus, r.Right - r.Left - 22);
  DrawTextAt(Canvas, r.Left + 18, r.Top - 1, statusText, 12,
    IfThen(FStatusErr, TColorOf(255, 150, 140), IfThen(FStatusOk, TColorOf(156, 232, 188), C_MUTED)));

  // right results card
  DrawCard(Canvas, RRightPanel, 24, TColorOf(14, 21, 40), C_BORDER, True);
  DrawWaveform;
  DrawStatsAndMeta;

  // big play button
  if FHasResult then
    FillRoundRect(Canvas, RPlayBig, 18, TColorOf(45, 212, 191), TColorOf(56, 189, 248), 1)
  else
    FillRoundRect(Canvas, RPlayBig, 18, TColorOf(19, 40, 56), TColorOf(46, 90, 100), 1);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := IfThen(FHasResult, TColorOf(6, 24, 28), TColorOf(78, 104, 120));
  Canvas.Pen.Style := psClear;
  Canvas.Polygon([MakePoint(RPlayBig.Left + 24, RPlayBig.Top + 19),
    MakePoint(RPlayBig.Left + 24, RPlayBig.Bottom - 19),
    MakePoint(RPlayBig.Left + 40, (RPlayBig.Top + RPlayBig.Bottom) div 2)]);
  Canvas.Pen.Style := psSolid;
  DrawTextAt(Canvas, RPlayBig.Left + 58, RPlayBig.Top + 14,
    PickStr(FHasResult, 'Audition Voice', 'Waiting for synthesis'), 15,
    IfThen(FHasResult, TColorOf(6, 24, 28), TColorOf(110, 140, 160)), True);
  FillRoundRect(Canvas, RFolderRight, 16, TColorOf(14, 26, 46), C_BORDER, 1);
  DrawTextAt(Canvas, RFolderRight.Left + 24, RFolderRight.Top + 15, 'Open Folder', 13, C_TEXT, True);

end;

end.