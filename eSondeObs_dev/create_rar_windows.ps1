$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Parent = Split-Path -Parent $Root
$Archive = Join-Path $Parent 'SondeOps_model_0.rar'

$RarExe = $null
$ProgramFilesX86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
$Candidates = @()
if ($env:ProgramFiles) { $Candidates += Join-Path $env:ProgramFiles 'WinRAR\Rar.exe' }
if ($ProgramFilesX86) { $Candidates += Join-Path $ProgramFilesX86 'WinRAR\Rar.exe' }
foreach ($Candidate in $Candidates) {
    if (Test-Path $Candidate) { $RarExe = $Candidate; break }
}
if (-not $RarExe -and (Get-Command Rar.exe -ErrorAction SilentlyContinue)) {
    $RarExe = (Get-Command Rar.exe).Source
}
if (-not $RarExe) {
    throw 'Un véritable créateur RAR est requis. Installez WinRAR puis relancez ce script. Aucun ZIP ne sera renommé en RAR.'
}

if (Test-Path $Archive) { Remove-Item $Archive -Force }
$Exclude = @(
    "-x$Root\.venv\*",
    "-x$Root\.pytest_cache\*",
    "-x$Root\build\*",
    "-x$Root\src\sondeops_model.egg-info\*",
    "-x$Root\**\__pycache__\*",
    "-x$Root\**\*.pyc"
)
$RarArgs = @('a', '-r', '-ep1', '-ma5') + $Exclude + @($Archive, (Join-Path $Root '*'))
& $RarExe @RarArgs
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $Archive)) {
    throw 'Échec de création du fichier RAR.'
}
Write-Host "Archive RAR créée : $Archive" -ForegroundColor Green
