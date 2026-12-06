# Build using Windows PowerShell 5.1 or PowerShell 7. Distribute only these files.
param([string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (!$OutputDirectory) { $OutputDirectory = Join-Path $root 'dist' }
$OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)
[void][IO.Directory]::CreateDirectory($OutputDirectory)
Add-Type -AssemblyName System.IO.Compression
$version = '0.1.1'
$name = "ACR-Quick-Drive-v$version-windows.zip"
$output = Join-Path $OutputDirectory $name
$temporary = Join-Path $OutputDirectory ([Guid]::NewGuid().ToString('N') + '.tmp')
$files = @(
    'Quick Drive.cmd', 'README.md', 'THIRD-PARTY.md', 'app/Catalog.ps1',
    'app/Game.ps1', 'app/Install.ps1', 'app/QuickDrive.ps1', 'app/Session.ps1', 'app/Window.ps1',
    'app/Workshop.ps1', 'docs/custom-stages.md', 'docs/getting-started.md',
    'docs/development.md', 'docs/roadmap.md', 'docs/licensing.md', 'CONTRIBUTING.md',
    'mod/CreatorRallySession/Scripts/main.lua'
)
$stamp = [DateTimeOffset]::new(2000, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
try {
    $stream = [IO.File]::Open($temporary, 'CreateNew', 'Write', 'None')
    try {
        $zip = [IO.Compression.ZipArchive]::new($stream, 'Create', $true)
        try {
            foreach ($rel in $files) {
                $entry = $zip.CreateEntry("ACR-Quick-Drive/$rel", 'Optimal')
                $entry.LastWriteTime = $stamp
                $entryStream = $entry.Open()
                try {
                    # Normalize Git checkout line endings while preserving any source UTF-8 BOM.
                    $path = Join-Path $root $rel
                    $utf8 = [Text.UTF8Encoding]::new($false, $true)
                    $source = $utf8.GetString([IO.File]::ReadAllBytes($path)).Replace("`r`n", "`n")
                    if ($rel.EndsWith('.cmd')) { $source = $source.Replace("`n", "`r`n") }
                    $bytes = $utf8.GetBytes($source)
                    $entryStream.Write($bytes, 0, $bytes.Length)
                } finally { $entryStream.Dispose() }
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
    if ([IO.File]::Exists($output)) {
        [IO.File]::Replace($temporary, $output, [NullString]::Value)
    } else { [IO.File]::Move($temporary, $output) }
    $hash = (Get-FileHash -LiteralPath $output -Algorithm SHA256).Hash.ToLowerInvariant()
    [IO.File]::WriteAllText($output + '.sha256', "$hash  $name`n", [Text.Encoding]::ASCII)
    Write-Output "$hash  $output"
} finally {
    if ([IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) }
}
