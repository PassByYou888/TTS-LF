<#
.SYNOPSIS
  In-process self-test for one TTS-LF engine (spawns the worker, synthesizes a short sentence, prints JSON result).
.EXAMPLE
  powershell -File D:\git\TTS-LF\scripts\run_selftest.ps1 -Engine kokoro
  powershell -File D:\git\TTS-LF\scripts\run_selftest.ps1 -Engine melotts -Text "你好，世界"
#>
param(
    [string]$Python = $(if ($env:TTS_LF_PYTHON) { $env:TTS_LF_PYTHON } else { 'C:\Python314\python.exe' }),
    [Parameter(Mandatory = $true)][string]$Engine,
    [string]$Text = '你好，这是 TTS-LF 的自检合成。'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$script = Join-Path $root 'tts_lf_service.py'
& $Python -X utf8 $script --selftest --engine $Engine --text $Text
exit $LASTEXITCODE