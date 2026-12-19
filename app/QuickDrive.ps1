[CmdletBinding()]
param(
    [ValidateSet('UI','Catalog','Preview','Start','Status','Cancel','InstalledStages','MenuStatus','MergeMenu','UninstallPlan','Uninstall','RecoverUninstall')][string]$Action = 'UI',
    [string]$Stage,
    [string]$Car,
    [ValidateSet('hotlap','freedrive')][string]$Mode = 'hotlap',
    [ValidateSet('default','morning','noon','evening','night')][string]$TimeOfDay = 'default',
    [string]$Weather = 'default',
    [string]$Wetness = 'default',
    [string]$Snow = 'default',
    [switch]$KeepLogos,
    [string]$RequestId,
    [string]$PlanId,
    [string]$Approval,
    [switch]$CheckForm
)
$ErrorActionPreference = 'Stop'
if ($Action -ne 'UI' -or $CheckForm) {
    [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
}
. (Join-Path $PSScriptRoot 'Install.ps1')
. (Join-Path $PSScriptRoot 'Catalog.ps1')
. (Join-Path $PSScriptRoot 'Session.ps1')
. (Join-Path $PSScriptRoot 'Stages.ps1')

function Write-QDJson($Value) { $Value | ConvertTo-Json -Depth 6 -Compress }

try {
    if ($Action -eq 'UI') {
        . (Join-Path $PSScriptRoot 'RuntimeArchive.ps1')
        . (Join-Path $PSScriptRoot 'SetupWindow.ps1')
        . (Join-Path $PSScriptRoot 'Window.ps1')
        . (Join-Path $PSScriptRoot 'StagesWindow.ps1')
        . (Join-Path $PSScriptRoot 'RecoveryWindow.ps1')
        Show-QDWindow -CheckForm:$CheckForm
    } elseif ($Action -eq 'Start') {
        $run = Start-QDLaunch $Stage $Car $Mode.ToLowerInvariant() (!$KeepLogos) $TimeOfDay.ToLowerInvariant() $Weather.ToLowerInvariant() $Wetness.ToLowerInvariant() -Snow $Snow.ToLowerInvariant()
        try {
            Write-QDJson @{id=$run.Request.id; state='launching'; detail='Starting ACR through Steam.'}
            $last = ''
            do {
                $state = Get-QDState $run.Bridge $run.Request
                $message = Write-QDJson $state
                if ($message -cne $last) { Write-Output $message; $last=$message }
                if ($state.state -in 'park','error','expired','cancelled') { break }
                Start-Sleep -Milliseconds 400
            } while ($true)
        } finally { Close-QDLaunch $run }
        if ($state.state -ne 'park') { exit 2 }
    } else {
        $install = Get-QuickDriveInstallation
        switch ($Action) {
            { $_ -in 'MenuStatus','MergeMenu' } {
                if (!$install.GameDirectory) { throw $install.Detail }
                . (Join-Path $PSScriptRoot 'MenuMerge.ps1')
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
                    Write-QDJson @{state='preview'; selection=$selection; skip_logos=(!$KeepLogos); adapter_ready=$install.Ready}
                }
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
    exit 1
}
