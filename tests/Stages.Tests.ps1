# No installed game writes: synthetic catalogs, service manifests and mocked calls.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../app/Catalog.ps1')
. (Join-Path $PSScriptRoot '../app/Stages.ps1')
function Assert-StageTest([bool]$Condition,[string]$Message) {if (!$Condition) {throw $Message}}
function Assert-StageThrows([scriptblock]$Call,[string]$Message) {
    $threw=$false; try {& $Call | Out-Null} catch {$threw=$true}
    Assert-StageTest $threw $Message
}
$fixture=Join-Path ([IO.Path]::GetTempPath()) ('QuickDriveStages-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($fixture)
try {
    try {
        Get-QDStageProvider -Root $fixture -DataPath $fixture | Out-Null
        throw 'A clean launcher found an unexpected service.'
    } catch [IO.FileNotFoundException] {
        Assert-StageTest ($_.Exception.Message -like '*optional Contour*') 'Missing-service guidance was unclear.'
    }
    $provider=Join-Path $fixture 'providers/contour'
    [void][IO.Directory]::CreateDirectory((Join-Path $provider 'runtime/python'))
    [IO.File]::WriteAllText((Join-Path $provider 'stage_management.py'),'# fixture')
    [IO.File]::WriteAllText((Join-Path $provider 'runtime/python/python.exe'),'not executable')
    $files=@{}
    foreach ($rel in @('stage_management.py','runtime/python/python.exe')) {$files[$rel]=(Get-FileHash (Join-Path $provider $rel)).Hash.ToLowerInvariant()}
    $manifest=@{format='acr-stage-manager-package/1';provider=@{id='contour-lidar';protocol='contour-stage-management/1';python='runtime/python/python.exe';script='stage_management.py'};files=$files}
    $manifestPath=Join-Path $provider 'SERVICE-MANIFEST.json'
    [IO.File]::WriteAllText($manifestPath,($manifest|ConvertTo-Json -Depth 5))
    $valid=Get-QDStageProvider -Root $fixture
    Assert-StageTest ($valid.Root -eq $provider) 'Bundled service not resolved.'
    [IO.File]::WriteAllText((Join-Path $provider 'stage_management.py'),'changed')
    Assert-StageThrows {Get-QDStageProvider -Root $fixture} 'Changed service executed after first validation.'
    [IO.File]::WriteAllText((Join-Path $provider 'stage_management.py'),'# fixture')
    $manifest.files['../outside.py']='0'*64
    [IO.File]::WriteAllText($manifestPath,($manifest|ConvertTo-Json -Depth 5))
    Assert-StageThrows {Get-QDStageProvider -Root $fixture} 'Escaping service path accepted.'
    $manifest.files.Remove('../outside.py')
    [IO.File]::WriteAllText($manifestPath,($manifest|ConvertTo-Json -Depth 5))
    $mods=Join-Path $fixture 'acr/Content/Paks/~mods'
    [void][IO.Directory]::CreateDirectory($mods)
    $user=Join-Path $fixture 'user'
    [void][IO.Directory]::CreateDirectory((Join-Path $user 'catalogs'))
    [IO.File]::WriteAllText((Join-Path $mods 'fixture.utoc'),'menu')
    [IO.File]::WriteAllText((Join-Path $mods 'fixture.ucas'),'data')
    $descriptor=@{schema=1;build='26756580';provider='fixture.utoc';sha256=(Get-FileHash (Join-Path $mods 'fixture.utoc')).Hash;
        stages=@(@{id='UnmanagedFullForward';world='Unmanaged';name='Original mod';region='Test'},
            @{id='ContourLidar111111111111FullForward';world='ContourLidar111111111111';name='One';region='Test'})}
    [IO.File]::WriteAllText((Join-Path $user 'catalogs/fixture.json'),($descriptor|ConvertTo-Json -Depth 6))
    function Invoke-QDStageService {
        @{stages=@(@{id='lidar-111111111111';world='ContourLidar111111111111';name='One';bytes=500;can_uninstall=$true;reason='';build='26756580';destination=$mods},
            @{id='lidar-222222222222';world='ContourLidar222222222222';name='Different game';bytes=500;can_uninstall=$true;reason='';build='other';destination=$mods});pending=@()}
    }
    $result=Get-QuickDriveInstalledStages -GameRoot $fixture -Build '26756580' -DataPath $user
    Assert-StageTest ($result.Stages.Count -eq 2) 'Stock, duplicate or wrong-game stage shown.'
    Assert-StageTest (($result.Stages|Where-Object World -eq 'ContourLidar111111111111').CanUninstall) 'Managed stage removal unavailable.'
    Assert-StageTest (!(($result.Stages|Where-Object World -eq 'Unmanaged').CanUninstall)) 'Unmanaged track is removable.'
    function Invoke-QDStageService {throw 'Fixture service unavailable'}
    $result=Get-QuickDriveInstalledStages -GameRoot $fixture -Build '26756580' -DataPath $user
    Assert-StageTest (@($result.Stages|Where-Object CanUninstall).Count -eq 0) 'Unavailable service leaves an active removal.'
    Assert-StageTest ($result.ServiceError -eq 'Fixture service unavailable') 'Service failure hidden.'
    function Invoke-QDStageService {throw [IO.FileNotFoundException]::new('Optional service is absent')}
    $result=Get-QuickDriveInstalledStages -GameRoot $fixture -Build '26756580' -DataPath $user
    Assert-StageTest ($result.ServiceMissing -and $result.Stages.Count -eq 2) 'Optional service loss hid installed stages.'
    . (Join-Path $PSScriptRoot '../app/Stages.ps1')
    Assert-StageThrows {Invoke-QDStageService -Action plan -Stage 'stock' -Provider $valid} 'Stock identity accepted.'
    Assert-StageThrows {Invoke-QDStageService -Action apply -PlanId ('a'*24) -Approval ('b'*24) -Provider $valid} 'Mismatched approval accepted.'
    Write-Output 'Stage manager checks passed: package integrity, scope, catalog merging, protected tracks, failed service and exact approval.'
} finally {
    $resolved=[IO.Path]::GetFullPath($fixture)
    if ([IO.Path]::GetDirectoryName($resolved) -eq [IO.Path]::GetTempPath().TrimEnd('\','/') -and
        [IO.Path]::GetFileName($resolved) -match '^QuickDriveStages-[0-9a-f]{32}$') {Remove-Item -LiteralPath $resolved -Recurse -Force}
}
