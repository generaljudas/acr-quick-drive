# Windows PowerShell 5.1 integration test. The fixture never discovers or writes to a real game.
param([Parameter(Mandatory)][string]$RuntimeZip, [string]$WorkDirectory=[IO.Path]::GetTempPath())
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'app\Install.ps1')
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'app\RuntimeArchive.ps1')
$parentPath = (Get-Item -LiteralPath $WorkDirectory -ErrorAction Stop).FullName
$fixture = Join-Path $parentPath ('quickdrive-test-'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($fixture)
$script:fixtureBuild = '26756580'
function Find-QuickDriveGame {
    $game = Join-Path $fixture 'Game'
    $bin = Join-Path $game 'acr\Binaries\Win64'
    return [pscustomobject]@{ GameDirectory=$game; Win64=$bin; Build=$script:fixtureBuild; Paks=(Join-Path $game 'acr\Content\Paks') }
}
function Get-QuickDriveDataPath { return (Join-Path $fixture 'local data') }
function Assert-QuickDriveGameClosed { if ($script:fixtureRunning) { throw 'Game running' } }
function Check([bool]$Truth,[string]$Reason) { if (!$Truth) { throw $Reason } }
function Fails([scriptblock]$Action,[string]$Message) {
    try { & $Action | Out-Null } catch {
        if ($_.Exception.Message -match $Message) { return }
        throw
    }
    throw "Expected error matching $Message"
}
try {
    $bundled = Join-Path $fixture $script:QuickDriveBundlePath
    $cachedArchive = Get-QdRuntimeCachePath
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($bundled))
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($cachedArchive))
    [IO.File]::Copy($RuntimeZip,$bundled)
    [IO.File]::Copy($RuntimeZip,$cachedArchive)
    Check ((Find-QdRuntimeArchive $fixture) -eq $bundled) 'Setup did not prefer the bundled archive'
    [IO.File]::WriteAllBytes($bundled,[byte[]](1,2,3))
    Check ((Find-QdRuntimeArchive $fixture) -eq $cachedArchive) 'Setup did not fall back from a damaged bundle'
    [IO.File]::WriteAllBytes($cachedArchive,[byte[]](4,5,6))
    Check (!(Find-QdRuntimeArchive $fixture)) 'Setup used a damaged archive'
    [IO.File]::Copy($RuntimeZip,$bundled,$true)
    $RuntimeZip = Find-QdRuntimeArchive $fixture
    $bin = (Find-QuickDriveGame).Win64
    [void][IO.Directory]::CreateDirectory($bin)
    Check (Get-QuickDriveInstallation).CanSetup 'Fresh game should offer setup'
    $loader = Join-Path $bin 'dwmapi.dll'
    $outside = Join-Path $fixture 'unrelated.txt'
    [IO.File]::WriteAllText($outside,'keep this')
    $script:fixtureBuild = '0'
    Fails { Get-QuickDriveInstallPlan -Archive $RuntimeZip } 'Unsupported'
    $script:fixtureBuild = '26756580'
    Fails { Get-QuickDriveInstallPlan -Archive $outside } 'SHA-256'
    [IO.File]::WriteAllText($loader,'existing loader')
    Fails { Get-QuickDriveInstallPlan -Archive $RuntimeZip } 'already exists'
    Check ((Get-QuickDriveInstallation).Conflict) 'Expected existing loader conflict'
    [IO.File]::Delete($loader)
    $p = Get-QuickDriveInstallPlan -Archive $RuntimeZip
    Check ($p.Files.Count -eq 9) 'Unexpected file count'
    Fails { Install-QuickDrive -Archive $RuntimeZip -Approval 'incorrect' } 'Approval'
    Check (![IO.File]::Exists($loader)) 'Unapproved write'
    Install-QuickDrive -Archive $RuntimeZip -Approval $p.Id
    $s = Get-QuickDriveInstallation
    Check ($s.Ready -and $s.Owned -and $s.Installed) "Failed installed readback: $($s.Detail)"
    $list = Join-Path $s.Win64 'ue4ss/Mods/mods.txt'
    $original = [IO.File]::ReadAllBytes($list)
    $shared = "CreatorRallySession : 1`r`nAcrLauncherExtras : 1`r`n"
    [IO.File]::WriteAllText($list,$shared)
    Check (Get-QuickDriveInstallation).Ready 'ACR Launcher Extras blocked a compatible session'
    Fails { Get-QuickDriveRemovalPlan } 'edited'
    Check ([IO.File]::ReadAllText($list) -ceq $shared) 'Shared mod list changed'
    foreach ($bad in "CreatorRallySession : 0`nAcrLauncherExtras : 1`n",($shared+"Other : 1`n"),($shared+$shared)) {
        [IO.File]::WriteAllText($list,$bad)
        Check (!(Get-QuickDriveInstallation).Ready) 'Unexpected shared mod list accepted'
    }
    [IO.File]::WriteAllBytes($list,$original)
    # Switch the packaged script while leaving the earlier installation and receipt in place.
    $current = $script:QuickDriveMod
    $script:QuickDriveMod = Join-Path $fixture 'next.lua'
    [IO.File]::WriteAllText($script:QuickDriveMod,'-- next adapter')
    $s = Get-QuickDriveInstallation
    Check (!$s.Ready -and $s.CanUpdateAdapter) "No add-on update offered: $($s.Detail)"
    $upgrade = Get-QdAdapterUpdatePlan
    Fails { Update-QdAdapter 'incorrect' } 'Approval'
    $script:fixtureRunning = $true
    Fails { Update-QdAdapter $upgrade.Id } 'Game running'
    $script:fixtureRunning = $false
    [IO.File]::AppendAllText($upgrade.Target,'-- local edit')
    Check (!(Get-QuickDriveInstallation).CanUpdateAdapter) 'Offered to update a modified adapter'
    Fails { Update-QdAdapter $upgrade.Id } 'edited'
    [IO.File]::Copy($current,$upgrade.Target,$true)
    $pending = Get-QdReceipt (Find-QuickDriveGame)
    $pending | Add-Member -NotePropertyName NextAdapter -NotePropertyValue $upgrade.After
    Write-QdReceipt $pending
    Check (Get-QuickDriveInstallation).CanUpdateAdapter 'Cannot retry an interrupted update before replacement'
    Update-QdAdapter $upgrade.Id
    Check ((Get-QdFileHash $upgrade.Backup) -ceq (Get-QdFileHash $current)) 'Missing original adapter backup'
    Check (Get-QuickDriveInstallation).Ready 'Update failed to activate the new adapter'
    Write-QdReceipt $pending
    Check (Get-QuickDriveInstallation).Ready 'Could not recognize an interrupted update after replacement'
    $script:QuickDriveMod = $current
    Update-QdAdapter (Get-QdAdapterUpdatePlan).Id
    Check ((Get-QdFileHash $upgrade.Target) -ceq (Get-QdFileHash $current)) 'Could not restore the previous adapter'
    Check (Get-QuickDriveInstallation).Ready 'Restored adapter is unusable'
    $log = Join-Path $bin 'ue4ss\UE4SS.log'
    [IO.File]::WriteAllText($log,'fixture log')
    $removal = Get-QuickDriveRemovalPlan
    $attr = Join-Path $bin 'ue4ss\LICENSE'
    $original = [IO.File]::ReadAllBytes($attr)
    [IO.File]::AppendAllText($attr,'changed')
    Fails { Uninstall-QuickDrive -Approval $removal.Id } 'edited'
    Check ([IO.File]::Exists($loader)) 'Mutated installation before detecting edits'
    [IO.File]::WriteAllBytes($attr,$original)
    $script:fixtureBuild = '123'
    Check (!(Get-QuickDriveInstallation).Ready) 'Changed build allowed launch'
    $removal = Get-QuickDriveRemovalPlan
    Uninstall-QuickDrive -Approval $removal.Id
    Check (![IO.Directory]::Exists((Join-Path $bin 'ue4ss'))) 'Clean removal left runtime directory'
    Check ([IO.File]::Exists((Join-Path $removal.Recovery 'ue4ss\UE4SS.log'))) 'Missing recovered log'
    Check (![IO.File]::Exists($loader)) 'Loader remained active'
    $script:fixtureBuild = '26756580'
    $p = Get-QuickDriveInstallPlan -Archive $RuntimeZip
    Install-QuickDrive -Archive $RuntimeZip -Approval $p.Id
    $r = Get-QdReceipt (Find-QuickDriveGame)
    $r.State = 'installing'
    Write-QdReceipt $r
    [IO.File]::Delete($loader)
    [IO.File]::WriteAllText("$loader.$($r.Transaction).partial",'partial')
    $other = Join-Path $bin 'ue4ss\Mods\other-user-file.txt'
    [IO.File]::WriteAllText($other,'keep')
    $interrupted = Get-QuickDriveInstallation
    Check (!$interrupted.Ready -and !$interrupted.CanSetup -and $interrupted.Detail -match 'Remove adapter') 'Interrupted install should offer recovery'
    $removal = Get-QuickDriveRemovalPlan
    Uninstall-QuickDrive -Approval $removal.Id
    Check ([IO.File]::Exists($other)) 'Removal affected another mod'
    Check (![IO.File]::Exists("$loader.$($r.Transaction).partial")) 'Interrupted staging file remained'
    Check ([IO.File]::ReadAllText($outside) -ceq 'keep this') 'Unrelated file was touched'
    'Passed bundled archive verification and fallback, installer rehearsal, rollback, interrupted setup, build change and ownership checks.'
} finally {
    $full = [IO.Path]::GetFullPath($fixture)
    if ([IO.Path]::GetDirectoryName($full) -ne $parentPath.TrimEnd('\') -or
        [IO.Path]::GetFileName($full) -notmatch '^quickdrive-test-[a-f0-9]{32}$') { throw 'Unexpected fixture path' }
    Assert-QdPlainPath $full
    Remove-Item -LiteralPath $full -Recurse -Force
}
