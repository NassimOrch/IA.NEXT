param(
    [string]$Directory = (Get-Location).Path,
    [string]$Stem = 'SondeOps_LLM_Research_3_0'
)
$ErrorActionPreference = 'Stop'
$Directory = (Resolve-Path $Directory).Path
$PartManifest = Join-Path $Directory ($Stem + '.zip.parts.sha256')
$FullManifest = Join-Path $Directory ($Stem + '.zip.sha256')
if (-not (Test-Path $PartManifest)) { throw "Missing per-part checksum manifest: $PartManifest" }
if (-not (Test-Path $FullManifest)) { throw "Missing full checksum manifest: $FullManifest" }

$ExpectedParts = @{}
foreach ($Line in Get-Content -LiteralPath $PartManifest) {
    $Trimmed = $Line.Trim()
    if (-not $Trimmed -or $Trimmed.StartsWith('#')) { continue }
    $Bits = $Trimmed -split '\s+'
    if ($Bits.Length -lt 2) { throw "Invalid checksum line: $Trimmed" }
    $ExpectedParts[$Bits[1]] = $Bits[0].ToLowerInvariant()
}
$Parts = Get-ChildItem -LiteralPath $Directory -Filter ($Stem + '.zip.part???') -File | Sort-Object { [int]($_.Name.Substring($_.Name.Length - 3)) }
if ($Parts.Count -eq 0) { throw 'No .zip.partNNN files found.' }
if ($Parts.Count -ne $ExpectedParts.Count) { throw 'The number of ZIP parts does not match the part checksum manifest.' }
foreach ($Part in $Parts) {
    if (-not $ExpectedParts.ContainsKey($Part.Name)) { throw "Unexpected part: $($Part.Name)" }
    if ($Part.Length -gt 200000000) { throw "Part exceeds 200,000,000 bytes: $($Part.Name)" }
    $ActualPart = (Get-FileHash -LiteralPath $Part.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($ActualPart -ne $ExpectedParts[$Part.Name]) { throw "Part checksum mismatch: $($Part.Name)" }
}

$ExpectedFull = ((Get-Content -LiteralPath $FullManifest -Raw).Trim() -split '\s+')[0].ToLowerInvariant()
$Temp = Join-Path $Directory ($Stem + '.zip.assembling')
$Output = Join-Path $Directory ($Stem + '.zip')
if (Test-Path $Temp) { Remove-Item -LiteralPath $Temp -Force }
$OutStream = [System.IO.File]::Open($Temp, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
try {
    $Buffer = New-Object byte[] (8MB)
    foreach ($Part in $Parts) {
        $InStream = [System.IO.File]::OpenRead($Part.FullName)
        try {
            while (($Read = $InStream.Read($Buffer, 0, $Buffer.Length)) -gt 0) {
                $OutStream.Write($Buffer, 0, $Read)
            }
        }
        finally { $InStream.Dispose() }
    }
}
finally { $OutStream.Dispose() }

try {
    $ActualFull = (Get-FileHash -LiteralPath $Temp -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($ActualFull -ne $ExpectedFull) { throw "Full SHA-256 mismatch. Expected $ExpectedFull, got $ActualFull" }
    $Python = Get-Command python -ErrorAction SilentlyContinue
    if (-not $Python) { throw 'Python 3 is required for ZIP CRC validation.' }
    & python -c "import zipfile,sys; z=zipfile.ZipFile(sys.argv[1]); bad=z.testzip(); print('ZIP CRC OK; entries:',len(z.infolist())); sys.exit(1 if bad else 0)" $Temp
    if ($LASTEXITCODE -ne 0) { throw 'ZIP CRC validation failed.' }
    if (Test-Path $Output) { Remove-Item -LiteralPath $Output -Force }
    Move-Item -LiteralPath $Temp -Destination $Output
    Write-Host "Reassembled: $Output"
    Write-Host "Part SHA-256: OK ($($Parts.Count) parts)"
    Write-Host "Full SHA-256: OK: $ActualFull"
}
catch {
    if (Test-Path $Temp) { Remove-Item -LiteralPath $Temp -Force }
    throw
}
