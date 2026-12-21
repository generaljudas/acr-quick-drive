# Read-only rehearsal. Never write a request or touch a save.
[CmdletBinding()]
param([string]$GameFolder, [string]$Car = 'SubaruImprezaS3')

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../app/Game.ps1"
. "$PSScriptRoot/../app/Catalog.ps1"
. "$PSScriptRoot/../app/Session.ps1"

function Get-RallyCheck($Game, $Catalog, $Event, $Pins, [string]$CarId) {
    if ($Game.Build -cne $Event.build -or $Game.Build -cne '26756580') { throw 'Unsupported game build.' }
    if ($CarId -cnotin $Event.cars.id) { throw 'Choose an eligible rally car.' }
    $mods = Join-Path $Game.Paks '~mods'
    $installed = @(Get-ChildItem -LiteralPath $mods -File -Force -ErrorAction SilentlyContinue)
    foreach ($stage in $Event.stages) {
        $issues = [Collections.Generic.List[string]]::new()
        $selection = $null
        if ($stage.world -cnotmatch '^ContourLidar[a-f0-9]{12}$' -or $stage.time -ceq 'default' -or
            $stage.weather -ceq 'default' -or ($stage.wetness -isnot [int] -and $stage.wetness -isnot [long])) {
            throw 'Incomplete rally settings.'
        }
        $id = $stage.world + 'FullForward'
        $key = $stage.world.Substring(12)
        $edition = if ($stage.PSObject.Properties['edition']) { $stage.edition } else { $Event.edition }
        if ($edition -notmatch '^[1-9][0-9]{0,5}$') { throw 'Unsupported stage edition.' }
        $paint = 81 + [int]$edition
        $names = @($Pins.($stage.slug).PSObject.Properties.Name)
        $stems = @($names | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) } | Sort-Object -Unique)
        if ($names.Count -ne 6 -or $stems.Count -ne 2 -or
            "pakchunk99-ContourPaintLidar${key}_${paint}_P" -cnotin $stems) {
            throw 'Expected one world and one paint file set.'
        }
        foreach ($name in $names) {
            if ($name -cnotmatch "^pakchunk99-Contour(LidarWorld${key}[a-f0-9]{8}_9|PaintLidar${key}_${paint})_P\.(pak|utoc|ucas)$" -or
                $Pins.($stage.slug).$name -cnotmatch '^[a-f0-9]{64}$') {
                throw 'Unexpected stage file in the event manifest.'
            }
            $file = Join-Path $mods $name
            if (![IO.File]::Exists($file)) { $issues.Add("Missing $name") }
            elseif ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ine $Pins.($stage.slug).$name) {
                $issues.Add("Changed $name")
            }
        }
        foreach ($item in $installed) {
            if ($item.Name -match "Contour(LidarWorld|PaintLidar)$key" -and $item.Name -notin $names) {
                $issues.Add("Conflicting edition $($item.Name)")
            }
        }
        if ($id -cnotin $Catalog.Stages.Id) { $issues.Add('Stage missing from the verified Quick Drive catalog.') }
        else {
            $selection = Resolve-QDSelection $Catalog $Game.Build $id $CarId hotlap $stage.time $stage.weather $stage.wetness -Snow $stage.snow
            if ($selection.world -cne $stage.world -or $selection.start_clock -cne $stage.clock) {
                $issues.Add('Stage world or start time mismatch.')
            }
        }
        [pscustomobject]@{slug=$stage.slug; matched=($issues.Count -eq 0); issues=$issues.ToArray()
            selection=$(if ($issues.Count -eq 0) { $selection })}
    }
}

if ($MyInvocation.InvocationName -ne '.') {
    $game = if ($GameFolder) { Get-QdGameFromFolder $GameFolder } else { Find-QuickDriveGame }
    $catalog = Get-QuickDriveCatalog -GameRoot $game.GameDirectory -Build $game.Build -SavePath ''
    $event = Read-QuickDriveCatalogFile "$PSScriptRoot/christmas.json"
    $pins = Read-QuickDriveCatalogFile "$PSScriptRoot/stage-files.json"
    $checks = @(Get-RallyCheck $game $catalog $event $pins $Car)
    ConvertTo-Json -InputObject $checks -Depth 5
    if ($checks.matched -contains $false) { exit 1 }
}
