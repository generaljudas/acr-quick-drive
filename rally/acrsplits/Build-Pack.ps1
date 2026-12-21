# Windows PowerShell 5.1. Only the stage setup and launch code is linked.
$ErrorActionPreference='Stop'
$rally=Split-Path $PSScriptRoot -Parent
$root=Split-Path $rally -Parent
$dist=Join-Path $root 'dist'
[void][IO.Directory]::CreateDirectory($dist)
$exe=Join-Path $dist 'Contour Stage Pack.exe'
$compiler=Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
$resources=foreach($file in 'christmas.json','downloads.json','stage-files.json') {
    "/resource:$rally\$file,$file"
}
& $compiler /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 "/out:$exe" $resources @(
    "/win32icon:$rally\brand\Contour.ico"
    "/resource:$rally\brand\Contour-primary.png,Contour-primary.png"
    "/resource:$root\app\Game.ps1,Game.ps1"
    "/reference:$([System.Management.Automation.PSObject].Assembly.Location)"
    '/r:System.Security.dll','/r:System.IO.Compression.FileSystem.dll','/r:System.Web.Extensions.dll'
    '/r:System.Windows.Forms.dll','/r:System.Drawing.dll'
    "$rally\brand\ContourHeader.cs","$rally\StageSetup.cs","$PSScriptRoot\StagePack.cs"
)
if ($LASTEXITCODE) { throw 'Stage pack compilation failed.' }
& $exe --check | Out-Host
if ($LASTEXITCODE) { throw 'Stage pack form check failed.' }
$files=@($exe,"$root\LICENSE","$rally\Contour-LICENSE.txt")
foreach ($file in 'README.md','catalog-additions.json','event.json','client.patch','check_client.py','client_patch.py','routes.py') {
    $files+=Join-Path $PSScriptRoot $file
}
$meta=Get-Content -LiteralPath "$PSScriptRoot\event.json" -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($stage in $meta.stages) {
    $slug=$stage.reference_file.Split('/')[0]
    if ($slug -cnotmatch '^[a-z0-9-]+$') { throw 'Invalid route outline name.' }
    $files+=Join-Path $rally ($slug+'.svg')
}
Compress-Archive -LiteralPath $files -DestinationPath "$dist\Christmas-Rally-Partner.zip" -Force
'Built Christmas-Rally-Partner.zip'
