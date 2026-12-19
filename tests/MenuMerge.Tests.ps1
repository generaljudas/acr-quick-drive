# Synthetic folders only. Never invoke the real merger against a player's files.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../app/Game.ps1')
. (Join-Path $PSScriptRoot '../app/MenuMerge.ps1')
function Assert-MenuTest([bool]$Value,[string]$Message) { if (!$Value) { throw $Message } }
function Assert-MenuBlock([scriptblock]$Operation,[string]$Expected) {
    try { & $Operation | Out-Null }
    catch {
        if ($_.Exception.GetBaseException().Message -like $Expected) { return }
        throw
    }
    throw "Expected block: $Expected"
}

$fixture=Join-Path ([IO.Path]::GetTempPath()) ('QuickDriveMenuTest-'+[guid]::NewGuid().ToString('N'))
$game=Join-Path $fixture 'game'
$paks=Join-Path $game 'acr\Content\Paks'
$mods=Join-Path $fixture 'mounted'
$menu=Join-Path $mods 'AcrLauncher Merged Tables'
$test=@{Calls=0; Fail=$false}
try {
    foreach ($path in $paks,$mods,$menu) { [void][IO.Directory]::CreateDirectory($path) }
    $original=Join-Path $mods 'Stage.utoc'
    [IO.File]::WriteAllText($original,'original')
    [IO.File]::WriteAllText((Join-Path $paks 'global.utoc'),'index')
    [IO.File]::WriteAllText((Join-Path $paks 'pakchunk1-Windows.ucas'),'data')

    # Exercise the output ownership guard compiled from the production source.
    $source=[IO.File]::ReadAllText((Join-Path $PSScriptRoot '../app/MenuMerge.cs'))
    Add-Type -TypeDefinition ($source + @'
public static class MenuTest {
    public static void Validate(string dir) { MenuMerge.CheckOutput(dir); }
}
'@)
    [MenuTest]::Validate($menu)
    $prefix=Join-Path $menu 'AcrLauncherTables_1000_P'
    [IO.File]::WriteAllText("$prefix.utoc",'index')
    Assert-MenuBlock { [MenuTest]::Validate($menu) } '*Incomplete shared menu*'
    [IO.File]::WriteAllText("$prefix.ucas",'data')
    [IO.File]::WriteAllText("$prefix.pak",'pak')
    [MenuTest]::Validate($menu)
    [IO.File]::WriteAllText((Join-Path $menu 'unrelated.txt'),'untouched')
    Assert-MenuBlock { [MenuTest]::Validate($menu) } '*Unexpected files*'

    function Get-QdGameFromFolder { [pscustomobject]@{Build='26756580'} }
    function Test-QDSharedMenuTools { return $false }
    function Invoke-QDStandaloneMenu($GameRoot,$Check) {
        Assert-MenuTest ($GameRoot -eq $game) 'Unexpected standalone input.'
        if ($Check) { return [pscustomobject]@{State='Needed'} }
        return [pscustomobject]@{State='Merged'}
    }
    Assert-MenuTest ((Invoke-QDMenuMerge $game '26756580' -Check).State -eq 'Needed') 'Standalone check failed.'
    Assert-MenuTest ((Invoke-QDMenuMerge $game '26756580').State -eq 'Merged') 'Standalone merge failed.'
    function Test-QDSharedMenuTools { return $true }
    function Invoke-QDMenuWorker($GameRoot,$Build,$Action) {
        $test.Calls++
        if ($Action -eq 'Check') { return [pscustomobject]@{State='Current'} }
        $stage=Join-Path $GameRoot 'acr\Content\Paks'
        Assert-MenuTest ([IO.File]::ReadAllText("$stage\~mods\Stage.utoc") -eq 'original') 'Mount missing.'
        Assert-MenuTest ([IO.File]::ReadAllText("$stage\pakchunk1-Windows.ucas") -eq 'data') 'Stock input missing.'
        if ($test.Fail) { throw 'Simulated merge failure' }
        [pscustomobject]@{State='Merged'}
    }
    Assert-MenuBlock { Invoke-QDMenuMerge $game '123' } '*requires ACR build*'
    Assert-MenuTest ((Invoke-QDMenuMerge $game '26756580').State -eq 'Current' -and $test.Calls -eq 1) 'Current menu was rebuilt.'
    Assert-MenuTest ((Invoke-QDMenuOnModDrive $paks $mods '26756580').State -eq 'Merged') 'Merge failed.'
    $test.Fail=$true
    Assert-MenuBlock { Invoke-QDMenuOnModDrive $paks $mods '26756580' } '*Simulated merge failure*'
    [IO.File]::WriteAllText((Join-Path $paks 'Mod.utoc'),'custom')
    Assert-MenuBlock { Invoke-QDMenuOnModDrive $paks $mods '26756580' } '*Cannot safely stage*'
    Assert-MenuTest (!(Get-ChildItem -LiteralPath $fixture -Directory -Filter 'QuickDriveMenu-*')) 'Staging leaked.'
    Assert-MenuTest ([IO.File]::ReadAllText($original) -eq 'original') 'Source changed.'
    Write-Output 'Menu checks passed for output ownership, no-op, unsupported build and temporary input cleanup.'
} finally {
    $full=[IO.Path]::GetFullPath($fixture)
    if ([IO.Path]::GetDirectoryName($full) -eq [IO.Path]::GetTempPath().TrimEnd('\','/') -and
        [IO.Path]::GetFileName($full) -match '^QuickDriveMenuTest-[0-9a-f]{32}$' -and
        !(Get-ChildItem -LiteralPath $full -Recurse -Force -Attributes ReparsePoint)) {
        Remove-Item -LiteralPath $full -Recurse -Force
    }
}
