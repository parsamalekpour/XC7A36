param([Parameter(Mandatory=$true)][string]$InputDir,
      [Parameter(Mandatory=$true)][string]$OutputZip)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = [IO.Path]::GetFullPath($InputDir).TrimEnd([char[]]@([char]92,[char]47))
$zip = [IO.Path]::GetFullPath($OutputZip)
if (Test-Path -LiteralPath $zip) { throw "ZIP already exists: $zip" }
if ($zip.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw "Output ZIP must be outside the input folder." }
$sum = Join-Path $root 'SHA256SUMS.txt'
$files = @(Get-ChildItem -LiteralPath $root -File -Recurse -Force | Where-Object { $_.FullName -ne $sum })
$hashLines = foreach ($f in $files) {
    $relative = $f.FullName.Substring($root.Length+1).Replace([char]92,[char]47)
    $hash = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    "$hash *$relative"
}
$hashLines | Set-Content -LiteralPath $sum -Encoding UTF8
# Native project archive is already compressed; fastest outer packaging.
[IO.Compression.ZipFile]::CreateFromDirectory($root,$zip,[IO.Compression.CompressionLevel]::NoCompression,$false)
$archive = [IO.Compression.ZipFile]::OpenRead($zip)
try {
    $entries = @{}
    foreach ($entry in $archive.Entries) { $entries[$entry.FullName.Replace([char]92,[char]47)] = $entry.Length }
    foreach ($f in @(Get-ChildItem -LiteralPath $root -File -Recurse -Force)) {
        $rel = $f.FullName.Substring($root.Length+1).Replace([char]92,[char]47)
        if (!$entries.ContainsKey($rel) -or $entries[$rel] -ne $f.Length) { throw "ZIP entry missing or length mismatch: $rel" }
    }
} finally { $archive.Dispose() }
$archiveHash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
"$archiveHash *$([IO.Path]::GetFileName($zip))" | Set-Content -LiteralPath ($zip+'.sha256') -Encoding UTF8
Write-Output "Verified ZIP entries and created SHA256 sidecar: $zip"
