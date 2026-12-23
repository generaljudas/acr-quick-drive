[CmdletBinding()]
param(
    [ValidateSet('UI','Catalog','Preview','Start','RallyStart','RallyReady','RallyNext','Weekend','Status','Cancel','InstalledStages','MenuStatus','MergeMenu','UninstallPlan','Uninstall','RecoverUninstall')][string]$Action = 'UI',
    [string]$Stage,
    [string]$Car,
    [ValidateSet('hotlap','freedrive')][string]$Mode = 'hotlap',
    [ValidateSet('default','morning','noon','evening','night')][string]$TimeOfDay = 'default',
    [string]$Weather = 'default',
    [string]$Wetness = 'default',
    [string]$Snow = 'default',
    [switch]$KeepLogos,
    [string]$Calendar,
    [string]$RequestId,
    [string]$PlanId,
    [string]$Approval,
    [switch]$CheckForm
)
$ErrorActionPreference = 'Stop'
if (($Action -ne 'UI' -or $CheckForm) -and !('QuickDriveScripts' -as [type])) {
    [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
}
foreach ($moduleName in 'Install.ps1','Catalog.ps1','Session.ps1','Stages.ps1') {
    if ('QuickDriveScripts' -as [type]) { . ([QuickDriveScripts]::Load($moduleName)) }
    else { . (Join-Path $PSScriptRoot $moduleName) }
}

function Write-QDJson($Value) { $Value | ConvertTo-Json -Depth 6 -Compress }

try {
    if ($Action -eq 'UI') {
        foreach ($moduleName in 'RuntimeArchive.ps1','SetupWindow.ps1','Window.ps1','StagesWindow.ps1','RecoveryWindow.ps1') {
            if ('QuickDriveScripts' -as [type]) { . ([QuickDriveScripts]::Load($moduleName)) }
            else { . (Join-Path $PSScriptRoot $moduleName) }
        }
        Show-QDWindow -CheckForm:$CheckForm
    } elseif ($Action -in 'Start','RallyStart','RallyNext','Weekend') {
        if (($Action -eq 'Weekend') -ne [bool]$Calendar) { throw 'Calendar required for Weekend only.' }
        if ($Action -eq 'RallyNext' -and !$RequestId) { throw 'Missing previous request ID.' }
        $parent = if ($Action -eq 'RallyNext') { $RequestId } else { '' }
        $run = Start-QDLaunch $Stage $Car $Mode.ToLowerInvariant() (!$KeepLogos) $TimeOfDay.ToLowerInvariant() $Weather.ToLowerInvariant() $Wetness.ToLowerInvariant() -Snow $Snow.ToLowerInvariant() -Rally:($Action -in 'RallyStart','RallyNext') -PreviousId $parent -Calendar $Calendar
        try {
            Write-QDJson @{id=$run.Request.id; state='launching'; detail=$(if ($parent) {'Continuing in ACR.'} else {'Starting ACR through Steam.'})}
            $last = ''
            do {
                $state = Get-QDState $run.Bridge $run.Request
                $message = Write-QDJson $state
                if ($message -cne $last) { Write-Output $message; $last=$message }
                if ($state.state -in 'park','error','expired','cancelled') { break }
                Start-Sleep -Milliseconds 400
            } while ($true)
        } finally { Close-QDLaunch $run }
        if ($state.state -ne 'park') {
            if ('QuickDriveScripts' -as [type]) { $global:QDExitCode = 2; return }
            exit 2
        }
    } else {
        $install = Get-QuickDriveInstallation
        switch ($Action) {
            { $_ -in 'MenuStatus','MergeMenu' } {
                if (!$install.GameDirectory) { throw $install.Detail }
                if ('QuickDriveScripts' -as [type]) { . ([QuickDriveScripts]::Load('MenuMerge.ps1')) }
                else { . (Join-Path $PSScriptRoot 'MenuMerge.ps1') }
                Write-QDJson (Invoke-QDMenuMerge -GameRoot $install.GameDirectory -Build $install.Build -Check:($Action -eq 'MenuStatus'))
            }
            'InstalledStages' {
                if (!$install.GameDirectory) { throw $install.Detail }
                Write-QDJson (Get-QuickDriveInstalledStages -GameRoot $install.GameDirectory -Build $install.Build -Bridge $install.Bridge)
            }
            { $_ -in 'UninstallPlan','Uninstall','RecoverUninstall' } {
                if (!$install.GameDirectory) { throw $install.Detail }
                $operation = @{UninstallPlan='plan';Uninstall='apply';RecoverUninstall='recover'}[$Action]
                Write-QDJson (Invoke-QDStageService -Action $operation -Stage $Stage -PlanId $PlanId -Approval $Approval -GameRoot $install.GameDirectory)
            }
            { $_ -in 'Catalog', 'Preview' } {
                if (!$install.GameDirectory) { throw $install.Detail }
                $catalog = Get-QuickDriveCatalog -GameRoot $install.GameDirectory -Build $install.Build -Bridge $install.Bridge
                if ($Action -eq 'Catalog') {
                    foreach ($row in $catalog.Stages) {
                        $row | Add-Member -NotePropertyName snow_allowed -NotePropertyValue (Test-QDSnowAllowed $row.World $install.Build)
                        $row | Add-Member -NotePropertyName weather -NotePropertyValue @(Get-QDWeatherOptions $row.World $install.Build)
                    }
                    Write-QDJson @{build=$install.Build; stages=$catalog.Stages; cars=$catalog.Cars; unregistered=$catalog.Unregistered;
                        snow_percent=@{min=0; max=100}; wetness_percent=@{min=0; max=100; weather_minimums=$script:QDMinWetness};
                        saved=$catalog.Saved; modes=@('hotlap','freedrive'); times=@($script:QDTimeLabels.Keys); adapter_ready=$install.Ready}
                } else {
                    $selection = Resolve-QDSelection $catalog $install.Build $Stage $Car $Mode.ToLowerInvariant() $TimeOfDay.ToLowerInvariant() $Weather.ToLowerInvariant() $Wetness.ToLowerInvariant() -Snow $Snow.ToLowerInvariant()
                    Write-QDJson @{state='preview'; selection=$selection; skip_logos=(!$KeepLogos); adapter_ready=$install.Ready;
                        native_weekend=($install.Ready -and !$install.NeedsSnowAdapter); rally_continuation=($install.Ready -and !$install.NeedsSnowAdapter)}
                }
            }
            'RallyReady' {
                Write-QDJson @{ready=(Test-QDRallyPark $install $RequestId)}
            }
            'Status' {
                $request = if ($install.Bridge) { Read-QDRequest $install.Bridge }
                Write-QDJson (Get-QDState $install.Bridge $request)
            }
            'Cancel' {
                if (!$install.Bridge) { throw $install.Detail }
                Write-QDJson (Stop-QDRequest $install.Bridge $RequestId)
            }
        }
    }
} catch {
    if ($Action -eq 'UI' -and !$CheckForm) { throw }
    Write-QDJson @{state='error';detail=$_.Exception.Message}
    if ('QuickDriveScripts' -as [type]) { $global:QDExitCode = 1; return }
    exit 1
}
