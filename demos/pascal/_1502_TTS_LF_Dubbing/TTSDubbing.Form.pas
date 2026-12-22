unit TTSDubbing.Form;
{ ============================================================================
  _1502_TTS_LF_Dubbing - "Dubbing Studio - multi-role dubbing workspace"

  Shows the multi-engine, multi-voice workflow that application developers
  actually ship:
    * three editable dialogue cards (narrator / two characters)
    * one click synthesizes every line sequentially through TTTSClient
    * live progress, real per-line WAV previews and a proportional timeline
    * per-line audition + continuous "play all" through Windows winmm
    * --auto mode runs the whole episode, writes JSON/log and captures PNG
  ============================================================================ }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses
  Classes, SysUtils, Math, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  Windows, LazUTF8, Z.Core, Z.PascalStrings, TTS.Types, TTS.Client,
  TTS.Service.Manager, TTSDemo.Kit;

type
  TBatchLine = record
    RoleName: string;
    Engine: string;
    Voice: string;
    LineTxt: string;
  end;

  TBatchThread = class(TThread)
  public
    Endpoint: string;
    Lines: array of TBatchLine;
    Results: array of TTTSSynthResult;
    Errors: array of string;
    CurrentIndex: Integer;
    DoneCount: Integer;
    Done: Boolean;
    procedure Execute; override;
  end;

var
  GDemo2ExitCode: Integer = 1;

type
  TTTSDubbingForm = class(TForm)
  private
    FMemos: array[0..2] of TMemo;
    FTimer: TTimer;
    FWorker: TBatchThread;
    FMgr: TTTSServiceManager;
    FEndpoint: string;
    FServiceReady: Boolean;
    FServiceMsg: string;
    FInitDone: Boolean;
    FBusy: Boolean;
    FAuto: Boolean;
    FAutoPhase: Integer;
    FAutoTicks: Integer;
    FShotPath: string;
    FLog: string;
    FLineState: array[0..2] of Integer; // 0 pending 1 busy 2 ok 3 err
    FResults: array[0..2] of TTTSSynthResult;
    FErrors: array[0..2] of string;
    FPeaks: array[0..2] of TDoubleArray;
    FLineDur: array[0..2] of Double;
    FTotalDuration: Double;
    FAvgRtf: Double;
    FOkCount: Integer;
    FStatus: string;
    FStatusErr: Boolean;
    FStatusOk: Boolean;
    FPlaying: Boolean;
    FPlayAll: Boolean;
    FPlayIndex: Integer;
    FNextPlayTick: UInt64;
    RLeftPanel, RRightPanel: TRect;
    RCard: array[0..2] of TRect;
    RPlaySmall: array[0..2] of TRect;
    RStartBtn, RFolderBtn, RStatusBox: TRect;
    RTotalCard, RTimelineCard: TRect;
    RMiniRow: array[0..2] of TRect;
    RPlayAllBtn, RFolderRight: TRect;
    RCloseBtn, RMinBtn: TRect;
    procedure BuildUI;
    procedure InitService;
    procedure LoadScript;
    procedure SetStatus(const S: string; Kind: Integer);
    procedure StartBatch;
    procedure PollBatch;
    procedure FinishAuto;
    procedure SaveEvidence(const ShotDetail: string);
    procedure PlaySingle(Idx: Integer);
    procedure PlayAll;
    procedure StopPlayback;
    procedure TickPlayback;
    procedure UpdateSummary;
    procedure DoShow(Sender: TObject);
    procedure DoTimer(Sender: TObject);
    procedure DoPaint(Sender: TObject);
    procedure DoMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure DoMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure DoClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure DoDestroy(Sender: TObject);
    procedure DrawHeader;
    procedure DrawCards;
    procedure DrawRightPanel;
    function OutDir: string;
    function RoleColor(Idx: Integer): TColor;
    function RoleColorDark(Idx: Integer): TColor;
    function LineEngineLabel(Idx: Integer): string;
  public
    constructor Create(AOwner: TComponent); override;
  end;

implementation

const
  C_PANEL = TColor($002E1B16);
  C_PANEL2 = TColor($00231611);
  C_BORDER = TColor($005C405A);
  C_BORDER_SOFT = TColor($003C2B42);
  C_TEXT = TColor($00FFF8FB);
  C_MUTED = TColor($00C8A8B4);
  C_ORANGE = TColor($003E9CFF);
  C_ORANGE_D = TColor($002B4E7A);
  C_PINK = TColor($00D87CB8);
  C_PINK_D = TColor($0050285A);
  C_PURPLE = TColor($00F28BA7);
  C_PURPLE_D = TColor($00553272);
  C_GREEN = TColor($0078E08A);
  C_GREEN_D = TColor($001B4A36);
  C_TEAL = TColor($00C0D94A);
  C_RED = TColor($007A6CFF);

  RoleNames: array[0..2] of string = ('Narrator', 'Clara', 'Julian');
  RoleChars: array[0..2] of string = ('N', 'C', 'J');
  LineEngines: array[0..2] of string = ('kokoro', 'kokoro', 'melotts');
  LineVoices: array[0..2] of string = ('3', '10', 'ZH');
  LineEngineLabels: array[0..2] of string =
    ('Kokoro · Female A', 'Kokoro · Female B', 'MeloTTS · Chinese');
  LineTexts: array[0..2] of string = (
    'Night settled on the sill as an unsigned letter blew into the cafe.',
    'Is this letter... meant for me?',
    'Not so fast. First, listen to the rain outside.');
  EpisodeTitle = 'Letters at Midnight';

function PickStr(Cond: Boolean; const A, B: string): string;
begin
  if Cond then Result := A else Result := B;
end;

function PickColor(Cond: Boolean; A, B: TColor): TColor;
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

procedure TBatchThread.Execute;
var
  C: TTTSClient;
  i: Integer;
begin
  Done := False;
  CurrentIndex := 0;
  DoneCount := 0;
  SetLength(Results, Length(Lines));
  SetLength(Errors, Length(Lines));
  for i := 0 to High(Lines) do
    Errors[i] := '';
  C := TTTSClient.Create(Endpoint, TTS_SERVICE_APP_NAME);
  try
    try
      if not C.Connect then
        begin
          for i := 0 to High(Lines) do
            Errors[i] := 'connect failed: ' + string(C.LastError.Text);
          DoneCount := Length(Lines);
          Exit;
        end;
      try
        for i := 0 to High(Lines) do
          begin
            CurrentIndex := i;
            try
              Results[i] := C.Synthesize(TPascalString(Lines[i].LineTxt),
                Lines[i].Engine, Lines[i].Voice, 1.0, '');
              if not Results[i].Ok then
                Errors[i] := string(Results[i].ErrorCode.Text) + ': ' +
                  string(Results[i].ErrorMessage.Text);
            except
              on e: Exception do
                Errors[i] := 'exception: ' + e.Message;
            end;
            DoneCount := i + 1;
          end;
        C.Bye('dubbing demo', TTS_TIMEOUT_FAST_MS);
      finally
        C.Disconnect;
      end;
    except
      on e: Exception do
        begin
          for i := 0 to High(Lines) do
            if Errors[i] = '' then Errors[i] := 'thread: ' + e.Message;
        end;
    end;
  finally
    C.Free;
    Done := True;
  end;
