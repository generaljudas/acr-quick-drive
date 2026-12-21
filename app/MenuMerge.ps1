function Test-QDSharedMenuTools {
    # The shared worker verifies every pin before it loads any launcher code.
    $tools = Join-Path $env:LOCALAPPDATA 'Programs\ACR Launcher'
    $net = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'dotnet'
    if (![IO.File]::Exists("$net\dotnet.exe") -or
        ![IO.File]::Exists("$env:LOCALAPPDATA\AcrLauncher\acr_26756580.usmap") -or
        !(Get-ChildItem -LiteralPath "$net\shared\Microsoft.NETCore.App" -Directory -Filter '10.*' -ErrorAction SilentlyContinue)) {
        return $false
    }
    foreach ($file in 'AcrLauncher.Core.dll','AcrLauncher.Content.dll','Newtonsoft.Json.dll',
            'UAssetAPI.dll','tools\retoc\retoc.exe','tools\retoc\oo2core_9_win64.dll') {
        if (![IO.File]::Exists((Join-Path $tools $file))) { return $false }
    }
    return (Get-FileHash -LiteralPath "$tools\AcrLauncher.Core.dll").Hash -eq 'D359E85B5F729F164135D6A5BE3AD1728FF1D927D929F2B408D73BD6D64536F0'
}

function Invoke-QDStandaloneMenu([string]$GameRoot, [bool]$Check) {
    $python = Join-Path $PSScriptRoot 'menu-runtime\python.exe'
    $worker = Join-Path $PSScriptRoot 'StandaloneMenu.py'
    $state = Join-Path $env:LOCALAPPDATA 'CreatorRallyQuickDrive'
    if (![IO.File]::Exists($python) -or ![IO.File]::Exists($worker)) {
        throw 'Restore the complete Quick Drive package to build the menu.'
    }
    $created = $false
    $lock = [Threading.Mutex]::new($true,'Local\QuickDriveSharedMenu',[ref]$created)
    try {
        if (!$created) { throw 'A menu operation is already running.' }
        if (Test-QDMenuBusy) {
            throw 'Close ACR, ACR Launcher and Contour before merging the stage menu.'
        }
        Assert-QdPlainPath $state
        $paks = Join-Path $GameRoot 'acr\Content\Paks'
        Assert-QdPlainPath $paks
        $mount = Get-Item -LiteralPath (Join-Path $paks '~mods') -Force -ErrorAction Stop
        if ($mount.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            $target = [string]@($mount.Target)[0]
            if ($mount.LinkType -ne 'Junction' -or !$target) { throw 'Use a local mod folder or junction.' }
            Assert-QdPlainPath $target
        }
        $action = if ($Check) { 'Check' } else { 'Merge' }
        $arguments = '-I -B -X utf8 "{0}" "{1}" "{2}" {3}' -f $worker,$GameRoot,$state,$action
        return Invoke-QDMenuProcess $python $arguments
    } finally { $lock.Dispose() }
}

# Keep both builders out of the Windows PowerShell UI process.
function Invoke-QDMenuWorker([string]$GameRoot, [string]$Build, [ValidateSet('Check','Merge','Archive')][string]$Action) {
    $hostPath = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'dotnet\dotnet.exe'
    $worker = Join-Path $PSScriptRoot 'MenuMerge.exe'
    if (![IO.File]::Exists($hostPath)) { throw 'Install the x64 .NET 10 runtime to merge stage menus.' }
    if (![IO.File]::Exists($worker)) { throw 'Missing MenuMerge.exe. Restore the complete Quick Drive package.' }
    return Invoke-QDMenuProcess $hostPath ('exec "{0}" "{1}" {2} {3}' -f $worker,$GameRoot,$Build,$action)
}

