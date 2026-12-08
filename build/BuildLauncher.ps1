# Compile the windowed entry point using the inbox Windows PowerShell and .NET Framework.
param([string]$OutputPath=(Join-Path (Split-Path -Parent $PSScriptRoot) 'Quick Drive.exe'))
$ErrorActionPreference = 'Stop'
$source = Join-Path (Split-Path -Parent $PSScriptRoot) 'app/QuickDriveLauncher.cs'
$icon = Join-Path (Split-Path -Parent $PSScriptRoot) 'app/QuickDrive.ico'
$compiler = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
$automation = Join-Path $env:WINDIR 'Microsoft.NET/assembly/GAC_MSIL/System.Management.Automation/v4.0_3.0.0.0__31bf3856ad364e35/System.Management.Automation.dll'
if (!(Test-Path -LiteralPath $compiler -PathType Leaf) -or !(Test-Path -LiteralPath $automation -PathType Leaf)) {
    throw 'Building Quick Drive requires Windows PowerShell 5.1 and the 64-bit .NET Framework compiler.'
}

$OutputPath = [IO.Path]::GetFullPath($OutputPath)
& $compiler /nologo /target:winexe /platform:x64 /optimize+ "/out:$OutputPath" "/win32icon:$icon" "/reference:$automation" /reference:System.Windows.Forms.dll $source
if ($LASTEXITCODE -ne 0) { throw "Quick Drive launcher compilation failed with exit code $LASTEXITCODE." }
