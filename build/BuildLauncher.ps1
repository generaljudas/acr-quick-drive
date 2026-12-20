# Compile the windowed entry point using the inbox Windows PowerShell and .NET Framework.
param([string]$OutputPath=(Join-Path (Split-Path -Parent $PSScriptRoot) 'Quick Drive.exe'),[string]$UpdaterPath)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
& cargo build --locked --release --manifest-path (Join-Path $root 'preview/Cargo.toml')
if ($LASTEXITCODE -ne 0) { throw 'Preview helper build failed' }
Copy-Item -LiteralPath (Join-Path $root 'preview/target/release/preview.exe') -Destination (Join-Path $root 'app/preview.exe') -Force
$source = Join-Path $root 'app/QuickDriveLauncher.cs'
$picker = Join-Path (Split-Path -Parent $PSScriptRoot) 'app/QuickDrivePicker.cs'
$update = Join-Path (Split-Path -Parent $PSScriptRoot) 'app/DesktopUpdate.cs'
$icon = Join-Path (Split-Path -Parent $PSScriptRoot) 'app/QuickDrive.ico'
$compiler = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
$automation = Join-Path $env:WINDIR 'Microsoft.NET/assembly/GAC_MSIL/System.Management.Automation/v4.0_3.0.0.0__31bf3856ad364e35/System.Management.Automation.dll'
if (!(Test-Path -LiteralPath $compiler -PathType Leaf) -or !(Test-Path -LiteralPath $automation -PathType Leaf)) {
    throw 'Building Quick Drive requires Windows PowerShell 5.1 and the 64-bit .NET Framework compiler.'
}

$OutputPath = [IO.Path]::GetFullPath($OutputPath)
& $compiler /nologo /target:exe /platform:x64 /optimize+ "/out:$root\app\MenuMerge.exe" (Join-Path $root 'app/MenuMerge.cs')
if ($LASTEXITCODE -ne 0) { throw "Menu helper compilation failed with exit code $LASTEXITCODE." }
$updateReferences = @('/r:System.Windows.Forms.dll','/r:System.Web.Extensions.dll','/r:System.Net.Http.dll',
    '/r:System.IO.Compression.dll','/r:System.IO.Compression.FileSystem.dll')
if ($UpdaterPath) {
    & $compiler /nologo /target:winexe /platform:x64 /optimize+ /define:QUICK_DRIVE,UPDATE_WORKER "/out:$UpdaterPath" @updateReferences $update
    if ($LASTEXITCODE -ne 0) { throw "Quick Drive updater compilation failed with exit code $LASTEXITCODE." }
}
$scripts = @(
    'QuickDrive','Install','Game','Catalog','Workshop','Session','Liveries','Stages',
    'RuntimeArchive','SetupWindow','Window','Theme','MenuMerge','StagesWindow','RecoveryWindow'
)
$resources = foreach ($name in $scripts) { "/resource:$root\app\$name.ps1,$name.ps1" }
& $compiler /nologo /target:winexe /platform:x64 /optimize+ /define:QUICK_DRIVE "/out:$OutputPath" "/win32icon:$icon" "/reference:$automation" /r:System.Drawing.dll @updateReferences $source $picker $update (Join-Path $root 'app/StagePreview.cs') (Join-Path $root 'app/StageDiscovery.cs') @resources
if ($LASTEXITCODE -ne 0) { throw "Quick Drive launcher compilation failed with exit code $LASTEXITCODE." }