function Invoke-QDMenuProcess([string]$HostPath, [string]$Arguments) {
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $hostPath
    $info.WorkingDirectory = $PSScriptRoot
    $info.Arguments = $Arguments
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
        if ($process.ExitCode -or $message -notmatch '(?s)^(Current|Needed|Merged|Obsolete)\|(.+)$') {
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
        throw 'The menu builder requires ACR build 26756580.'
    }
    if (!(Test-QDSharedMenuTools)) { return Invoke-QDStandaloneMenu $GameRoot $Check.IsPresent }
    $status = Invoke-QDMenuWorker $GameRoot $Build Check
    if ($status.State -eq 'Obsolete') {
        if ($Check) { return [pscustomobject]@{State='Needed'; Detail=$status.Detail} }
        return Invoke-QDMenuWorker $GameRoot $Build Archive
    }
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

# Metadata only. Watch the shared output too so a refresh in ACR Launcher
# invalidates the picker. Never count a generated menu as a stage input.
function Get-QDMenuSnapshot([string]$GameRoot) {
    $mods = Join-Path $GameRoot 'acr\Content\Paks\~mods'
    $output = Join-Path $mods 'AcrLauncher Merged Tables'
    $inputs = [Collections.Generic.List[string]]::new()
    $generated = [Collections.Generic.List[string]]::new()
    $stack = [Collections.Generic.Stack[IO.DirectoryInfo]]::new()
    $pairs = @{}
    $complete = $true
    if ([IO.Directory]::Exists($mods)) { $stack.Push([IO.DirectoryInfo]::new($mods)) }
    while ($stack.Count) {
        $dir = $stack.Pop()
        foreach ($file in $dir.EnumerateFileSystemInfos()) {
            if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Linked mod child. Check $($file.Name)."
            }
            if ($file -is [IO.DirectoryInfo]) {
                $stack.Push($file)
                continue
            }
            if ($file.Extension -notin '.utoc','.ucas','.pak') { continue }
            $stamp = "$($file.FullName)|$($file.Length)|$($file.LastWriteTimeUtc.Ticks)"
            if ($dir.FullName -ieq $output) { $generated.Add($stamp); continue }
            $inputs.Add($stamp)
            $stem = [IO.Path]::ChangeExtension($file.FullName,$null)
            $bit = switch ($file.Extension) { '.pak' {1} '.utoc' {2} '.ucas' {4} }
            $pairs[$stem] = [int]$pairs[$stem] -bor $bit
            if (!$file.Length) { $complete = $false }
        }
    }
    # Plain pak-only mods are valid. IoStore packages arrive in three pieces.
    foreach ($mask in $pairs.Values) { if ($mask -notin 1,7) { $complete = $false } }
    $inputs.Sort([StringComparer]::Ordinal)
    $generated.Sort([StringComparer]::Ordinal)
    $key = $GameRoot + "|" + ($inputs -join "|")
    [pscustomobject]@{
        Inputs=$key; Key=$key + "||" + ($generated -join "|")
        Complete=$complete; Empty=(!$inputs.Count -and !$generated.Count)
    }
}

function Test-QDMenuBusy {
    return [bool](Get-Process -Name 'acr','acr-*','AssettoCorsaRally*','AcrLauncher','Contour','Contour*Setup*' -ErrorAction SilentlyContinue)
}

function Invoke-QDAutomaticMenu([string]$GameRoot,[string]$Build,[string]$Expected) {
    $later = [pscustomobject]@{State='Deferred'; Detail='Waiting for stage changes to finish.'}
    if (Test-QDMenuBusy) { return $later }
    try {
        $status = Invoke-QDMenuMerge $GameRoot $Build -Check
        if ($status.State -eq 'Current') { return $status }
        # Never merge through an interrupted Contour install or removal.
        try {
            $managed = Invoke-QDStageService -Action list -GameRoot $GameRoot
            if ($managed.pending) { throw 'Recover the interrupted change in Installed stages first.' }
        } catch [IO.FileNotFoundException] {
            # No optional management service on a standalone installation.
            if ([IO.File]::Exists((Join-Path $env:LOCALAPPDATA 'CreatorRallyQuickDrive\providers\contour.json'))) { throw }
        }
        $now = Get-QDMenuSnapshot $GameRoot
        if (!$now.Complete -or $now.Key -cne $Expected -or (Test-QDMenuBusy)) { return $later }
        return Invoke-QDMenuMerge $GameRoot $Build
    } catch {
        $message = $_.Exception.GetBaseException().Message
        if ($message -match 'menu operation is already running|Close ACR,|mod list changed|Mods changed during merge') {
            return $later
        }
        throw
    }
}

function Start-QDAutomaticMenu($Installation,[string]$Expected) {
    $settings = [System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
    $settings.ExecutionPolicy = Get-ExecutionPolicy
    $worker = [PowerShell]::Create($settings)
    try {
        [void]$worker.AddScript({
            param($Directory,$GameRoot,$Build,$Expected)
            $ErrorActionPreference = 'Stop'
            foreach ($moduleName in 'Game.ps1','Stages.ps1','MenuMerge.ps1') {
                if ('QuickDriveScripts' -as [type]) { . ([QuickDriveScripts]::Load($moduleName)) }
                else { . (Join-Path $Directory $moduleName) }
            }
            Invoke-QDAutomaticMenu $GameRoot $Build $Expected
        }).AddArgument($PSScriptRoot).AddArgument($Installation.GameDirectory).AddArgument($Installation.Build).AddArgument($Expected)
        return [pscustomobject]@{ Worker=$worker; Read=$worker.BeginInvoke() }
    } catch { $worker.Dispose(); throw }
}
