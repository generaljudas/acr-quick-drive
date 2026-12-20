# Build using Windows PowerShell 5.1 or PowerShell 7. Distribute only these files.
param([string]$OutputDirectory,[string]$StageServicePath,[string]$RuntimeZip)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (!$OutputDirectory) { $OutputDirectory = Join-Path $root 'dist' }
$OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)
[void][IO.Directory]::CreateDirectory($OutputDirectory)
Add-Type -AssemblyName System.IO.Compression
$version = '0.2.3'
$name = "ACR-Quick-Drive-v$version-windows.zip"
$output = Join-Path $OutputDirectory $name
$temporary = Join-Path $OutputDirectory ([Guid]::NewGuid().ToString('N') + '.tmp')
$launcher = $temporary + '.exe'
$updater = $temporary + '.updater.exe'
& python (Join-Path $PSScriptRoot 'PrepareMenu.py')
if ($LASTEXITCODE) { throw 'Could not prepare the standalone menu runtime.' }
$menuFiles = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'menu-runtime.json') | ConvertFrom-Json
$files = @(
    'app/StandaloneMenu.py',
    'preview/NOTICES.txt', 'docs/stage-previews.md', 'app/preview.exe',
    'app/MenuMerge.exe', 'app/MenuMerge.runtimeconfig.json',
    'README.md', 'LICENSE', 'THIRD-PARTY.md', 'app/QuickDrive.ico', 'app/StockStageLengths.json', 'app/CarSpecs.json',
    'docs/custom-stages.md', 'docs/getting-started.md',
    'docs/development.md', 'docs/roadmap.md', 'docs/licensing.md', 'CONTRIBUTING.md',
    'app/QuickDrive.png', 'docs/images/quick-drive.png', 'mod/CreatorRallySession/Scripts/main.lua'
)
$files += @($menuFiles.PSObject.Properties.Name | ForEach-Object { "app/menu-runtime/$_" })
$files += @(Get-ChildItem -LiteralPath (Join-Path $root 'app/showcases') -File |
    Where-Object { $_.Name -cmatch '^(CastleCreek|Panuco|ElHabal)\.(photo\.jpg|route\.png)$' } |
    ForEach-Object { 'app/showcases/' + $_.Name })
