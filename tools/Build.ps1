param([ValidatePattern('^[A-Za-z0-9_.-]+\.exe$')][string]$OutputName = 'KMCounter.exe')
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$compiler = Join-Path $PSScriptRoot 'AutoHotkey\Compiler\Ahk2Exe.exe'
$base = Join-Path $PSScriptRoot 'AutoHotkey\AutoHotkeyU64.exe'
$runtime = Join-Path $PSScriptRoot 'AutoHotkey\AutoHotkeyU32.exe'
if (!(Test-Path -LiteralPath $compiler)) { throw '先运行 tools\SetupRuntime.ps1。' }
$arguments = @('/in', ('"' + (Join-Path $project 'KMCounter.ahk') + '"'), '/out', ('"' + (Join-Path $project $OutputName) + '"'), '/base', ('"' + $base + '"'), '/ahk', ('"' + $base + '"'), '/icon', ('"' + (Join-Path $project 'resouces\KMCounter.ico') + '"'), '/silent', 'verbose')
$launcher = @('/ErrorStdOut', ('"' + (Join-Path $PSScriptRoot 'CompileDirect.ahk') + '"')) + $arguments
$logDirectory = Join-Path $project 'dist'
New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
$stdout = Join-Path $logDirectory 'build-output.log'
$stderr = Join-Path $logDirectory 'build-errors.log'
$build = Start-Process -FilePath $runtime -ArgumentList $launcher -WorkingDirectory $project -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
if ($build.ExitCode -ne 0) {
    Get-Content -LiteralPath $stdout, $stderr
    throw "Compiler exit code: $($build.ExitCode)"
}
Get-Item -LiteralPath (Join-Path $project $OutputName) | Select-Object FullName, Length
