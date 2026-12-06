# Steam's manifests describe the user's installation. Only Steam library metadata is read.
function Get-QuickDriveDataPath {
    return (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'CreatorRallyQuickDrive')
}

function Find-QuickDriveGame {
    $roots = @(
        (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
        (Get-ItemProperty 'HKLM:\Software\WOW6432Node\Valve\Steam' -ErrorAction SilentlyContinue).InstallPath
        (Get-ItemProperty 'HKLM:\Software\Valve\Steam' -ErrorAction SilentlyContinue).InstallPath
    ) | Where-Object { $_ } | Select-Object -Unique
    $paths = @($roots)
    foreach ($root in $roots) {
        $vdf = Join-Path $root 'steamapps\libraryfolders.vdf'
        if ([IO.File]::Exists($vdf)) {
            foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '(?im)^\s*"path"\s*"([^"]+)"')) {
                $paths += $m.Groups[1].Value.Replace('\\','\')
            }
        }
    }
    foreach ($root in ($paths | Select-Object -Unique)) {
        $manifest = Join-Path $root 'steamapps\appmanifest_3917090.acf'
        if (![IO.File]::Exists($manifest)) { continue }
        $data = [IO.File]::ReadAllText($manifest)
        $id = [regex]::Match($data,'(?im)^\s*"appid"\s*"(\d+)"').Groups[1].Value
        $build = [regex]::Match($data,'(?im)^\s*"buildid"\s*"(\d+)"').Groups[1].Value
        $folder = [regex]::Match($data,'(?im)^\s*"installdir"\s*"([^"]+)"').Groups[1].Value
        if ($id -ne '3917090' -or !$build -or !$folder -or $folder -in '.', '..' -or
            [IO.Path]::GetFileName($folder) -ne $folder -or $folder.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) {
            continue
        }
        $game = [IO.Path]::GetFullPath((Join-Path (Join-Path $root 'steamapps\common') $folder))
        $bin = Join-Path $game 'acr\Binaries\Win64'
        $exe = Join-Path $bin 'acr.exe'
        if ([IO.File]::Exists($exe)) {
            return [pscustomobject]@{
                GameDirectory=$game; Win64=$bin; Build=$build; Executable=$exe
                Paks=(Join-Path $game 'acr\Content\Paks')
            }
        }
    }
    throw 'Assetto Corsa Rally was not found in the Steam libraries registered on this PC.'
}

function Assert-QuickDriveGameClosed {
    if (Get-Process -Name 'acr','acr-*','AssettoCorsaRally*' -ErrorAction SilentlyContinue) {
        throw 'Close Assetto Corsa Rally and try again.'
    }
}
