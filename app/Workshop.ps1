function Test-QDWorkshopRoot([string]$Path) {
    return $Path -and [IO.Directory]::Exists($Path) -and
        [IO.File]::Exists((Join-Path $Path 'launcher/StageWorkshop.ps1')) -and
        [IO.File]::Exists((Join-Path $Path 'Workshop.ps1'))
}

function Find-QDWorkshop {
    param([string]$DataPath=(Join-Path $env:LOCALAPPDATA 'CreatorRallyQuickDrive'),
          [string]$QuickDriveRoot=(Split-Path -Parent $PSScriptRoot))
    $roots = @()
    $saved = Join-Path $DataPath 'workshop-location.txt'
    if ([IO.File]::Exists($saved)) {
        try {
            if ((Get-Item -LiteralPath $saved).Length -lt 65536) {
                $roots += [IO.File]::ReadAllText($saved).Trim()
            }
        } catch [IO.IOException] { } catch [UnauthorizedAccessException] { }
    }
    $parent = Split-Path -Parent $QuickDriveRoot
    foreach ($base in @($QuickDriveRoot,$parent) | Where-Object {$_}) {
        $roots += $base
        foreach ($leaf in 'ACRStageWorkshop','ACR-Stage-Workshop','ACR-Stage-Workshop-main') {
            $roots += (Join-Path $base $leaf)
        }
    }
    foreach ($path in $roots) { if (Test-QDWorkshopRoot $path) { return [IO.Path]::GetFullPath($path) } }
}