end;

constructor TTTSDubbingForm.Create(AOwner: TComponent);
var
  i: Integer;
begin
  inherited Create(AOwner);
  BorderStyle := bsNone;
  Position := poScreenCenter;
  ClientWidth := 1280;
  ClientHeight := 840;
  Color := TColor($00120C0B);
  DoubleBuffered := True;
  KeyPreview := True;
  Caption := 'Dubbing Studio';
  FAuto := HasCmd('auto');
  FShotPath := CmdValue('shot', '');
  FEndpoint := CmdValue('endpoint', TTS_DEFAULT_ENDPOINT);
  FServiceReady := False;
  FServiceMsg := '';
  FInitDone := False;
  FBusy := False;
  FAutoPhase := 0;
  FAutoTicks := 0;
  FTotalDuration := 0;
  FAvgRtf := 0;
  FOkCount := 0;
  FStatus := 'Connecting to TTS-LF service...';
  FStatusErr := False;
  FStatusOk := False;
  FPlaying := False;
  FPlayAll := False;
  FPlayIndex := 0;
  FNextPlayTick := 0;
  FLog := '';
  for i := 0 to 2 do
    begin
      FLineState[i] := 0;
      FLineDur[i] := 0;
      FErrors[i] := '';
      FPeaks[i] := nil;
    end;
  BuildUI;
  LoadScript;
  OnPaint := @DoPaint;
  OnMouseDown := @DoMouseDown;
  OnMouseMove := @DoMouseMove;
  OnShow := @DoShow;
  OnClose := @DoClose;
  OnDestroy := @DoDestroy;
end;

procedure TTTSDubbingForm.BuildUI;
var
  i: Integer;
begin
  RLeftPanel := MakeRect(32, 96, 784, 820);
  RRightPanel := MakeRect(804, 96, 1248, 820);
  RCard[0] := MakeRect(56, 158, 760, 296);
  RCard[1] := MakeRect(56, 308, 760, 446);
  RCard[2] := MakeRect(56, 458, 760, 596);
  for i := 0 to 2 do
    RPlaySmall[i] := MakeRect(RCard[i].Right - 62, RCard[i].Top + 82,
      RCard[i].Right - 20, RCard[i].Top + 124);
  RStartBtn := MakeRect(56, 638, 412, 696);
  RFolderBtn := MakeRect(428, 638, 760, 696);
  RStatusBox := MakeRect(56, 710, 760, 780);
  RTotalCard := MakeRect(828, 152, 1224, 246);
  RTimelineCard := MakeRect(828, 260, 1224, 404);
  RMiniRow[0] := MakeRect(828, 442, 1224, 510);
  RMiniRow[1] := MakeRect(828, 520, 1224, 588);
  RMiniRow[2] := MakeRect(828, 598, 1224, 666);
  RPlayAllBtn := MakeRect(828, 706, 1032, 764);
  RFolderRight := MakeRect(1048, 706, 1224, 764);
  RCloseBtn := MakeRect(1224, 20, 1256, 52);
  RMinBtn := MakeRect(1186, 20, 1218, 52);

  for i := 0 to 2 do
    begin
      FMemos[i] := TMemo.Create(Self);
      FMemos[i].Parent := Self;
      FMemos[i].BoundsRect := MakeRect(RCard[i].Left + 86, RCard[i].Top + 44,
        RCard[i].Right - 86, RCard[i].Top + 102);
      FMemos[i].BorderStyle := bsNone;
      FMemos[i].Color := TColor($00120C0B);
      FMemos[i].Font.Name := 'Microsoft YaHei UI';
      FMemos[i].Font.Size := 13;
      FMemos[i].Font.Color := C_TEXT;
      FMemos[i].WordWrap := True;
      FMemos[i].ScrollBars := ssNone;
      FMemos[i].WantReturns := True;
      FMemos[i].WantTabs := False;
    end;

  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 120;
  FTimer.OnTimer := @DoTimer;
end;

procedure TTTSDubbingForm.LoadScript;
var
  i: Integer;
begin
  for i := 0 to 2 do
    begin
      FMemos[i].Text := LineTexts[i];
      FMemos[i].SelStart := Length(FMemos[i].Text);
      FMemos[i].SelLength := 0;
    end;
end;

procedure TTTSDubbingForm.SetStatus(const S: string; Kind: Integer);
begin
  FStatus := S;
  FStatusOk := Kind = 2;
  FStatusErr := Kind = 3;
  Invalidate;
end;

function TTTSDubbingForm.OutDir: string;
begin
  Result := TTSExeDir;
  if (FLineState[0] = 2) and (FResults[0].AudioPath.Text <> '') then
    Result := ExtractFileDir(string(FResults[0].AudioPath.Text));
end;

function TTTSDubbingForm.RoleColor(Idx: Integer): TColor;
begin
  case Idx of
    0: Result := C_ORANGE;
    1: Result := C_PINK;
  else
    Result := C_PURPLE;
  end;
end;

function TTTSDubbingForm.RoleColorDark(Idx: Integer): TColor;
begin
  case Idx of
    0: Result := C_ORANGE_D;
    1: Result := C_PINK_D;
  else
    Result := C_PURPLE_D;
  end;
end;

function TTTSDubbingForm.LineEngineLabel(Idx: Integer): string;
begin
  Result := LineEngineLabels[Idx];
end;

procedure TTTSDubbingForm.InitService;
var
  cfg: TTTSServiceConfig;
  pm: TPascalString;
  C: TTTSClient;
  info: TTTSServiceInfo;
