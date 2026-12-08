# Game discovery fixture. Uses mock Steam registry entries and a private library.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
. (Join-Path $PSScriptRoot '../app/Game.ps1')

function Assert-GameTest([bool]$Condition, [string]$Message) {
    if (!$Condition) { throw $Message }
}

function Assert-GameError([scriptblock]$Action, [string]$Message) {
    try { & $Action | Out-Null } catch {
        if ($_.Exception.Message -match $Message) { return }
        throw
    }
    throw "Expected $Message"
}

$fixture = Join-Path ([IO.Path]::GetTempPath()) ('QuickDriveGame-' + [guid]::NewGuid().ToString('N'))
$library = Join-Path $fixture 'Library with spaces'
$steam = Join-Path $fixture 'Steam'
$steamApps = Join-Path $library 'steamapps'
$gameDir = Join-Path $steamApps 'common/Assetto Corsa Rally'
$manifest = Join-Path $steamApps 'appmanifest_3917090.acf'
$local = Join-Path $fixture 'local'
$preference = Join-Path $local 'game-location.txt'
$script:registered = $false

function Get-QuickDriveDataPath { $local }
function Get-ItemProperty([string]$Path, [string]$ErrorAction) {
    if ($script:registered -and $Path -eq 'HKCU:\Software\Valve\Steam') {
        return [pscustomobject]@{SteamPath=$steam; InstallPath=$null}
    }
    return [pscustomobject]@{SteamPath=$null; InstallPath=$null}
}
function Set-FixtureManifest([string]$Build, [string]$InstallDir='Assetto Corsa Rally') {
    [IO.File]::WriteAllLines($manifest, @('"appid" "3917090"', ('"buildid" "{0}"' -f $Build), ('"installdir" "{0}"' -f $InstallDir)))
}

try {
    [void][IO.Directory]::CreateDirectory((Join-Path $steam 'steamapps'))
    [void][IO.Directory]::CreateDirectory((Join-Path $gameDir 'acr/Binaries/Win64'))
    [void][IO.Directory]::CreateDirectory((Join-Path $gameDir 'acr/Content/Paks'))
    [IO.File]::WriteAllBytes((Join-Path $gameDir 'acr/Binaries/Win64/acr.exe'), [byte[]]@())
    [IO.File]::WriteAllText((Join-Path $steam 'steamapps/libraryfolders.vdf'), ('"path" "{0}"' -f $library.Replace('\','\\')))
    Set-FixtureManifest '26756580'

    Assert-GameError { Find-QuickDriveGame } 'Locate ACR'
    Assert-GameError { Set-QuickDriveGameFolder (Join-Path $fixture 'wrong folder') } 'Select the Assetto Corsa Rally'
    Set-FixtureManifest '12345'
    Assert-GameError { Set-QuickDriveGameFolder $gameDir } 'Unsupported ACR build'
    Assert-GameTest (![IO.File]::Exists($preference)) 'An invalid folder became the saved preference.'

    Set-FixtureManifest '26756580' 'Wrong game name'
    Assert-GameError { Set-QuickDriveGameFolder $gameDir } 'matching Steam install record'
    Set-FixtureManifest '26756580'
    Set-QuickDriveGameFolder ($gameDir + '\')
    Set-QuickDriveGameFolder $gameDir
    Assert-GameTest ((Find-QuickDriveGame).GameDirectory -eq $gameDir) 'Valid manual folder was not remembered.'
    Set-FixtureManifest '12345'
    Assert-GameTest ((Find-QuickDriveGame).Build -eq '12345') 'Saved location did not re-read the updated build.'
    Set-FixtureManifest '26756580'
    [IO.File]::WriteAllText($preference, (Join-Path $fixture 'stale folder'))
    Assert-GameError { Find-QuickDriveGame } 'saved game folder'
    $script:registered = $true
    Assert-GameTest ((Find-QuickDriveGame).GameDirectory -eq $gameDir) 'Steam discovery should take priority over a stale fallback.'
    'Game discovery checks passed.'
} finally {
    $resolved = (Get-Item -LiteralPath $fixture -ErrorAction SilentlyContinue).FullName
    if ($resolved -and [IO.Path]::GetDirectoryName($resolved) -eq [IO.Path]::GetTempPath().TrimEnd('\','/') -and
        [IO.Path]::GetFileName($resolved) -match '^QuickDriveGame-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
