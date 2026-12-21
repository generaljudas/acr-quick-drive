# Run from Windows PowerShell 5.1 with the .NET Framework 4.8 compiler.
$ErrorActionPreference = 'Stop'
$dist = Join-Path $PSScriptRoot '..\dist'
[void][IO.Directory]::CreateDirectory($dist)
$exe = Join-Path $dist 'Christmas Rally.exe'
$compiler = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
$resources = foreach ($file in 'christmas.json','downloads.json','stage-files.json') {
    "/resource:$PSScriptRoot\$file,$file"
}
& $compiler /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 "/out:$exe" $resources @(
    "/win32icon:$PSScriptRoot\brand\Contour.ico"
    "/resource:$PSScriptRoot\brand\Contour-primary.png,Contour-primary.png"
    "$PSScriptRoot\brand\ContourHeader.cs"
    "/resource:$PSScriptRoot\..\app\Game.ps1,Game.ps1"
    "/reference:$([System.Management.Automation.PSObject].Assembly.Location)"
    '/r:System.Security.dll','/r:System.IO.Compression.FileSystem.dll','/r:System.Web.Extensions.dll'
    '/r:System.Windows.Forms.dll','/r:System.Drawing.dll'
    "$PSScriptRoot\StageSetup.cs","$PSScriptRoot\LocalResults.cs","$PSScriptRoot\Driver.cs","$PSScriptRoot\DriverWindow.cs"
)
if ($LASTEXITCODE) { throw 'Rally client build failed.' }
& $exe --check | Out-Host
if ($LASTEXITCODE) { throw 'Rally form test failed.' }
$zip = Join-Path $dist 'Christmas-Rally.zip'
Compress-Archive -LiteralPath @($exe,"$PSScriptRoot\..\LICENSE","$PSScriptRoot\ACR-Daily-LICENSE.txt","$PSScriptRoot\Contour-LICENSE.txt") -DestinationPath $zip -Force
$hash = [Security.Cryptography.SHA256]::Create()
try { [BitConverter]::ToString($hash.ComputeHash([IO.File]::ReadAllBytes($zip))).Replace('-','') }
finally { $hash.Dispose() }