$stamp = [DateTimeOffset]::new(2000, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
. (Join-Path $root 'app/Catalog.ps1')
. (Join-Path $root 'app/Stages.ps1')
. (Join-Path $root 'app/Install.ps1')
. (Join-Path $root 'app/RuntimeArchive.ps1')
if (!$RuntimeZip) { $RuntimeZip = Find-QdRuntimeArchive }
if (!$RuntimeZip) { throw "Pass the pinned $script:QuickDriveZipName with -RuntimeZip." }
$RuntimeZip = (Resolve-Path -LiteralPath $RuntimeZip).Path
if (!$StageServicePath) {
    & python (Join-Path $PSScriptRoot 'PrepareStageManager.py')
    if ($LASTEXITCODE) { throw 'Could not prepare Stage Manager.' }
    $StageServicePath = Join-Path $root '.work/StageManager'
}
$service = Get-QDStageProvider -ServiceRoot $StageServicePath
$pin = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'stage-manager.sha256')).Trim()
if (!$service.PermanentUninstall -or $service.Manifest -cne $pin) { throw 'Unexpected Stage Manager build.' }
$serviceManifest = [IO.File]::ReadAllText((Join-Path $service.Root 'SERVICE-MANIFEST.json')) | ConvertFrom-Json
$serviceFiles = @('SERVICE-MANIFEST.json') + @($serviceManifest.files.PSObject.Properties.Name)
$runtimeStream = [IO.File]::OpenRead($RuntimeZip)
try {
    if ((Get-FileHash -InputStream $runtimeStream -Algorithm SHA256).Hash -ine $script:QuickDriveZipHash) {
        throw "The UE4SS archive does not match the pinned $script:QuickDriveZipName."
    }
    $runtimeStream.Position = 0
    & (Join-Path $PSScriptRoot 'BuildLauncher.ps1') -OutputPath $launcher -UpdaterPath $updater
    $stream = [IO.File]::Open($temporary, 'CreateNew', 'Write', 'None')
    try {
        $zip = [IO.Compression.ZipArchive]::new($stream, 'Create', $true)
        try {
            $inventory = [ordered]@{}
            foreach ($binary in @(@{Name='Quick Drive.exe'; Path=$launcher},@{Name='AppUpdater.exe'; Path=$updater})) {
                $entry = $zip.CreateEntry("ACR-Quick-Drive/$($binary.Name)", 'Optimal')
                $entry.LastWriteTime = $stamp
                $entryStream = $entry.Open()
                $binaryStream = [IO.File]::OpenRead($binary.Path)
                try { $binaryStream.CopyTo($entryStream) }
                finally { $binaryStream.Dispose(); $entryStream.Dispose() }
                $inventory[$binary.Name] = (Get-FileHash -LiteralPath $binary.Path).Hash.ToLowerInvariant()
            }
            $entry = $zip.CreateEntry("ACR-Quick-Drive/$script:QuickDriveBundlePath", 'NoCompression')
            $entry.LastWriteTime = $stamp
            $entryStream = $entry.Open()
            try { $runtimeStream.CopyTo($entryStream) }
            finally { $entryStream.Dispose() }
            $inventory[$script:QuickDriveBundlePath] = $script:QuickDriveZipHash.ToLowerInvariant()
            $sha = [Security.Cryptography.SHA256]::Create()
            try {
                foreach ($rel in $files) {
                    $entry = $zip.CreateEntry("ACR-Quick-Drive/$rel", 'Optimal')
                    $entry.LastWriteTime = $stamp
                    $entryStream = $entry.Open()
                    try {
                        # Normalize Git checkout line endings while preserving any source UTF-8 BOM.
                        $path = Join-Path $root $rel
                        $utf8 = [Text.UTF8Encoding]::new($false, $true)
                        $bytes = [IO.File]::ReadAllBytes($path)
                        if ($rel -notlike 'app/menu-runtime/*' -and $rel -notmatch '\.(ico|png|jpg|exe)$') {
                            $source = $utf8.GetString($bytes).Replace("`r`n", "`n")
                            $bytes = $utf8.GetBytes($source)
                        }
                        $entryStream.Write($bytes, 0, $bytes.Length)
                        $inventory[$rel] = ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant()
                    } finally { $entryStream.Dispose() }
                }
            } finally { $sha.Dispose() }
            # The existing desktop updater requires every payload file in its inventory.
            $inventory['providers/contour/SERVICE-MANIFEST.json'] = $service.Manifest
            foreach ($file in $serviceManifest.files.PSObject.Properties) {
                $inventory["providers/contour/$($file.Name)"] = $file.Value
            }
            $entry = $zip.CreateEntry('ACR-Quick-Drive/PACKAGE-MANIFEST.json', 'Optimal')
            $entry.LastWriteTime = $stamp
            $entryStream = $entry.Open()
            try {
                $manifest = [ordered]@{version=$version; desktop_update=1; files=$inventory} | ConvertTo-Json -Depth 4
                $bytes = [Text.Encoding]::UTF8.GetBytes($manifest + "`n")
                $entryStream.Write($bytes, 0, $bytes.Length)
            } finally { $entryStream.Dispose() }
            foreach ($rel in $serviceFiles) {
                $entry=$zip.CreateEntry("ACR-Quick-Drive/providers/contour/$rel", 'Optimal')
                $entry.LastWriteTime=$stamp
                $entryStream=$entry.Open()
                $inputStream=[IO.File]::OpenRead((Join-Path $service.Root $rel))
                try {$inputStream.CopyTo($entryStream)} finally {$inputStream.Dispose();$entryStream.Dispose()}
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
    $runtimeStream.Dispose()
    if ([IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) }
    if ([IO.File]::Exists($launcher)) { [IO.File]::Delete($launcher) }
    if ([IO.File]::Exists($updater)) { [IO.File]::Delete($updater) }
}
