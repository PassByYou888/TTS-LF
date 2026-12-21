program _1501_TTS_LF_Studio;
{ TTS-LF 语音工坊 - single-screen LCL showcase for the Pascal client. }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  Interfaces, Forms, TTSStudio.Form;

var
  StudioForm: TTTSStudioForm;
begin
  RequireDerivedFormResource := False;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'TTS-LF 语音工坊';
  Application.CreateForm(TTTSStudioForm, StudioForm);
  Application.Run;
  ExitCode := GDemoExitCode;
end.