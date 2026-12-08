$script:QuickDriveBuild = '26756580'

function Get-QuickDriveDataPath {
    return (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'CreatorRallyQuickDrive')
}

function Find-QdRegisteredGame {
    $roots = @(
        (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
        (Get-ItemProperty 'HKLM:\Software\WOW6432Node\Valve\Steam' -ErrorAction SilentlyContinue).InstallPath
        (Get-ItemProperty 'HKLM:\Software\Valve\Steam' -ErrorAction SilentlyContinue).InstallPath
    ) | Where-Object { $_ } | Select-Object -Unique
    $paths = @($roots)
    foreach ($root in $roots) {
        $vdf = Join-Path $root 'steamapps\libraryfolders.vdf'
        if ([IO.File]::Exists($vdf)) {
            try { $libraryFolders = [IO.File]::ReadAllText($vdf) }
            catch [IO.IOException] { continue }
            catch [UnauthorizedAccessException] { continue }
            foreach ($m in [regex]::Matches($libraryFolders, '(?im)^\s*"path"\s*"([^"]+)"')) {
                $paths += $m.Groups[1].Value.Replace('\\','\')
            }
        }
    }
    foreach ($root in ($paths | Select-Object -Unique)) {
        try {
            $game = Get-QdSteamGame (Join-Path $root 'steamapps')
            if ($game) { return $game }
        } catch [IO.IOException] {} catch [UnauthorizedAccessException] {}
    }
}

function Get-QdSteamGame ([string]$SteamApps) {
    $manifest = Join-Path $SteamApps 'appmanifest_3917090.acf'
    if (![IO.File]::Exists($manifest)) { return }
    $data = [IO.File]::ReadAllText($manifest)
    $id = [regex]::Match($data,'(?im)^\s*"appid"\s*"(\d+)"').Groups[1].Value
    $build = [regex]::Match($data,'(?im)^\s*"buildid"\s*"(\d+)"').Groups[1].Value
    $folder = [regex]::Match($data,'(?im)^\s*"installdir"\s*"([^"]+)"').Groups[1].Value
    if ($id -ne '3917090' -or !$build -or !$folder -or $folder -in '.', '..' -or
        [IO.Path]::GetFileName($folder) -ne $folder -or $folder.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) {
        return
    }

    $game = [IO.Path]::GetFullPath((Join-Path (Join-Path $SteamApps 'common') $folder))
    $bin = Join-Path $game 'acr/Binaries/Win64'
    $exe = Join-Path $bin 'acr.exe'
    if ([IO.File]::Exists($exe)) {
        return [pscustomobject]@{
            GameDirectory=$game; Win64=$bin; Build=$build; Executable=$exe
            Paks=(Join-Path $game 'acr/Content/Paks')
        }
    }
}

function Assert-QdPlainPath([string]$Path) {
    $full = [IO.Path]::GetFullPath($Path)
    if ($full -notmatch '^[A-Za-z]:\\' -or $full.Substring(2).Contains(':')) { throw "Expected a local drive path: $Path" }
    for ($here = $full; $here; $here = [IO.Path]::GetDirectoryName($here)) {
        $item = Get-Item -LiteralPath $here -Force -ErrorAction SilentlyContinue
        if ($null -ne $item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Refusing a redirected installation path: $here"
        }
    }
}

function Get-QdGameFromFolder ([string]$Path) {
    $path = [IO.Path]::GetFullPath($Path).TrimEnd([char]92, [char]47)
    $common = [IO.Path]::GetDirectoryName($path)
    if ([IO.Path]::GetFileName($common) -eq 'common') {
        $game = Get-QdSteamGame ([IO.Path]::GetDirectoryName($common))
        if ($game -and $game.GameDirectory -eq $path -and [IO.Directory]::Exists($game.Paks)) {
            Assert-QdPlainPath $game.Executable
            return $game
        }
    }
    throw 'Select the Assetto Corsa Rally game folder under SteamApps\common. Quick Drive needs the matching Steam install record to verify the game build.'
}

function Set-QuickDriveGameFolder ([string]$Path) {
    $game = Get-QdGameFromFolder $Path
    if ($game.Build -cne $script:QuickDriveBuild) {
        throw "Unsupported ACR build $($game.Build). This release supports $script:QuickDriveBuild."
    }

    $data = Get-QuickDriveDataPath
    $path = Join-Path $data 'game-location.txt'
    Assert-QdPlainPath $path
    [void][IO.Directory]::CreateDirectory($data)
    $temp = $path + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
    try {
        [IO.File]::WriteAllText($temp, $game.GameDirectory, [Text.UTF8Encoding]::new($false))
        if ([IO.File]::Exists($path)) { [IO.File]::Replace($temp, $path, [NullString]::Value) }
        else { [IO.File]::Move($temp, $path) }
    } finally {
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
}

function Find-QuickDriveGame {
    $game = Find-QdRegisteredGame
    if ($game) { return $game }
    $path = Join-Path (Get-QuickDriveDataPath) 'game-location.txt'
    if ([IO.File]::Exists($path)) {
        try {
            Assert-QdPlainPath $path
            return (Get-QdGameFromFolder ([IO.File]::ReadAllText($path)))
        } catch {
            throw 'The saved game folder could not be verified. Click Locate ACR to choose the game folder again.'
        }
    }
    throw 'Assetto Corsa Rally was not found in the registered Steam libraries. Click Locate ACR to choose its game folder.'
}

function Assert-QuickDriveGameClosed {
    if (Get-Process -Name 'acr','acr-*','AssettoCorsaRally*' -ErrorAction SilentlyContinue) {
        throw 'Close Assetto Corsa Rally and try again.'
    }
}
