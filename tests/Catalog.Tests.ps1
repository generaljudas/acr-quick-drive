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
            @{id='TestRouteFullForward'; name='Test route'; region='Test'; world='TestRoute'; length_km=6.25; stock=$true}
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
    Assert-QuickDriveTest (@($custom.Stages | Where-Object Stock).Count -eq 60 -and
        !($custom.Stages | Where-Object Id -ceq 'TestRouteFullForward').Stock) 'A descriptor could mark a custom stage as stock.'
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
