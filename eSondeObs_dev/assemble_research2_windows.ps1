param([string]$Directory = (Get-Location).Path, [string]$Stem = 'SondeOps_LLM_Research_2_0')
$ErrorActionPreference = 'Stop'
$Directory = (Resolve-Path $Directory).Path
$Parts = Get-ChildItem -LiteralPath $Directory -Filter ($Stem + '.zip.part???') -File | Sort-Object { [int]($_.Name.Substring($_.Name.Length - 3)) }
if ($Parts.Count -eq 0) { throw 'No .zip.partNNN files found.' }
$HashFile = Join-Path $Directory ($Stem + '.zip.sha256')
if (-not (Test-Path $HashFile)) { throw "Missing checksum file: $HashFile" }
$Expected = ((Get-Content -LiteralPath $HashFile -Raw).Trim() -split '\s+')[0].ToLowerInvariant()
$Output = Join-Path $Directory ($Stem + '.zip')
$OutStream = [System.IO.File]::Open($Output, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
try {
    $Buffer = New-Object byte[] (8MB)
    foreach ($Part in $Parts) {
        $InStream = [System.IO.File]::OpenRead($Part.FullName)
        try { while (($Read = $InStream.Read($Buffer, 0, $Buffer.Length)) -gt 0) { $OutStream.Write($Buffer, 0, $Read) } }
        finally { $InStream.Dispose() }
    }
}
finally { $OutStream.Dispose() }
$Actual = (Get-FileHash -LiteralPath $Output -Algorithm SHA256).Hash.ToLowerInvariant()
if ($Actual -ne $Expected) { Remove-Item -LiteralPath $Output -Force; throw "SHA-256 mismatch. Expected $Expected, got $Actual" }
$Python = Get-Command python -ErrorAction SilentlyContinue
if (-not $Python) { throw 'Python 3 is required for ZIP CRC validation.' }
& python -c "import zipfile,sys; z=zipfile.ZipFile(sys.argv[1]); bad=z.testzip(); print('ZIP CRC OK; entries:',len(z.infolist())); sys.exit(1 if bad else 0)" $Output
if ($LASTEXITCODE -ne 0) { Remove-Item -LiteralPath $Output -Force; throw 'ZIP CRC validation failed.' }
Write-Host "Reassembled: $Output"
Write-Host "SHA-256 OK: $Actual"
