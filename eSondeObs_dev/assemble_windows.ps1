param(
    [string]$BaseName = 'SmolLM2_DDD_PCH_Hybrid.zip',
    [string]$ExtractTo = '.\extracted'
)
$ErrorActionPreference = 'Stop'
$sidecar = "$BaseName.sha256"
if (-not (Test-Path $sidecar)) { throw "Missing SHA-256 sidecar: $sidecar" }
$expected = ((Get-Content $sidecar -Raw).Trim() -split '\s+')[0].ToLowerInvariant()
$pattern = '^' + [regex]::Escape($BaseName) + '\.part\d{3}$'
$parts = Get-ChildItem -File | Where-Object { $_.Name -match $pattern } | Sort-Object Name
if ($parts.Count -eq 0) { throw "No split parts found for $BaseName" }
$output = Join-Path (Get-Location) $BaseName
$outStream = [System.IO.File]::Open($output, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
try {
    foreach ($part in $parts) {
        Write-Host "Appending $($part.Name) ($($part.Length) bytes)"
        $inStream = [System.IO.File]::OpenRead($part.FullName)
        try { $inStream.CopyTo($outStream) } finally { $inStream.Dispose() }
    }
} finally { $outStream.Dispose() }
$actual = (Get-FileHash -Algorithm SHA256 $output).Hash.ToLowerInvariant()
if ($actual -ne $expected) {
    Remove-Item $output -Force
    throw "SHA-256 mismatch. Expected $expected; got $actual"
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::OpenRead($output)
try {
    Write-Host "ZIP entries: $($zip.Entries.Count)"
    if ($zip.Entries.Count -eq 0) { throw 'ZIP archive is empty' }
    foreach ($entry in $zip.Entries) {
        if ($entry.Length -gt 0) {
            $stream = $entry.Open()
            try {
                $buffer = New-Object byte[] 65536
                while ($stream.Read($buffer, 0, $buffer.Length) -gt 0) { }
            } finally { $stream.Dispose() }
        }
    }
} finally { $zip.Dispose() }
if ($ExtractTo) {
    if (Test-Path $ExtractTo) { Write-Host "Extraction directory already exists: $ExtractTo" }
    else { Expand-Archive -LiteralPath $output -DestinationPath $ExtractTo -Force }
}
Write-Host "Archive reconstructed and SHA-256 verified: $output"
Write-Host "SHA-256: $actual"
