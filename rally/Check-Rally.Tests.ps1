$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Check-Rally.ps1"
$event = Read-QuickDriveCatalogFile "$PSScriptRoot/christmas.json"
$pins = Read-QuickDriveCatalogFile "$PSScriptRoot/stage-files.json"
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
    # Exercise two new releases without committing unfinished stages to the event.
    $originalCount = $event.stages.Count
    foreach ($i in 4,5) {
        $key = 'abcdef12345' + $i
        $slug = "fixture-$i"
        $event.stages += [pscustomobject]@{slug=$slug;name="Test $i";edition=$i;km=3.5;world="ContourLidar$key"
            time='night';clock='23:00';weather='storm';wetness=75;snow=0}
        $files = [ordered]@{}
        foreach ($ext in 'pak','utoc','ucas') {
            $files["pakchunk99-ContourLidarWorld${key}ffffaaaa_9_P.$ext"] = '1'*64
            $files["pakchunk99-ContourPaintLidar${key}_$(81+$i)_P.$ext"] = '2'*64
        }
        $pins | Add-Member -NotePropertyName $slug -NotePropertyValue ([pscustomobject]$files)
    }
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
    if ($checks.Count -ne $originalCount+2 -or $checks.matched -contains $false) { throw 'Rejected matching stages.' }
    $catalog = Get-QuickDriveCatalog -GameRoot $root -Build $game.Build -DataPath $root -SavePath ''
    foreach ($carId in $event.cars.id) {
        $selections = (Get-RallyCheck $game $catalog $event $pins $carId).selection
        if (($selections.start_clock -join ',') -cne ($event.stages.clock -join ',') -or
            ($selections.weather -join ',') -cne ($event.stages.weather -join ',') -or
            ($selections.wetness_percent -join ',') -cne ($event.stages.wetness -join ',') -or
            ($selections.snow_percent -join ',') -cne ($event.stages.snow -join ',') -or
            ($selections.car -cne $carId) -or ($selections.mode -cne 'hotlap')) { throw 'Bad launch settings.' }
    }
    [IO.File]::WriteAllText("$mods/pakchunk99-ContourPaintLidar83d59aac2cc7_82_P.pak", 'old')
    [IO.File]::WriteAllText($path, 'changed')
    $after = @(Test-RallySelection)
    if ($after[0].matched -or $after[-1].matched -or @($after | Where-Object matched).Count -ne $originalCount) {
        throw 'Edition check failed.'
    }
    [IO.File]::WriteAllText($toc, 'invalidated')
    if ((Test-RallySelection).matched -contains $true) { throw 'Menu check failed.' }
    'Rally fixture passed.'
} finally {
    if ([IO.Path]::GetFullPath($root) -like "$([IO.Path]::GetTempPath())RallyFixture-*") {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