begin
  try
    cfg := TTSDefaultServiceConfig(TTSExeDir, FEndpoint, '');
    FMgr := TTTSServiceManager.Create(cfg);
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
        info := C.Health;
        if not info.Ok then info := C.Info;
        if not info.Ok then
          begin
            FServiceMsg := string(info.ErrorCode.Text) + ': ' + string(info.ErrorMessage.Text);
            SetStatus('Service did not respond: ' + FServiceMsg, 3);
            Exit;
          end;
        AppendLogLine(FLog, Format('service version=%s engines=%d default=%s',
          [string(info.Version.Text), info.EnginesTotal, string(info.DefaultEngine.Text)]));
        C.Bye('dubbing init', TTS_TIMEOUT_FAST_MS);
        FServiceReady := True;
        SetStatus('Ready · 3 roles waiting. Click Synthesize All to build the timeline.', 0);
      finally
        C.Disconnect;
      end;
    finally
      C.Free;
    end;
  except
    on e: Exception do
      begin
        FServiceMsg := 'service: ' + e.Message;
        SetStatus('Service init failed: ' + FServiceMsg, 3);
        AppendLogLine(FLog, 'service init error: ' + FServiceMsg);
      end;
  end;
end;

procedure TTTSDubbingForm.StartBatch;
var
  i: Integer;
  txt: string;
begin
  if FBusy then Exit;
  if not FServiceReady then
    begin
      SetStatus('Service offline: ' + FServiceMsg, 3);
      Exit;
    end;
  StopPlayback;
  FBusy := True;
  FOkCount := 0;
  FTotalDuration := 0;
  FAvgRtf := 0;
  FStatusErr := False;
  FStatusOk := False;
  FStatus := 'Preparing 3 dialogue lines...';
  for i := 0 to 2 do
    begin
      FLineState[i] := 0;
      FErrors[i] := '';
      FLineDur[i] := 0;
      FPeaks[i] := nil;
      FMemos[i].ReadOnly := True;
    end;
  FWorker := TBatchThread.Create(True);
  FWorker.Endpoint := FEndpoint;
  SetLength(FWorker.Lines, 3);
  for i := 0 to 2 do
    begin
      txt := Trim(FMemos[i].Text);
      if txt = '' then txt := LineTexts[i];
      FWorker.Lines[i].RoleName := RoleNames[i];
      FWorker.Lines[i].Engine := LineEngines[i];
      FWorker.Lines[i].Voice := LineVoices[i];
      FWorker.Lines[i].LineTxt := txt;
      AppendLogLine(FLog, Format('queued segment %d role=%s engine=%s voice=%s chars=%d',
        [i + 1, RoleNames[i], LineEngines[i], LineVoices[i], UTF8Length(txt)]));
    end;
  FWorker.FreeOnTerminate := False;
  FWorker.Start;
  FTimer.Enabled := True;
  Invalidate;
end;

procedure TTTSDubbingForm.UpdateSummary;
var
  i: Integer;
  sumRtf: Double;
begin
  FOkCount := 0;
  FTotalDuration := 0;
  sumRtf := 0;
  for i := 0 to 2 do
    if FLineState[i] = 2 then
      begin
        Inc(FOkCount);
        FTotalDuration := FTotalDuration + FLineDur[i];
        sumRtf := sumRtf + FResults[i].Rtf;
      end;
  if FOkCount > 0 then
    FAvgRtf := sumRtf / FOkCount
  else
    FAvgRtf := 0;
end;

procedure TTTSDubbingForm.PollBatch;
var
  i: Integer;
  tmp: TDoubleArray;
  d: Double;
  okCount: Integer;
begin
  if (FWorker = nil) or (not FWorker.Done) then Exit;
  okCount := 0;
  for i := 0 to 2 do
    begin
      FResults[i] := FWorker.Results[i];
      FErrors[i] := FWorker.Errors[i];
      if FResults[i].Ok then
        begin
          FLineState[i] := 2;
          Inc(okCount);
          FLineDur[i] := FResults[i].DurationS;
          if ReadWavPeaks(string(FResults[i].AudioPath.Text), 32, tmp, d) then
            FPeaks[i] := tmp
          else
            FPeaks[i] := nil;
          AppendLogLine(FLog, Format('segment %d ok role=%s engine=%s audio=%s duration=%.3f sample_rate=%d synth=%.3f rtf=%.3f bytes=%d',
            [i + 1, RoleNames[i], string(FResults[i].Engine.Text), string(FResults[i].AudioPath.Text),
             FResults[i].DurationS, FResults[i].SampleRate, FResults[i].SynthS, FResults[i].Rtf,
             FResults[i].FileBytes]));
        end
      else
        begin
          FLineState[i] := 3;
          if FErrors[i] = '' then FErrors[i] := 'unknown error';
          AppendLogLine(FLog, Format('segment %d FAILED role=%s error=%s',
            [i + 1, RoleNames[i], FErrors[i]]));
        end;
      FMemos[i].ReadOnly := False;
    end;
  FreeAndNil(FWorker);
  FBusy := False;
  UpdateSummary;
  if okCount = 3 then
    begin
      FStatusOk := True;
      FStatusErr := False;
      SetStatus(Format('Episode complete · 3 / 3 lines · %.2f s total · avg RTF %.2f',
        [FTotalDuration, FAvgRtf]), 2);
    end
  else
    SetStatus(Format('Finished · %d / 3 lines succeeded. Check failed role settings.', [okCount]), 3);
  Invalidate;
end;

procedure TTTSDubbingForm.PlaySingle(Idx: Integer);
begin
  if (Idx < 0) or (Idx > 2) or (FLineState[Idx] <> 2) then
    begin
      SetStatus('No rendered line available for this role yet', 3);
      Exit;
    end;
  StopWav;
  FPlayAll := False;
  FPlayIndex := Idx;
  FPlaying := PlayWav(string(FResults[Idx].AudioPath.Text));
  if FPlaying then
    begin
      FNextPlayTick := GetTickCount64 + UInt64(Round(FLineDur[Idx] * 1000)) + 300;
      FTimer.Enabled := True;
      SetStatus('Auditioning: ' + RoleNames[Idx] + ' · ' + FormatFloat('0.00', FLineDur[Idx]) + ' s', 2);
      AppendLogLine(FLog, 'play single ' + RoleNames[Idx] + ' ' + string(FResults[Idx].AudioPath.Text));
    end
  else
    SetStatus('WAV playback is unavailable in this environment', 3);
  Invalidate;
end;

procedure TTTSDubbingForm.PlayAll;
var
  i, first: Integer;
