program _1502_TTS_LF_Dubbing;
{ 有声剧场 - multi-role dubbing studio using the TTS-LF Pascal client. }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  Interfaces, Forms, TTSDubbing.Form;

var
  DubbingForm: TTTSDubbingForm;
begin
  RequireDerivedFormResource := False;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := '有声剧场 · 多角色配音工坊';
  Application.CreateForm(TTTSDubbingForm, DubbingForm);
  Application.Run;
  ExitCode := GDemo2ExitCode;
end.