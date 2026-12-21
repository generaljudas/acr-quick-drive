$ErrorActionPreference = 'Stop'
$dist = Join-Path $PSScriptRoot '..\dist'
[void][IO.Directory]::CreateDirectory($dist)
$exe = Join-Path $dist 'Contour Timing.exe'
$compiler = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
& $compiler /nologo /target:winexe /platform:x64 /optimize+ "/out:$exe" "/win32icon:$PSScriptRoot\brand\Contour.ico" `
    "/resource:$PSScriptRoot\brand\Contour-primary.png,Contour-primary.png" "$PSScriptRoot\brand\ContourHeader.cs" `
    /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.Web.Extensions.dll "/resource:$PSScriptRoot\christmas.json,christmas.json" `
    "$PSScriptRoot\LocalResults.cs" "$PSScriptRoot\TimingWindow.cs"
if ($LASTEXITCODE) { throw 'Timing viewer build failed.' }
Get-Item -LiteralPath $exe
