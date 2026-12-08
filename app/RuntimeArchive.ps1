# Locate the exact archive pinned by the reviewed installer.
$script:QuickDriveZipName = 'UE4SS_v3.0.1-1208-g6f8dc3cc.zip'
$script:QuickDriveZipUri = 'https://raw.githubusercontent.com/khanhonthetrack/acr-daily/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/mod/ue4ss/' + $script:QuickDriveZipName
$script:QuickDriveBundlePath = 'runtime/ue4ss/' + $script:QuickDriveZipName

function Get-QdRuntimeCachePath {
    Join-Path (Join-Path (Get-QuickDriveDataPath) 'downloads') $script:QuickDriveZipName
}

function Find-QdRuntimeArchive ([string]$LauncherRoot=(Split-Path -Parent $PSScriptRoot)) {
    $bundled = Join-Path $LauncherRoot $script:QuickDriveBundlePath
    $cache = Get-QdRuntimeCachePath
    $besideLauncher = Join-Path $LauncherRoot $script:QuickDriveZipName
    foreach ($archive in @($bundled, $besideLauncher, $cache)) {
        try {
            Assert-QdPlainPath $archive
            if ([IO.File]::Exists($archive) -and (Get-QdFileHash $archive) -ceq $script:QuickDriveZipHash) { return $archive }
        } catch { Write-Verbose "Skipped local runtime archive: $($_.Exception.Message)" }
    }
}
