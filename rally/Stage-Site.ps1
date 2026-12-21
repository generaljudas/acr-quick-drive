# Export only these sources to an initialized deployment checkout. Never copy user data.
param([Parameter(Mandatory)][string]$Checkout)
$ErrorActionPreference='Stop'
$manifest=Join-Path $Checkout '.openai\hosting.json'
$config=Get-Content -LiteralPath $manifest -Raw | ConvertFrom-Json
if (!$config.project_id) { throw 'Initialize a deployment checkout first.' }
$config | Add-Member -NotePropertyName d1 -NotePropertyValue DB -Force
$config | Add-Member -NotePropertyName r2 -NotePropertyValue $null -Force
[IO.File]::WriteAllText($manifest,($config | ConvertTo-Json))
[IO.File]::WriteAllText((Join-Path $Checkout '.gitignore'),"dist/")
foreach ($dir in 'app','rally','rally/brand','rally/acrsplits','drizzle') { [void][IO.Directory]::CreateDirectory((Join-Path $Checkout $dir)) }
foreach ($file in 'StagePack.cs','Build-Pack.ps1','README.md','catalog-additions.json','event.json',
    'client.patch','check_client.py','client_patch.py','routes.py') {
    Copy-Item -LiteralPath "$PSScriptRoot/acrsplits/$file" -Destination "$Checkout/rally/acrsplits"
}
foreach ($file in 'Contour.ico','Contour-primary.png','signature.html','pages.mjs','terrain.svg','rally.css','ContourHeader.cs') {
    Copy-Item -LiteralPath "$PSScriptRoot/brand/$file" -Destination "$Checkout/rally/brand"
}
foreach ($file in 'LICENSE','app/Game.ps1') {
    Copy-Item -LiteralPath (Join-Path "$PSScriptRoot/.." $file) -Destination (Join-Path $Checkout $file)
}
foreach ($file in 'StageSetup.cs','Driver.cs','DriverWindow.cs','LocalResults.cs','Build-Driver.ps1','Build-Site.mjs',
    'rules.mjs','service.mjs','worker.mjs','schema.ts','public.html','christmas.json','stage-files.json','downloads.json',
    'ACR-Daily-LICENSE.txt','Contour-LICENSE.txt') {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination (Join-Path $Checkout "rally/$file")
}
Copy-Item "$PSScriptRoot/*.svg" -Destination "$Checkout/rally"
Copy-Item "$PSScriptRoot/drizzle/*" -Destination "$Checkout/drizzle" -Recurse -Force
