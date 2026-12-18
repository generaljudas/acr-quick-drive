$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Check-Rally.ps1"
$event = Read-QuickDriveCatalogFile "$PSScriptRoot/christmas.json"
$pins = Read-QuickDriveCatalogFile "$PSScriptRoot/edition-6.json"
$root = Join-Path ([IO.Path]::GetTempPath()) ('RallyFixture-' + [guid]::NewGuid().ToString('N'))
$game = [pscustomobject]@{Paks=(Join-Path $root 'acr/Content/Paks'); Build='26756580'}
$mods = Join-Path $game.Paks '~mods'
function Test-RallySelection {
    $catalog = Get-QuickDriveCatalog -GameRoot $root -Build $game.Build -DataPath $root -SavePath ''
    Get-RallyCheck $game $catalog $event $pins SubaruImprezaS3
}
try {
    [void][IO.Directory]::CreateDirectory($mods)
    [void][IO.Directory]::CreateDirectory("$root/catalogs")
    if ((Test-RallySelection).matched -contains $true) { throw 'Empty install passed.' }
    $toc = Join-Path $mods 'fixture.utoc'
    [IO.File]::WriteAllText($toc, 'menu')
    [IO.File]::WriteAllText("$mods/fixture.ucas", 'fixture')
    $rows = foreach ($stage in $event.stages) {
        foreach ($prop in $pins.($stage.slug).PSObject.Properties) {
            if ($prop.Value -cnotmatch '^[0-9a-f]{64}$') { throw 'Bad checksum.' }
            $path = Join-Path $mods $prop.Name
            [IO.File]::WriteAllText($path, $prop.Name)
            $prop.Value = (Get-FileHash -LiteralPath $path).Hash.ToLowerInvariant()
        }
        @{id=($stage.world+'FullForward'); name=$stage.name; world=$stage.world; region='Fixture'; length_km=$stage.km}
    }
    $spec = @{schema=1; build=$game.Build; provider='fixture.utoc'; sha256=(Get-FileHash $toc).Hash; stages=$rows}
    [IO.File]::WriteAllText("$root/catalogs/rally.json", ($spec | ConvertTo-Json -Depth 5))
    $checks = @(Test-RallySelection)
    if ($checks.Count -ne 3 -or $checks.matched -contains $false) { throw 'Rejected matching stages.' }
    $catalog = Get-QuickDriveCatalog -GameRoot $root -Build $game.Build -DataPath $root -SavePath ''
    foreach ($carId in $event.cars.id) {
        $selections = (Get-RallyCheck $game $catalog $event $pins $carId).selection
        if (($selections.start_clock -join ',') -cne '08:05,12:00,15:45' -or
            ($selections.weather -join ',') -cne 'clear,lightrain,heavyclouds' -or
            ($selections.wetness_percent -join ',') -cne '0,50,75' -or
            ($selections.car -cne $carId) -or ($selections.mode -cne 'hotlap')) { throw 'Bad launch settings.' }
    }
    [IO.File]::WriteAllText("$mods/pakchunk99-ContourPaintLidar83d59aac2cc7_82_P.pak", 'old')
    [IO.File]::WriteAllText($path, 'changed')
    if (((Test-RallySelection).matched -join ',') -ne 'False,True,False') { throw 'Edition check failed.' }
    [IO.File]::WriteAllText($toc, 'invalidated')
    if ((Test-RallySelection).matched -contains $true) { throw 'Menu check failed.' }
    'Rally fixture passed.'
} finally {
    if ([IO.Path]::GetFullPath($root) -like "$([IO.Path]::GetTempPath())RallyFixture-*") {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