begin
  StopWav;
  first := -1;
  for i := 0 to 2 do
    if (first < 0) and (FLineState[i] = 2) then first := i;
  if first < 0 then
    begin
      SetStatus('Click Synthesize All to generate the three lines first', 3);
      Exit;
    end;
  FPlayAll := True;
  FPlayIndex := first;
  FPlaying := PlayWav(string(FResults[first].AudioPath.Text));
  if FPlaying then
    begin
      FNextPlayTick := GetTickCount64 + UInt64(Round(FLineDur[first] * 1000)) + 320;
      FTimer.Enabled := True;
      SetStatus('Playing the full episode...', 2);
      AppendLogLine(FLog, 'play all started at ' + RoleNames[first]);
    end
  else
    SetStatus('WAV playback is unavailable in this environment', 3);
  Invalidate;
end;

procedure TTTSDubbingForm.StopPlayback;
begin
  if FPlaying then StopWav;
  FPlaying := False;
  FPlayAll := False;
  if not FAuto and (not FBusy) then
    FTimer.Enabled := False;
  Invalidate;
end;

procedure TTTSDubbingForm.TickPlayback;
var
  nxt: Integer;
begin
  if (not FPlaying) or (GetTickCount64 < FNextPlayTick) then Exit;
  if not FPlayAll then
    begin
      FPlaying := False;
      if not FAuto and (not FBusy) then FTimer.Enabled := False;
      SetStatus('Audition finished · replay or re-render', 0);
      Invalidate;
      Exit;
    end;
  nxt := FPlayIndex + 1;
  while (nxt < 3) and (FLineState[nxt] <> 2) do Inc(nxt);
  if nxt >= 3 then
    begin
      FPlaying := False;
      FPlayAll := False;
      if not FAuto and (not FBusy) then FTimer.Enabled := False;
      SetStatus('Episode playback complete · 3 lines · Open Folder available', 2);
      Invalidate;
      Exit;
    end;
  FPlayIndex := nxt;
  FPlaying := PlayWav(string(FResults[nxt].AudioPath.Text));
  if not FPlaying then
    begin
      FPlaying := False;
      FPlayAll := False;
      if not FAuto and (not FBusy) then FTimer.Enabled := False;
      SetStatus('Failed to play line ' + IntToStr(nxt + 1), 3);
      Invalidate;
      Exit;
    end;
  FNextPlayTick := GetTickCount64 + UInt64(Round(FLineDur[nxt] * 1000)) + 320;
  Invalidate;
end;

procedure TTTSDubbingForm.DoShow(Sender: TObject);
begin
  if not FInitDone then
    FTimer.Enabled := True;
end;

procedure TTTSDubbingForm.DoTimer(Sender: TObject);
var
  cur: Integer;
begin
  if not FInitDone then
    begin
      FInitDone := True;
      InitService;
      FAutoTicks := 0;
      if not FAuto then
        begin
          if (not FBusy) and (not FPlaying) then FTimer.Enabled := False;
          Invalidate;
          Exit;
        end;
    end;

  if FWorker <> nil then
    begin
      if not FWorker.Done then
        begin
          cur := FWorker.CurrentIndex;
          if (cur >= 0) and (cur <= 2) then
            begin
              FLineState[cur] := 1;
              FStatus := Format('Rendering line %d / 3 · %s · %s',
                [cur + 1, RoleNames[cur], LineEngineLabels[cur]]);
              FStatusErr := False;
              FStatusOk := False;
            end;
          Invalidate;
          Exit;
        end;
      PollBatch;
    end;

  TickPlayback;

  if FAutoPhase = 3 then
    begin
      FTimer.Enabled := False;
      Close;
      Exit;
    end;

  if not FAuto then
    begin
      if (not FBusy) and (not FPlaying) then FTimer.Enabled := False;
      Exit;
    end;

  if FBusy then Exit;
  Inc(FAutoTicks);
  if FAutoPhase = 0 then
    begin
      if FAutoTicks >= 8 then
        begin
          FAutoTicks := 0;
          FAutoPhase := 1;
          StartBatch;
        end;
    end
  else if FAutoPhase = 1 then
    begin
      if FOkCount = 3 then
        begin
          FAutoPhase := 2;
          FAutoTicks := 0;
        end
      else
        begin
          FAutoPhase := 2;
          FAutoTicks := 0;
        end;
    end
  else if FAutoPhase = 2 then
    begin
      if FAutoTicks >= 10 then
        FinishAuto;
    end;
end;

procedure TTTSDubbingForm.FinishAuto;
var
  shot, detail: string;
begin
  FTimer.Enabled := False;
  shot := FShotPath;
  if shot = '' then shot := TTSSideFile('_screen.png');
  try
    if TTSCaptureForm(Self, shot, detail) then
      AppendLogLine(FLog, 'shot ok: ' + shot + ' (' + detail + ')')
    else
      AppendLogLine(FLog, 'shot failed: ' + shot + ' (' + detail + ')');
  except
    on e: Exception do
      AppendLogLine(FLog, 'shot exception: ' + e.Message);
  end;
  SaveEvidence(detail);
  if FOkCount = 3 then GDemo2ExitCode := 0 else GDemo2ExitCode := 1;
  FAutoPhase := 3;
  FAutoTicks := 0;
  FTimer.Enabled := True;
end;

procedure TTTSDubbingForm.SaveEvidence(const ShotDetail: string);
var
  i: Integer;
  js, seg: string;
  ok: Boolean;
