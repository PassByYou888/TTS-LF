program _1502_TTS_LF_Dubbing;
{ Dubbing Studio - multi-role dubbing studio using the TTS-LF Pascal client. }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  Interfaces, Forms, TTSDubbing.Form;
{$R *.res}

var
  DubbingForm: TTTSDubbingForm;
begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'Dubbing Studio';
  Application.CreateForm(TTTSDubbingForm, DubbingForm);
  Application.Run;
  ExitCode := GDemo2ExitCode;
end.