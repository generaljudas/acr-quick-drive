# Developer timing test only. Preview by default. -Drive starts the local Hot Lap.
[CmdletBinding()]
param([switch]$Drive)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../app/Install.ps1"
. "$PSScriptRoot/../app/Catalog.ps1"
. "$PSScriptRoot/../app/Session.ps1"

function Get-TimingSelection($Catalog, [string]$Build) {
    $routes = @($Catalog.Stages | Where-Object {
        $_.World -cmatch '^ContourLidar[a-f0-9]{12}$' -and $_.Id -ceq ($_.World + 'FullForward') -and
        $_.Name -ceq 'FENCING/CONES TEST (Forward)' -and $_.LengthKm -gt 0 -and $_.LengthKm -le 0.1
    })
    if ($routes.Count -ne 1) { throw 'Expected one installed Contour FENCING/CONES TEST (Forward) under 100 m.' }
    Resolve-QDSelection $Catalog $Build $routes[0].Id SubaruImprezaS3 hotlap noon clear 0
}

function Wait-TimingResult($Selection, [string]$Backup, [string]$Save, [string]$Bridge, [string]$Id) {
    $observer = [QuickDrive.Rally.Observer]::new()
    $history = [QuickDrive.Rally.LocalResult[]]@()
    if ($Backup) { $history = [QuickDrive.Rally.LocalResults]::ReadHistory($Backup) }
    [void]$observer.Update($history)
    $end = [DateTime]::UtcNow.AddMinutes(15)
    $pending = $null
    while ([DateTime]::UtcNow -lt $end) {
        if ((Read-QDRequest $Bridge).id -cne $Id) { throw 'A different session has started.' }
        try {
            $rows = [QuickDrive.Rally.LocalResults]::Read($Save)
            $signature = ($rows | ForEach-Object { $_.Key }) -join ';'
            if ($signature -ceq $pending) {
                $new = $observer.Update($rows)
                if ($new.Length) {
                    if ($new.Length -ne 1 -or $new[0].Stage -cne $Selection.stage -or
                        $new[0].Car -cne $Selection.car -or $new[0].Weather -cne $Selection.weather) {
                        throw 'Multiple results or a different stage, car or weather. Review the timing window.'
                    }
                    return $new[0]
                }
            }
            $pending = $signature
        } catch [IO.IOException] { $pending = $null }
          catch [IO.InvalidDataException] { $pending = $null }
        Start-Sleep -Milliseconds 750
    }
    throw 'No new matching leaderboard record detected within 15 minutes.'
}

if ($MyInvocation.InvocationName -ne '.') {
    $install = Get-QuickDriveInstallation
    if (!$install.Ready) { throw $install.Detail }
    $catalog = Get-QuickDriveCatalog -GameRoot $install.GameDirectory -Build $install.Build -Bridge $install.Bridge -SavePath ''
    $s = Get-TimingSelection $catalog $install.Build
    if (!$Drive) { $s | ConvertTo-Json; return }

    Assert-QDGameClosed
    $exe = Join-Path $PSScriptRoot '..\dist\Contour Timing.exe'
    if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { $exe = (& "$PSScriptRoot/Build-Timing.ps1").FullName }
    [void][Reflection.Assembly]::LoadFrom($exe)
    $save = Join-Path $env:LOCALAPPDATA 'acr\Saved\SaveGames\PlayerDataSaveSlot.sav'
    [void][QuickDrive.Rally.LocalResults]::ReadHistory($save)
    Write-Host 'Local timing test | FENCING/CONES | Subaru Impreza S3 | Noon | Clear | Dry'
    Start-Process -FilePath $exe -ArgumentList $s.stage -WindowStyle Normal
    $run = Start-QDLaunch $s.stage $s.car $s.mode $true $s.time_of_day $s.weather $s.wetness_percent
    try {
        do {
            Start-Sleep -Milliseconds 400
            $state = Get-QDState $run.Bridge $run.Request
        } while ($state.state -in 'waiting','setup','starting')
        if ($state.state -ne 'park') { throw $state.detail }
    } finally { Close-QDLaunch $run }
    Write-Host 'Service park confirmed. Finish once and compare the results screen with the timing window.'
    $row = Wait-TimingResult $s $run.Request.profile_backup $save $run.Bridge $run.Request.id
    Write-Host ('New local result | Driving {0} ms + penalty {1} ms = total {2} ms' -f $row.TimeMs,$row.PenaltyMs,$row.TotalMs)
    Write-Host 'No score submitted.'
}
