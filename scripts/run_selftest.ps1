<#
.SYNOPSIS
  In-process self-test for one TTS-LF engine (spawns the worker, synthesizes a short sentence, prints JSON result).
.EXAMPLE
  powershell -File <repo>\scripts\run_selftest.ps1 -Engine kokoro
  powershell -File <repo>\scripts\run_selftest.ps1 -Engine melotts -Text "Hello, world."
#>
param(
    [string]$Python = $(if ($env:TTS_LF_PYTHON) { $env:TTS_LF_PYTHON } else { 'python' }),
    [Parameter(Mandatory = $true)][string]$Engine,
    [string]$Text = 'Hello, this is a TTS-LF selftest synthesis.'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$script = Join-Path $root 'tts_lf_service.py'
& $Python -X utf8 $script --selftest --engine $Engine --text $Text
exit $LASTEXITCODE