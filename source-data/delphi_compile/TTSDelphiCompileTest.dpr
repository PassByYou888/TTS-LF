program TTSDelphiCompileTest;
{$APPTYPE CONSOLE}
uses
  System.SysUtils,
  TTS.Types, TTS.Json, TTS.Protocol,
  TTS.Client, TTS.Service.Manager, TTS.Facade;
begin
  WriteLn(TTS_SERVICE_VERSION, ' ', TTS_DEFAULT_ENDPOINT, ' ', TTS_SERVICE_APP_NAME);
end.