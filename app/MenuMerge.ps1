# Keep the shared builder out of the Windows PowerShell UI process.
function Invoke-QDMenuWorker([string]$GameRoot, [string]$Build, [ValidateSet('Check','Merge')][string]$Action) {
    $hostPath = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'dotnet\dotnet.exe'
    $worker = Join-Path $PSScriptRoot 'MenuMerge.exe'
    if (![IO.File]::Exists($hostPath)) { throw 'Install the x64 .NET 10 runtime to merge stage menus.' }
    if (![IO.File]::Exists($worker)) { throw 'Missing MenuMerge.exe. Restore the complete Quick Drive package.' }
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $hostPath
    $info.WorkingDirectory = $PSScriptRoot
    $info.Arguments = 'exec "{0}" "{1}" {2} {3}' -f $worker,$GameRoot,$Build,$action
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = [Text.Encoding]::UTF8
    $process = [Diagnostics.Process]::Start($info)
    try {
        $errors = $process.StandardError.ReadToEndAsync()
        $message = $process.StandardOutput.ReadToEnd().Trim()
        $process.WaitForExit()
        $diagnostic = $errors.GetAwaiter().GetResult()
        if ($message -match '(?s)^Error\|(.+)$') { throw $Matches[1] }
        if ($process.ExitCode -or $message -notmatch '(?s)^(Current|Needed|Merged)\|(.+)$') {
            if ($diagnostic -match 'Microsoft.NETCore.App') { throw 'Install the x64 .NET 10 runtime to merge stage menus.' }
            throw "Could not run the stage menu builder. $diagnostic"
        }
        return [pscustomobject]@{ State=$Matches[1]; Detail=$Matches[2] }
    } finally { $process.Dispose() }
}

# ACR Launcher publishes by directory rename. If ~mods points to another
# drive, give its builder a temporary stock input on that drive. All passes
# can then hard-link their inputs. Only the original mod mount is shared.
function Invoke-QDMenuOnModDrive([string]$Paks, [string]$Target, [string]$Build) {
    if ($Target -notmatch '^[A-Za-z]:\\.' -or ![IO.Directory]::Exists($Target)) {
        throw 'The mod junction must point to a local folder.'
    }
    Assert-QdPlainPath $Target
    $parent = [IO.Path]::GetDirectoryName($Target.TrimEnd('\'))
    $root = Join-Path $parent ('QuickDriveMenu-' + [guid]::NewGuid().ToString('N'))
    $stage = Join-Path $root 'acr\Content\Paks'
    $mount = Join-Path $stage '~mods'
    $stock = @(Get-ChildItem -LiteralPath $Paks -File -Force | Where-Object Extension -In '.utoc','.ucas','.pak')
    foreach ($file in $stock) {
        if ($file.Name -notmatch '^(global|pakchunk[0-9]+(optional)?-Windows)\.(utoc|ucas|pak)$' -or
            ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Cannot safely stage $($file.Name). Keep community packages under ~mods."
        }
    }
    $space = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($Target))
    $need = ($stock | Measure-Object Length -Sum).Sum + 1GB
    if ($space.AvailableFreeSpace -lt $need) {
        throw ('The shared menu needs {0:N1} GB of temporary space on {1}' -f ($need / 1GB),$space.Name)
    }
    if (Test-Path -LiteralPath $root) { throw 'Menu staging path is occupied.' }
    $copies = [Collections.Generic.List[string]]::new()
    try {
        [void][IO.Directory]::CreateDirectory($stage)
        foreach ($file in $stock) {
            $copy = Join-Path $stage $file.Name
            $copies.Add($copy)
            [IO.File]::Copy($file.FullName,$copy)
        }
        [void](New-Item -ItemType Junction -Path $mount -Target $Target -ErrorAction Stop)
        return Invoke-QDMenuWorker $root $Build Merge
    } finally {
        # Never recurse over a directory containing the player's mod junction.
        if ([IO.Directory]::Exists($mount)) { [IO.Directory]::Delete($mount,$false) }
        foreach ($copy in $copies) {
            if ([IO.File]::Exists($copy)) {
                [IO.File]::SetAttributes($copy,[IO.FileAttributes]::Normal)
                [IO.File]::Delete($copy)
            }
        }
        foreach ($dir in $stage,(Join-Path $root 'acr\Content'),(Join-Path $root 'acr'),$root) {
            if ([IO.Directory]::Exists($dir)) { [IO.Directory]::Delete($dir,$false) }
        }
    }
}

function Invoke-QDMenuMerge {
    param([Parameter(Mandatory)][string]$GameRoot, [Parameter(Mandatory)][string]$Build, [switch]$Check)
    if ($Build -cne '26756580' -or (Get-QdGameFromFolder $GameRoot).Build -cne $Build) {
        throw 'The shared menu builder requires ACR build 26756580.'
    }
    $status = Invoke-QDMenuWorker $GameRoot $Build Check
    if ($Check -or $status.State -eq 'Current') { return $status }
    $paks = Join-Path $GameRoot 'acr\Content\Paks'
    $mount = Get-Item -LiteralPath (Join-Path $paks '~mods') -Force -ErrorAction Stop
    if ($mount.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        $target = [string]@($mount.Target)[0]
        if ($mount.LinkType -ne 'Junction' -or !$target) { throw 'Unsupported mod mount. Use a local folder or junction.' }
        if ([IO.Path]::GetPathRoot($target) -ine [IO.Path]::GetPathRoot($GameRoot)) {
            $result = Invoke-QDMenuOnModDrive $paks $target $Build
            if ((Invoke-QDMenuWorker $GameRoot $Build Check).State -ne 'Current') {
                throw 'The mod list changed. Refresh the menu again when installations finish.'
            }
            return $result
        }
    }
    return Invoke-QDMenuWorker $GameRoot $Build Merge
}
