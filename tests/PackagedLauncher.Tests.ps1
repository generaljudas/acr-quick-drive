# Run in a fresh Windows PowerShell process against a disposable extraction.
param([Parameter(Mandatory)][string]$Root, [switch]$ExpectFirstRun)
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path -LiteralPath $Root).Path
$exe = Join-Path $Root 'Quick Drive.exe'
if (Get-ChildItem -LiteralPath $Root -Recurse -Filter '*.ps1') { throw 'Loose scripts in Windows ZIP' }

# Exercise the same embedded dependencies in both worker runspaces.
[void][Reflection.Assembly]::LoadFrom($exe)
. ([QuickDriveScripts]::Load('StagesWindow.ps1'))
. ([QuickDriveScripts]::Load('MenuMerge.ps1'))
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('QuickDriveEmbedded-' + [Guid]::NewGuid().ToString('N'))
$previousLocal = $env:LOCALAPPDATA
$previousData = $env:CONTOUR_DATA
$previousGame = $env:CONTOUR_GAME_ROOT
$previousLab = $env:ACR_STAGE_LAB
$env:ACR_STAGE_LAB = $null
try {
    $env:LOCALAPPDATA = $fixture
    [void][IO.Directory]::CreateDirectory((Join-Path $fixture 'acr/Content/Paks/~mods'))
    $game = [pscustomobject]@{ GameDirectory=$fixture; Build='26756580'; Bridge='' }
    # No other Contour installation or registration is present in this profile.
    . ([QuickDriveScripts]::Load('Stages.ps1'))
    $provider = Get-QDStageProvider
    if (!$provider.PermanentUninstall -or $provider.Root -ne (Join-Path $Root 'providers\contour')) {
        throw 'Bundled Stage Manager unavailable'
    }
    $env:CONTOUR_DATA = Join-Path $fixture 'workspace'
    $env:CONTOUR_GAME_ROOT = $fixture
    & $provider.Executable -I -B -c "import project,stage_management_menu,new_stage_menu,loading_screens,bootstrap"
    if ($LASTEXITCODE) { throw 'Stage Manager could not load the menu reader' }
    $scan = New-QDInstalledStagesScan $game
    try {
        $rows = $scan.Worker.EndInvoke($scan.Read)
        if ($rows.Count -ne 1 -or $rows[0].ServiceMissing -or $rows[0].ServiceError -or $rows[0].Stages.Count) {
            throw 'Unexpected stage scan result'
        }
    } finally { $scan.Worker.Dispose() }
    $game.Build = 'unsupported'
    $menu = Start-QDAutomaticMenu $game 'fixture'
    try {
        $result = $menu.Worker.EndInvoke($menu.Read)
        if ($result.State -ne 'Deferred') { throw 'Unexpected menu result' }
    } catch {
        if ($_.Exception.GetBaseException().Message -notlike '*requires ACR build*') { throw }
    } finally { $menu.Worker.Dispose() }
} finally {
    $env:LOCALAPPDATA = $previousLocal
    $env:CONTOUR_DATA = $previousData
    $env:CONTOUR_GAME_ROOT = $previousGame
    $env:ACR_STAGE_LAB = $previousLab
    [IO.Directory]::Delete($fixture, $true)
}

# Simulate Explorer propagating a download's Internet zone to the files.
Get-ChildItem -LiteralPath $Root -Recurse -File | ForEach-Object {
    Set-Content -LiteralPath $_.FullName -Stream Zone.Identifier -Value "[ZoneTransfer]`r`nZoneId=3"
}
$previousPolicy = $env:PSExecutionPolicyPreference
try {
    foreach ($policy in 'RemoteSigned','Restricted') {
        $env:PSExecutionPolicyPreference = $policy
        $form = & $exe -CheckForm | ConvertFrom-Json
        if ($LASTEXITCODE -or !$form.button) { throw "Packaged launch failed under $policy" }
        if ($ExpectFirstRun -and ($form.button -ne 'Locate ACR...' -or !$form.enabled)) {
            throw 'Unexpected first-run form'
        }
        Write-Output "$policy - $($form.button), $($form.stages) stages"
    }
    $preview = & $exe -Action Preview -Stage MissingFixtureStage -Car MissingFixtureCar | ConvertFrom-Json
    if ($LASTEXITCODE -ne 1 -or $preview.state -ne 'error' -or !$preview.detail) {
        throw 'Expected a JSON error and a failing exit code for an invalid preview'
    }
} finally { $env:PSExecutionPolicyPreference = $previousPolicy }

# The last native command intentionally failed. Report success only after checking its response.
exit 0
