param([Parameter(Mandatory=$true)][string]$BackupDir,
      [Parameter(Mandatory=$true)][string]$RestoreDir)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = [IO.Path]::GetFullPath($BackupDir).TrimEnd([char[]]@([char]92,[char]47))
$dest = [IO.Path]::GetFullPath($RestoreDir)
if (Test-Path -LiteralPath $dest) { throw "Restore destination already exists: $dest" }
$checksums = Join-Path $root 'SHA256SUMS.txt'
if (!(Test-Path -LiteralPath $checksums)) { throw 'Checksum manifest missing. Extract the entire final backup ZIP first.' }
foreach ($line in Get-Content -LiteralPath $checksums) {
    if ($line -notmatch '^([a-fA-F0-9]{64}) \*(.+)$') { throw "Malformed checksum line: $line" }
    $expected = $Matches[1]; $relative = $Matches[2]
    $path = [IO.Path]::GetFullPath((Join-Path $root $relative))
    if (!$path.StartsWith($root+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe manifest path.' }
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing backup file: $relative" }
    $actual = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
    if ($actual -ne $expected) { throw "Checksum mismatch: $relative" }
}
[IO.Compression.ZipFile]::ExtractToDirectory((Join-Path $root 'vivado_project.zip'),$dest)
Write-Output "Backup hashes verified and native archive extracted to $dest"