begin
  ok := FOkCount = 3;
  js := '{' + #13#10;
  js := js + '  "demo": "_1502_TTS_LF_Dubbing",' + #13#10;
  js := js + '  "time": "' + JsonEscape(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '",' + #13#10;
  js := js + '  "ok": ' + BoolWord(ok) + ',' + #13#10;
  js := js + '  "endpoint": "' + JsonEscape(FEndpoint) + '",' + #13#10;
  js := js + '  "episode": "' + JsonEscape(EpisodeTitle) + '",' + #13#10;
  js := js + '  "segment_count": 3,' + #13#10;
  js := js + '  "ok_count": ' + IntToStr(FOkCount) + ',' + #13#10;
  js := js + '  "total_duration_s": ' + FormatFloat('0.000', FTotalDuration) + ',' + #13#10;
  js := js + '  "avg_rtf": ' + FormatFloat('0.000', FAvgRtf) + ',' + #13#10;
  js := js + '  "shot_detail": "' + JsonEscape(ShotDetail) + '",' + #13#10;
  js := js + '  "service_ready": ' + BoolWord(FServiceReady) + ',' + #13#10;
  js := js + '  "status": "' + JsonEscape(FStatus) + '",' + #13#10;
  js := js + '  "segments": [' + #13#10;
  for i := 0 to 2 do
    begin
      seg := '    {' + #13#10;
      seg := seg + '      "index": ' + IntToStr(i + 1) + ',' + #13#10;
      seg := seg + '      "role": "' + JsonEscape(RoleNames[i]) + '",' + #13#10;
      seg := seg + '      "engine": "' + JsonEscape(LineEngines[i]) + '",' + #13#10;
      seg := seg + '      "voice": "' + JsonEscape(LineVoices[i]) + '",' + #13#10;
      seg := seg + '      "text": "' + JsonEscape(Trim(FMemos[i].Text)) + '",' + #13#10;
      seg := seg + '      "ok": ' + BoolWord(FLineState[i] = 2) + ',' + #13#10;
      seg := seg + '      "error": "' + JsonEscape(FErrors[i]) + '",' + #13#10;
      if FLineState[i] = 2 then
        begin
          seg := seg + '      "audio_path": "' + JsonEscape(string(FResults[i].AudioPath.Text)) + '",' + #13#10;
          seg := seg + '      "duration_s": ' + FormatFloat('0.000', FResults[i].DurationS) + ',' + #13#10;
          seg := seg + '      "sample_rate": ' + IntToStr(FResults[i].SampleRate) + ',' + #13#10;
          seg := seg + '      "synth_s": ' + FormatFloat('0.000', FResults[i].SynthS) + ',' + #13#10;
          seg := seg + '      "rtf": ' + FormatFloat('0.000', FResults[i].Rtf) + ',' + #13#10;
          seg := seg + '      "file_bytes": ' + IntToStr(FResults[i].FileBytes) + ',' + #13#10;
          seg := seg + '      "waveform_peak_count": ' + IntToStr(Length(FPeaks[i])) + #13#10;
        end
      else
        begin
          seg := seg + '      "audio_path": "",' + #13#10;
          seg := seg + '      "duration_s": 0,' + #13#10;
          seg := seg + '      "sample_rate": 0,' + #13#10;
          seg := seg + '      "synth_s": 0,' + #13#10;
          seg := seg + '      "rtf": 0,' + #13#10;
          seg := seg + '      "file_bytes": 0,' + #13#10;
          seg := seg + '      "waveform_peak_count": 0' + #13#10;
        end;
      seg := seg + '    }';
      if i < 2 then seg := seg + ',';
      js := js + seg + #13#10;
    end;
  js := js + '  ]' + #13#10 + '}' + #13#10;
  WriteFileTextUtf8(TTSSideFile('_result.json'), js);
  WriteFileTextUtf8(TTSSideFile('_run.log'), FLog);
end;

procedure TTTSDubbingForm.DoClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  FPlaying := False;
  StopWav;
  FTimer.Enabled := False;
  if not FAuto then GDemo2ExitCode := 0;
  if FWorker <> nil then
    begin
      FWorker.WaitFor;
      FreeAndNil(FWorker);
    end;
  if FMgr <> nil then
    begin
      DisposeObject(FMgr);
      FMgr := nil;
    end;
end;

procedure TTTSDubbingForm.DoDestroy(Sender: TObject);
begin
  if FWorker <> nil then
    begin
      FWorker.WaitFor;
      FreeAndNil(FWorker);
    end;
  if (not FAuto) and (FLog <> '') then
    WriteFileTextUtf8(TTSSideFile('_run.log'), FLog);
end;

procedure TTTSDubbingForm.DoMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  i: Integer;
begin
  if Button <> mbLeft then Exit;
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
  if (Y < 90) then
    begin
      ReleaseCapture;
      SendMessage(Handle, WM_NCLBUTTONDOWN, HTCAPTION, 0);
      Exit;
    end;
  for i := 0 to 2 do
    if RectHas(RPlaySmall[i], X, Y) then
      begin
        PlaySingle(i);
        Exit;
      end;
  for i := 0 to 2 do
    if RectHas(RMiniRow[i], X, Y) then
      begin
        PlaySingle(i);
        Exit;
      end;
  if RectHas(RStartBtn, X, Y) then
    begin
      StartBatch;
      Exit;
    end;
  if RectHas(RFolderBtn, X, Y) or RectHas(RFolderRight, X, Y) then
    begin
      if not OpenFolder(OutDir) then
        SetStatus('Cannot open output folder: ' + OutDir, 3);
      Exit;
    end;
  if RectHas(RPlayAllBtn, X, Y) then
    begin
      PlayAll;
      Exit;
    end;
  if RectHas(RTimelineCard, X, Y) then
    begin
      if FTotalDuration > 0 then
        begin
          for i := 0 to 2 do
            if FLineState[i] = 2 then
              begin
                PlaySingle(i);
                Exit;
              end;
        end;
    end;
end;

procedure TTTSDubbingForm.DoMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  i: Integer;
  clickable: Boolean;
begin
  clickable := RectHas(RCloseBtn, X, Y) or RectHas(RMinBtn, X, Y) or
    RectHas(RStartBtn, X, Y) or RectHas(RFolderBtn, X, Y) or
    RectHas(RPlayAllBtn, X, Y) or RectHas(RFolderRight, X, Y);
  for i := 0 to 2 do
    if RectHas(RPlaySmall[i], X, Y) or RectHas(RMiniRow[i], X, Y) then
      clickable := True;
  if clickable then Cursor := crHandPoint else Cursor := crDefault;
end;

procedure TTTSDubbingForm.DrawHeader;
var
  r: TRect;
  i, x: Integer;
begin
  FillGradientV(Canvas, MakeRect(0, 0, ClientWidth, 150), TColor($00231836), TColor($000D0918));
  for x := 850 to 1230 do
    if x mod 30 = 0 then
      for i := 104 to 800 do
        if i mod 30 = 0 then
          Canvas.Pixels[x, i] := TColor($002C1D3E);
  // logo
  r := MakeRect(36, 20, 88, 72);
  FillRoundRect(Canvas, r, 16, TColor($00442A56), C_PINK, 1);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_ORANGE;
  Canvas.Pen.Style := psClear;
  Canvas.RoundRect(54, 31, 70, 53, 10, 10);
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := TColor($00FFF0F5);
  Canvas.Pen.Width := 2;
  Canvas.Arc(50, 40, 74, 62, 0, 180);
  Canvas.MoveTo(62, 60);
  Canvas.LineTo(62, 66);
  Canvas.MoveTo(55, 66);
  Canvas.LineTo(69, 66);
  Canvas.Pen.Width := 1;
  DrawTextAt(Canvas, 104, 16, 'Dubbing Studio', 24, C_TEXT, True);
  DrawTextAt(Canvas, 106, 52, 'Multi-role dialogue · per-line synthesis · live timeline · LingoFuse × Pascal', 12, C_MUTED);
  // status pill
  r := MakeRect(872, 26, 1124, 66);
  FillRoundRect(Canvas, r, 20, TColor($0025161C), TColor($0055302A), 1);
  Canvas.Brush.Style := bsSolid;
  if FServiceReady then Canvas.Brush.Color := C_GREEN else Canvas.Brush.Color := C_RED;
  Canvas.Pen.Style := psClear;
  Canvas.Ellipse(892, 42, 902, 52);
  Canvas.Pen.Style := psSolid;
  if FServiceReady then
    DrawTextAt(Canvas, 912, 36, 'Online · 3 roles · 2 engines', 12, TColor($00A8E6BC))
  else
    DrawTextAt(Canvas, 912, 36, 'Offline · click for status', 12, C_RED);
  // window buttons
  FillRoundRect(Canvas, RCloseBtn, 16, TColor($00402032), TColor($008A305C), 1);
  DrawTextAt(Canvas, RCloseBtn.Left + 9, RCloseBtn.Top + 5, '×', 15, C_TEXT, True);
  FillRoundRect(Canvas, RMinBtn, 16, TColor($00281A2E), TColor($00583A56), 1);
  DrawTextAt(Canvas, RMinBtn.Left + 9, RMinBtn.Top + 10, '—', 13, C_MUTED, True);
end;

procedure TTTSDubbingForm.DrawCards;
var
  i, k, x, y, w, h, cx, cy, tx: Integer;
  r, r2: TRect;
  col, dark: TColor;
  roleW, badgeW: Integer;
  roleS, badgeS, statusS, playTxt: string;
  peak: Double;
  cyc: Integer;
begin
  DrawTextAt(Canvas, 56, 116, 'Episode Script', 16, C_TEXT, True);
  DrawTextAt(Canvas, 56 + TextWidthPx(Canvas, 'Episode Script') + 18, 117, EpisodeTitle, 14, C_ORANGE, True);
  DrawTextAt(Canvas, 760 - TextWidthPx(Canvas, '3 lines · 3 roles'), 119, '3 lines · 3 roles', 12, C_MUTED);

  for i := 0 to 2 do
    begin
      r := RCard[i];
      col := RoleColor(i);
      dark := RoleColorDark(i);
      if FLineState[i] = 1 then
        DrawCard(Canvas, r, 18, TColor($00251B30), col, True)
      else if FLineState[i] = 2 then
        DrawCard(Canvas, r, 18, TColor($002B1D28), BlendColor(C_BORDER, col, 0.55), True)
      else
        DrawCard(Canvas, r, 18, TColor($00231722), C_BORDER, True);

      // avatar
      cx := r.Left + 42;
      cy := r.Top + 46;
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := dark;
      Canvas.Pen.Style := psSolid;
      Canvas.Pen.Color := col;
      Canvas.Pen.Width := 2;
      Canvas.Ellipse(cx - 24, cy - 24, cx + 24, cy + 24);
      Canvas.Pen.Width := 1;
      DrawTextAt(Canvas, cx - TextWidthPx(Canvas, RoleChars[i]) div 2, cy - 13, RoleChars[i], 18, col, True);

      // role name + engine pill
      DrawTextAt(Canvas, r.Left + 84, r.Top + 14, RoleNames[i], 15, C_TEXT, True);
      Canvas.Font.Name := 'Microsoft YaHei UI';
      Canvas.Font.Size := 15;
      Canvas.Font.Style := [fsBold];
      roleW := TextWidthPx(Canvas, RoleNames[i]);
      badgeS := LineEngineLabels[i];
      Canvas.Font.Size := 12;
      badgeW := TextWidthPx(Canvas, badgeS) + 20;
      r2 := MakeRect(r.Left + 84 + roleW + 12, r.Top + 14, r.Left + 84 + roleW + 12 + badgeW, r.Top + 36);
      FillRoundRect(Canvas, r2, 11, dark, BlendColor(C_BORDER, col, 0.4), 1);
      DrawTextAt(Canvas, r2.Left + 10, r2.Top + 4, badgeS, 12, col, True);

      // right status chip
      if FLineState[i] = 0 then
        begin
          statusS := 'Queued';
          y := r.Top + 18;
        end
      else if FLineState[i] = 1 then
        begin
          statusS := 'Rendering...';
          y := r.Top + 18;
        end
      else if FLineState[i] = 2 then
        begin
          statusS := FormatFloat('0.00', FLineDur[i]) + ' s';
          y := r.Top + 18;
        end
      else
        begin
          statusS := 'Failed';
          y := r.Top + 18;
        end;
      DrawTextAt(Canvas, r.Right - 20 - TextWidthPx(Canvas, statusS), y, statusS, 12,
        PickColor(FLineState[i] = 2, col, PickColor(FLineState[i] = 3, C_RED, C_MUTED)), True);

      // memo backdrop (the native memo sits inside)
      r2 := MakeRect(r.Left + 78, r.Top + 38, r.Right - 78, r.Top + 108);
      FillRoundRect(Canvas, r2, 12, TColor($00110B18), BlendColor(C_BORDER_SOFT, col, 0.15), 1);

      // mini waveform line under the memo
      if (FLineState[i] = 2) and (Length(FPeaks[i]) > 0) then
        begin
          Canvas.Pen.Style := psSolid;
          Canvas.Pen.Width := 2;
          for k := 0 to High(FPeaks[i]) do
            begin
              x := r.Left + 88 + Round(k * (r.Right - r.Left - 176) / Max(1, High(FPeaks[i])));
              peak := FPeaks[i][k];
              h := Round(peak * 10) + 1;
              y := r.Top + 120;
              Canvas.Pen.Color := col;
              Canvas.MoveTo(x, y - h);
              Canvas.LineTo(x, y + h);
            end;
          Canvas.Pen.Width := 1;
        end
      else if FLineState[i] = 1 then
        begin
          // animated-looking progress dots
          cyc := (GetTickCount64 div 180) mod 4;
          for k := 0 to 3 do
            begin
              x := r.Left + 96 + k * 14;
              if k = cyc then
                DrawTextAt(Canvas, x, r.Top + 109, '●', 12, col, True)
              else
                DrawTextAt(Canvas, x, r.Top + 109, '●', 12, TColor($00543A52), True);
            end;
        end
      else
        begin
          Canvas.Pen.Style := psSolid;
          Canvas.Pen.Color := TColor($003A2A3E);
          Canvas.Pen.Width := 2;
          for k := 0 to 31 do
            begin
              x := r.Left + 90 + k * 15;
              h := 1 + (k mod 3);
              y := r.Top + 120;
              Canvas.MoveTo(x, y - h);
              Canvas.LineTo(x, y + h);
            end;
          Canvas.Pen.Width := 1;
        end;

      // play button
      r2 := RPlaySmall[i];
      if FLineState[i] = 2 then
        FillRoundRect(Canvas, r2, 14, dark, col, 1)
      else
        FillRoundRect(Canvas, r2, 14, TColor($001D1424), C_BORDER_SOFT, 1);
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := PickColor(FLineState[i] = 2, col, TColor($006A5068));
      Canvas.Pen.Style := psClear;
      Canvas.Polygon([MakePoint(r2.Left + 15, r2.Top + 12),
        MakePoint(r2.Left + 15, r2.Bottom - 12),
        MakePoint(r2.Left + 29, (r2.Top + r2.Bottom) div 2)]);
      Canvas.Pen.Style := psSolid;
    end;
end;

procedure TTTSDubbingForm.DrawRightPanel;
var
  r, br, sr: TRect;
  i, x, y, w, barX, barW, playX: Integer;
  dur, total: Double;
  col: TColor;
  s, metaS: string;
  peak: Double;
  k, h: Integer;
begin
  DrawTextAt(Canvas, 828, 116, 'Episode Timeline', 17, C_TEXT, True);
  r := MakeRect(1092, 120, 1224, 144);
  FillRoundRect(Canvas, r, 12, TColor($00281A24), TColor($005A3244), 1);
  DrawTextAt(Canvas, r.Left + 10, r.Top + 4, 'WAV · Multi-role', 12, C_ORANGE, True);

  // total card
  DrawCard(Canvas, RTotalCard, 18, TColor($00241826), C_BORDER, True);
  DrawTextAt(Canvas, RTotalCard.Left + 18, RTotalCard.Top + 12, 'Total Runtime', 12, C_MUTED);
  DrawTextAt(Canvas, RTotalCard.Left + 18, RTotalCard.Top + 36, FormatClock(FTotalDuration), 26, C_ORANGE, True);
  metaS := '3 lines · Avg RTF ' + FormatFloat('0.00', FAvgRtf);
  DrawTextAt(Canvas, RTotalCard.Left + 156, RTotalCard.Top + 60, metaS, 12, C_MUTED);
  s := IntToStr(FOkCount) + ' / 3 done';
  w := TextWidthPx(Canvas, s) + 20;
  br := MakeRect(RTotalCard.Right - w - 16, RTotalCard.Top + 16, RTotalCard.Right - 16, RTotalCard.Top + 42);
  FillRoundRect(Canvas, br, 13, C_GREEN_D, TColor($003B8A5C), 1);
  DrawTextAt(Canvas, br.Left + 10, br.Top + 5, s, 12, C_GREEN, True);

  // timeline card
  DrawCard(Canvas, RTimelineCard, 18, TColor($00241826), C_BORDER, True);
  DrawTextAt(Canvas, RTimelineCard.Left + 16, RTimelineCard.Top + 12, 'Dialogue Timeline', 13, C_TEXT, True);

  barX := RTimelineCard.Left + 20;
  barW := RTimelineCard.Right - RTimelineCard.Left - 40;
  y := RTimelineCard.Top + 52;
  if FTotalDuration <= 0 then
    begin
      // placeholder equal-width tracks
      for i := 0 to 2 do
        begin
          w := (barW - 8) div 3;
          sr := MakeRect(barX + i * (w + 4), y, barX + i * (w + 4) + w, y + 44);
          FillRoundRect(Canvas, sr, 12, RoleColorDark(i), BlendColor(C_BORDER, RoleColor(i), 0.35), 1);
          DrawTextAt(Canvas, sr.Left + 12, sr.Top + 12, RoleChars[i] + '  ' + RoleNames[i], 12, RoleColor(i), True);
        end;
    end
  else
    begin
      x := barX;
      for i := 0 to 2 do
        begin
          if FLineState[i] = 2 then
            dur := FLineDur[i] + 0.25
          else
            dur := 0;
          total := FTotalDuration + 0.75;
          if total <= 0 then w := 0 else w := Round(barW * dur / total);
          if w > 0 then
            begin
              sr := MakeRect(x, y, x + w, y + 44);
              FillRoundRect(Canvas, sr, 12, RoleColorDark(i), RoleColor(i), 1);
              if w >= 120 then
                s := RoleNames[i] + ' ' + FormatFloat('0.0', FLineDur[i]) + 's'
              else if w >= 68 then
                s := RoleChars[i] + ' ' + FormatFloat('0.0', FLineDur[i]) + 's'
              else
                s := RoleChars[i];
              DrawTextAt(Canvas, sr.Left + 10, sr.Top + 12,
                Ellipsize(Canvas, s, w - 16), 12, C_TEXT, True);
              x := x + w + 4;
            end;
        end;
    end;
  // playhead
  if FTotalDuration > 0 then
    begin
      Canvas.Pen.Style := psSolid;
      Canvas.Pen.Width := 2;
      Canvas.Pen.Color := C_TEXT;
      Canvas.MoveTo(RTimelineCard.Right - 24, y - 8);
      Canvas.LineTo(RTimelineCard.Right - 24, y + 52);
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := C_TEXT;
      Canvas.Pen.Style := psClear;
      Canvas.Ellipse(RTimelineCard.Right - 29, y - 12, RTimelineCard.Right - 19, y - 2);
      Canvas.Pen.Style := psSolid;
      Canvas.Pen.Width := 1;
    end;
  // ruler ticks
  s := '0:00';
  DrawTextAt(Canvas, barX, RTimelineCard.Bottom - 30, s, 12, C_MUTED);
  s := FormatClock(FTotalDuration);
  DrawTextAt(Canvas, RTimelineCard.Right - 20 - TextWidthPx(Canvas, s),
    RTimelineCard.Bottom - 30, s, 12, C_MUTED);
  s := 'mid';
  DrawTextAt(Canvas, RTimelineCard.Left + (RTimelineCard.Right - RTimelineCard.Left - TextWidthPx(Canvas, s)) div 2,
    RTimelineCard.Bottom - 30, s, 12, TColor($00785E74));

  // mini episode rows
  DrawTextAt(Canvas, 828, 418, 'Rendered Lines', 13, C_TEXT, True);
  DrawTextAt(Canvas, 1224 - TextWidthPx(Canvas, 'Click to audition'), 420, 'Click to audition', 12, C_MUTED);
  for i := 0 to 2 do
    begin
      r := RMiniRow[i];
      col := RoleColor(i);
      if FLineState[i] = 2 then
        DrawCard(Canvas, r, 14, TColor($00251A28), BlendColor(C_BORDER_SOFT, col, 0.4), False)
      else
        DrawCard(Canvas, r, 14, TColor($001D151F), C_BORDER_SOFT, False);
      // color dot + role
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := col;
      Canvas.Pen.Style := psClear;
      Canvas.Ellipse(r.Left + 16, r.Top + 16, r.Left + 26, r.Top + 26);
      Canvas.Pen.Style := psSolid;
      DrawTextAt(Canvas, r.Left + 34, r.Top + 10, RoleNames[i], 14, C_TEXT, True);
      DrawTextAt(Canvas, r.Left + 34, r.Top + 36, LineEngineLabels[i], 12, C_MUTED);
      if FLineState[i] = 2 then
        begin
          s := FormatFloat('0.00', FLineDur[i]) + ' s';
          DrawTextAt(Canvas, r.Right - 54 - TextWidthPx(Canvas, s), r.Top + 11, s, 12, col, True);
          // Second line shows the engine + voice description; keep the file name out of the compact row.
        end
      else if FLineState[i] = 1 then
        DrawTextAt(Canvas, r.Right - 92, r.Top + 24, 'Rendering...', 12, col, True)
      else
        DrawTextAt(Canvas, r.Right - 82, r.Top + 24, 'Queued', 12, TColor($008A6E80));
      // play triangle at right
      playX := r.Right - 34;
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := PickColor(FLineState[i] = 2, col, TColor($00523C50));
      Canvas.Pen.Style := psClear;
      Canvas.Polygon([MakePoint(playX, r.Top + 24),
        MakePoint(playX, r.Top + 44),
        MakePoint(playX + 14, r.Top + 34)]);
      Canvas.Pen.Style := psSolid;
    end;

  // buttons
  if FBusy then
    FillRoundRect(Canvas, RStartBtn, 18, TColor($00324455), TColor($00524368), 1)
  else
    FillRoundRect(Canvas, RStartBtn, 18, C_ORANGE, TColor($008A5AC8), 1);
  // star/spark icon
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TColor($00201018);
  Canvas.Pen.Style := psClear;
  x := RStartBtn.Left + 28;
  y := (RStartBtn.Top + RStartBtn.Bottom) div 2;
  Canvas.Polygon([MakePoint(x + 8, y - 12), MakePoint(x + 11, y - 3),
    MakePoint(x + 20, y), MakePoint(x + 11, y + 3), MakePoint(x + 8, y + 12),
    MakePoint(x + 5, y + 3), MakePoint(x - 4, y), MakePoint(x + 5, y - 3)]);
  Canvas.Pen.Style := psSolid;
  if FBusy then
    DrawTextAt(Canvas, RStartBtn.Left + 58, RStartBtn.Top + 15, 'Synthesizing...', 16, C_MUTED, True)
  else if FOkCount > 0 then
    DrawTextAt(Canvas, RStartBtn.Left + 58, RStartBtn.Top + 15, 'Re-render All', 16, TColor($00201018), True)
  else
    DrawTextAt(Canvas, RStartBtn.Left + 58, RStartBtn.Top + 15, 'Synthesize All', 16, TColor($00201018), True);

  FillRoundRect(Canvas, RFolderBtn, 18, TColor($00251826), C_BORDER, 1);
  DrawTextAt(Canvas, RFolderBtn.Left + 72, RFolderBtn.Top + 17, 'Open Output Folder', 14, C_TEXT, True);

  // left status box
  FillRoundRect(Canvas, RStatusBox, 16, TColor($00201826), C_BORDER_SOFT, 1);
  s := Ellipsize(Canvas, FStatus, RStatusBox.Right - RStatusBox.Left - 120);
  DrawTextAt(Canvas, RStatusBox.Left + 16, RStatusBox.Top + 8, s, 12,
    PickColor(FStatusErr, TColor($00FF9C9C), PickColor(FStatusOk, TColor($00A8E6BC), C_MUTED)));
  s := IntToStr(FOkCount) + ' / 3';
  DrawTextAt(Canvas, RStatusBox.Right - 16 - TextWidthPx(Canvas, s), RStatusBox.Top + 8, s, 12,
    PickColor(FOkCount = 3, C_GREEN, C_MUTED), True);
  // progress bar
  r := MakeRect(RStatusBox.Left + 16, RStatusBox.Top + 40, RStatusBox.Right - 16, RStatusBox.Top + 48);
  FillRoundRect(Canvas, r, 4, TColor($00332238), TColor($00332238), 0);
  if FOkCount > 0 then
    begin
      w := Round((r.Right - r.Left) * FOkCount / 3.0);
      FillRoundRect(Canvas, MakeRect(r.Left, r.Top, r.Left + w, r.Bottom), 4, C_ORANGE, C_ORANGE, 0);
    end;

  // right buttons
  if FOkCount = 3 then
    FillRoundRect(Canvas, RPlayAllBtn, 18, TColor($002DD4A0), TColor($0038BDF8), 1)
  else
    FillRoundRect(Canvas, RPlayAllBtn, 18, TColor($001F3B3C), TColor($002F716E), 1);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := PickColor(FOkCount = 3, TColor($0006211C), TColor($006A8A90));
  Canvas.Pen.Style := psClear;
  Canvas.Polygon([MakePoint(RPlayAllBtn.Left + 22, RPlayAllBtn.Top + 19),
    MakePoint(RPlayAllBtn.Left + 22, RPlayAllBtn.Bottom - 19),
    MakePoint(RPlayAllBtn.Left + 38, (RPlayAllBtn.Top + RPlayAllBtn.Bottom) div 2)]);
  Canvas.Pen.Style := psSolid;
  DrawTextAt(Canvas, RPlayAllBtn.Left + 54, RPlayAllBtn.Top + 15, 'Play Episode', 15,
    PickColor(FOkCount = 3, TColor($0006211C), TColor($00A0BCC0)), True);
  FillRoundRect(Canvas, RFolderRight, 16, TColor($00251826), C_BORDER, 1);
  DrawTextAt(Canvas, RFolderRight.Left + 26, RFolderRight.Top + 17, 'Open Folder', 13, C_TEXT, True);
end;

procedure TTTSDubbingForm.DoPaint(Sender: TObject);
begin
  FillGradientV(Canvas, ClientRect, TColor($00130D20), TColor($000A0714));
  DrawHeader;
  DrawCard(Canvas, RLeftPanel, 24, TColor($00171224), C_BORDER, True);
  DrawCard(Canvas, RRightPanel, 24, TColor($00171224), C_BORDER, True);
  DrawCards;
  DrawRightPanel;
  if FPlaying then
    begin
      // subtle "on air" pill at top of right panel
    end;
end;

end.