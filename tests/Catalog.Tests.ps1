# Run in Windows PowerShell. Fixtures use synthetic metadata and a private temp folder.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
. (Join-Path $PSScriptRoot '../app/Catalog.ps1')

function Assert-QuickDriveTest ([bool]$Condition, [string]$Message) {
    if (!$Condition) { throw $Message }
}

$temp = [IO.Directory]::CreateDirectory((Join-Path ([IO.Path]::GetTempPath()) ('QuickDriveCatalog-' + [guid]::NewGuid().ToString('N'))))
try {
    $mods = [IO.Directory]::CreateDirectory((Join-Path $temp.FullName 'acr/Content/Paks/~mods'))
    $user = Join-Path $temp.FullName 'user'
    $catalogs = [IO.Directory]::CreateDirectory((Join-Path $user 'catalogs'))
    $save = Join-Path $temp.FullName 'fixture.sav'
    $argsForCatalog = @{GameRoot=$temp.FullName; Build='26756580'; DataPath=$user; SavePath=$save}
    $stock = Get-QuickDriveCatalog @argsForCatalog
    Assert-QuickDriveTest ($stock.Stages.Count -eq 60 -and $stock.Cars.Count -eq 20) 'Stock catalog size changed.'
    $specs = Read-QuickDriveCatalogFile (Join-Path $PSScriptRoot '../app/CarSpecs.json')
    $images = Get-Content -LiteralPath (Join-Path $PSScriptRoot '../preview/cars.txt')
    $roads = Get-Content -LiteralPath (Join-Path $PSScriptRoot '../preview/stock.txt')
    foreach ($vehicle in $stock.Cars) {
        $spec = $specs.($vehicle.Id)
        Assert-QuickDriveTest ($spec.hp -gt 0 -and $spec.kg -gt 0 -and $spec.drive -in 'Front','Rear','Four' -and
            $spec.gears -match '^(Manual|Sequential)' -and @($images -like "$($vehicle.Id).car *").Count -eq 1) 'Missing vehicle details.'
    }
    foreach ($track in $stock.Stages) {
        foreach ($kind in 'photo','route') {
            Assert-QuickDriveTest (@($roads -like "$($track.Id).$kind *").Count -eq 1) 'Missing stage preview.'
        }
    }
    Assert-QuickDriveTest (@($stock.Stages | Where-Object { $_.LengthKm -le 0 }).Count -eq 0) 'A stock variant has no positive distance.'
    Assert-QuickDriveTest (($stock.Stages | Where-Object Id -ceq 'AlsaceS2MunsterShort1Reverse').LengthKm -eq 6.8) 'Wrong reverse cut distance.'
    Assert-QuickDriveTest ($stock.Cars.Id -ccontains 'CitroenXsaraWRC') 'Missing stock car.'
    Assert-QuickDriveTest ($stock.Stages.Id -ccontains 'SwedenS3FredriksbergCu1Reverse') 'Missing exact reverse variant ID.'
    Assert-QuickDriveTest (($stock.Stages | Where-Object Id -ceq 'WelesS4HafrenSouthFullForward').World -ceq 'WalesS4HafrenSouth') 'Incorrect Welsh world ID.'

    $toc = Join-Path $mods.FullName 'test-menu.utoc'
    [IO.File]::WriteAllBytes($toc, [byte[]](17, 9))
    [IO.File]::WriteAllBytes([IO.Path]::ChangeExtension($toc,'.ucas'), [byte[]](0))
    $descriptor = @{
        schema=1; build='26756580'; provider=[IO.Path]::GetFileName($toc); sha256=(Get-FileHash $toc).Hash
        stages=@(
            @{id='TestRouteFullForward'; name='Test route'; region='Test'; world='TestRoute'; length_km=6.25}
            @{id='Invalid/Row'; name='Malformed'; region='Test'; world='TestRoute'}
            @{id='WelesS4HafrenSouthFullForward'; name='Duplicate'; region='Test'; world='WrongWorld'}
        )
        cars=@(@{id='UnknownCar';name='Unknown Car'})
    }
    $spec = Join-Path $catalogs.FullName 'test.json'
    [IO.File]::WriteAllText($spec, ($descriptor | ConvertTo-Json -Depth 4))
    $stream = [IO.MemoryStream]::new()
    $writer = [IO.BinaryWriter]::new($stream)
    try {
        foreach ($id in 'TestRouteFullForward','CitroenXsaraWRC') {
            $bytes = [Text.Encoding]::ASCII.GetBytes($id + [char]0)
            $writer.Write([int]$bytes.Length)
            $writer.Write($bytes)
        }
        $writer.Write([int]1)
        $key = [Text.Encoding]::ASCII.GetBytes('/Script/acr.WeatherOptions/StartingTime' + [char]0)
        $writer.Write([int]$key.Length)
        $writer.Write($key)
        $writer.Flush()
        [IO.File]::WriteAllBytes($save, $stream.ToArray())
    } finally { $writer.Dispose(); $stream.Dispose() }
    $custom = Get-QuickDriveCatalog @argsForCatalog
    Assert-QuickDriveTest ($custom.Stages.Count -eq 61 -and $custom.Cars.Count -eq 20) 'The catalog accepted invalid or duplicate entries.'
    Assert-QuickDriveTest (($custom.Stages | Where-Object Id -ceq 'TestRouteFullForward').LengthKm -eq 6.25) 'Descriptor distance missing.'
    $invalidRows = @{}; Add-QuickDriveCatalogStage $invalidRows 'InvalidLength' 'Invalid length' 'TestRoute' 'Test' -1
    Assert-QuickDriveTest ($null -eq $invalidRows.InvalidLength.LengthKm) 'Invalid distance accepted.'
    Assert-QuickDriveTest ($custom.Saved.Stage -ceq 'TestRouteFullForward' -and $custom.Saved.Car -ceq 'CitroenXsaraWRC') 'The saved selection was not recognized.'
    Assert-QuickDriveTest (($custom.Stages | Where-Object Id -ceq 'WelesS4HafrenSouthFullForward').World -ceq 'WalesS4HafrenSouth') 'A descriptor replaced a stock row.'

    $descriptor.stages[0].Remove('length_km')
    [IO.File]::WriteAllText($spec, ($descriptor | ConvertTo-Json -Depth 4))
    $audit = @{}
    $audit[$descriptor.sha256.ToLowerInvariant()] = @{TestRouteFullForward=6.31}
    [IO.File]::WriteAllText((Join-Path $user 'stage-lengths.json'), ($audit | ConvertTo-Json -Depth 4))
    $legacy = Get-QuickDriveCatalog @argsForCatalog
    Assert-QuickDriveTest (($legacy.Stages | Where-Object Id -ceq 'TestRouteFullForward').LengthKm -eq 6.31) 'Legacy descriptor did not use the matching provider distance.'

    $group = [IO.Directory]::CreateDirectory((Join-Path $mods.FullName 'Stages/Contour Community Stages'))
    $nestedToc = Join-Path $group.FullName $descriptor.provider
    $nestedPayload = [IO.Path]::ChangeExtension($nestedToc,'.ucas')
    Move-Item -LiteralPath $toc -Destination $nestedToc
    $incomplete = Get-QuickDriveCatalog @argsForCatalog
    Assert-QuickDriveTest ($incomplete.Stages.Count -eq 60) 'A grouped provider borrowed a loose payload.'
    Copy-Item -LiteralPath ([IO.Path]::ChangeExtension($toc,'.ucas')) -Destination $nestedPayload
    $grouped = Get-QuickDriveCatalog @argsForCatalog
    Assert-QuickDriveTest ($grouped.Stages.Count -eq 61 -and $grouped.Saved.Stage -ceq 'TestRouteFullForward') 'Grouped stage missing.'
    Copy-Item -LiteralPath $nestedToc -Destination $toc
    $duplicate = Get-QuickDriveCatalog @argsForCatalog
    Assert-QuickDriveTest ($duplicate.Stages.Count -eq 60) 'Ambiguous provider accepted.'
    Remove-Item -LiteralPath $nestedToc
    Remove-Item -LiteralPath $nestedPayload

    # Mix a loose mod, a manually organized stage, Setup's group and another
    # author's nested mod. The launcher's own merged tables supply no choices.
    $locations = @{
        Manual='Stages'
        Contour='Stages/Contour Community Stages'
        Foreign='Stages/Another author/Route [1]'
        Merged='AcrLauncher Merged Tables'
    }
    foreach ($key in $locations.Keys) {
        $folder = [IO.Directory]::CreateDirectory((Join-Path $mods.FullName $locations[$key]))
        $menu = Join-Path $folder.FullName "$key.utoc"
        [IO.File]::WriteAllText($menu, $key)
        [IO.File]::WriteAllText([IO.Path]::ChangeExtension($menu,'.ucas'), 'data')
        if ($key -eq 'Merged') { continue }
        $entry = @{
            schema=1; build='26756580'; provider="$key.utoc"; sha256=(Get-FileHash -LiteralPath $menu).Hash
            stages=@(@{id="$($key)Full"; name=$key; region='Test'; world=$key})
        }
        [IO.File]::WriteAllText((Join-Path $catalogs.FullName "$key.json"), ($entry | ConvertTo-Json -Depth 4))
    }
    $mixed = Get-QuickDriveCatalog @argsForCatalog
    Assert-QuickDriveTest ($mixed.Stages.Count -eq 64 -and $mixed.Saved.Stage -ceq 'TestRouteFullForward') 'Mixed layout broke loose stages.'
    foreach ($id in 'ManualFull','ContourFull','ForeignFull') {
        Assert-QuickDriveTest ($mixed.Stages.Id -ccontains $id) "Missing stage $id."
    }
    Assert-QuickDriveTest (!(Get-QuickDriveMenuIndex $mods.FullName).Flat) 'Nested packages eligible for flat bridge cache.'

    if ($env:OS -eq 'Windows_NT') {
        $otherGame = Join-Path $temp.FullName 'junction-game'
        $paks = [IO.Directory]::CreateDirectory((Join-Path $otherGame 'acr/Content/Paks'))
        $mount = Join-Path $paks.FullName '~mods'
        $child = Join-Path $mods.FullName 'extra-link'
        $outside = [IO.Directory]::CreateDirectory((Join-Path $temp.FullName 'outside'))
        Copy-Item -LiteralPath $toc -Destination $outside.FullName
        try {
            [void](New-Item -ItemType Junction -Path $mount -Target $mods.FullName)
            [void](New-Item -ItemType Junction -Path $child -Target $outside.FullName)
            $viaLink = Get-QuickDriveCatalog -GameRoot $otherGame -Build '26756580' -DataPath $user -SavePath $save
            Assert-QuickDriveTest ($viaLink.Stages.Count -eq 64) 'Root junction skipped or linked child traversed.'
        } finally {
            foreach ($link in $child,$mount) {
                if ([IO.Directory]::Exists($link)) { [IO.Directory]::Delete($link) }
            }
        }
    }

    $manual = Join-Path $mods.FullName 'Stages/Manual'
    [IO.File]::WriteAllText("$manual.utoc", 'changed')
    [IO.File]::WriteAllText((Join-Path $group.FullName 'Contour.ucas'), '')
    $partial = Get-QuickDriveCatalog @argsForCatalog
    Assert-QuickDriveTest ($partial.Stages.Count -eq 62 -and $partial.Stages.Id -ccontains 'ForeignFull') 'Bad packages affected independent providers.'
    foreach ($key in 'Manual','Contour','Foreign') {
        Remove-Item -LiteralPath (Join-Path $catalogs.FullName "$key.json")
    }

    $workshop = Join-Path $temp.FullName 'portable-workshop'
    $bundledLauncher = [IO.Directory]::CreateDirectory((Join-Path $workshop 'quick-drive'))
    $modEntry = [IO.Directory]::CreateDirectory((Join-Path $workshop 'launcher'))
    $releases = [IO.Directory]::CreateDirectory((Join-Path $workshop 'releases'))
    [IO.File]::WriteAllText((Join-Path $modEntry.FullName 'StageWorkshop.ps1'),'# local fixture')
    [IO.File]::WriteAllText((Join-Path $workshop 'Workshop.ps1'),'# local fixture')
    Assert-QuickDriveTest ((Find-QDWorkshop $user $bundledLauncher.FullName) -eq $workshop) 'The bundled Quick Drive did not find Stage Workshop in its parent folder.'
    [IO.File]::WriteAllText((Join-Path $user 'workshop-location.txt'),$workshop)
    Move-Item -LiteralPath $spec -Destination (Join-Path $releases.FullName 'ajo-quickdrive.json')
    $fromWorkshop = Get-QuickDriveCatalog @argsForCatalog
    Assert-QuickDriveTest ($fromWorkshop.Stages.Count -eq 61 -and $fromWorkshop.Stages.Id -ccontains 'TestRouteFullForward') 'The Workshop release descriptor was not read.'
    [IO.File]::WriteAllBytes($toc, [byte[]](17, 10))
    $stale = Get-QuickDriveCatalog @argsForCatalog
    Assert-QuickDriveTest ($stale.Stages.Count -eq 60 -and !$stale.Saved.Stage) 'A stale stage package was accepted.'
    Write-Output 'Catalog checks passed.'
} finally {
    # Remove only the named fixture directory created by this invocation.
    $resolved = [IO.Path]::GetFullPath($temp.FullName)
    if ([IO.Path]::GetDirectoryName($resolved) -eq [IO.Path]::GetTempPath().TrimEnd('\','/') -and
        [IO.Path]::GetFileName($resolved) -match '^QuickDriveCatalog-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
