program _1501_TTS_LF_Studio;
{ TTS-LF Voice Studio - single-screen LCL showcase for the Pascal client. }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  Interfaces, Forms, TTSStudio.Form;
{$R *.res}

var
  StudioForm: TTTSStudioForm;
begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'TTS-LF Voice Studio';
  Application.CreateForm(TTTSStudioForm, StudioForm);
  Application.Run;
  ExitCode := GDemoExitCode;
end.