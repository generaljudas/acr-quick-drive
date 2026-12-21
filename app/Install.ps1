# Local setup for the exact UE4SS revision used by this launcher.
if ('QuickDriveScripts' -as [type]) { . ([QuickDriveScripts]::Load('Game.ps1')) }
else { . (Join-Path $PSScriptRoot 'Game.ps1') }
$script:QuickDriveMod = Join-Path (Split-Path $PSScriptRoot -Parent) 'mod\CreatorRallySession\Scripts\main.lua'
$script:QuickDriveZipHash = '899b6dbe84539c0b19d5ef08eb3a6e99e2195ebc0706baf24fe5799e3a6888f8'
$script:QuickDriveRuntime = [ordered]@{
    'ue4ss/LICENSE' = '99e1d8f8b7cb68e8b2313380ae3b0c8115e39dfbc443fcf21fd67ab74ce1d57e'
    'ue4ss/Mods/shared/UEHelpers/UEHelpers.lua' = '7476f02eef0c87bfeab169f2ffe2e704363faeaae4bf9f1bda574b1e34f4a0e9'
    'ue4ss/UE4SS_SDK_Backends/UE4SS.json' = '6b8c1725ff59a318b812d5952f63107778b4ceb22b882b297a3666ee9e06c8ff'
    'ue4ss/UE4SS-settings.ini' = 'c96a3b1ac2f29f4aca3c72198eb557075ee30fc1d1186c332a025a8d2e66bd48'
    'ue4ss/UE4SS.dll' = '82e3b900b43e0e0376144143a6391fd0a89bdd4edcf2b9b7dc246b2c0f1757b6'
    'dwmapi.dll' = 'a9cd7c3204b89384d8b43d58b7a7eb3354d5f764ad1e12148e672db1d5bfa887'
}
$script:QuickDriveScripts = 'ue4ss/Mods/CreatorRallySession/Scripts/'
$script:QuickDriveText = [Text.UTF8Encoding]::new($false)

function Get-QdHash([byte[]]$Bytes) {
    $hasher = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($hasher.ComputeHash($Bytes))).Replace('-','').ToLowerInvariant() }
    finally { $hasher.Dispose() }
}

function Get-QdFileHash([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
}

function Get-QdReceiptPath { return (Join-Path (Get-QuickDriveDataPath) 'installation.json') }
function Get-QdBridge { return (Join-Path (Get-QuickDriveDataPath) 'bridge') }

function Get-QdManifest([string]$Bridge) {
    $files = [ordered]@{}
    foreach ($name in $script:QuickDriveRuntime.Keys) { $files[$name] = $script:QuickDriveRuntime[$name] }
    $files['ue4ss/Mods/mods.txt'] = Get-QdHash ($script:QuickDriveText.GetBytes("CreatorRallySession : 1`n"))
    $files[$script:QuickDriveScripts+'main.lua'] = Get-QdFileHash $script:QuickDriveMod
    $files[$script:QuickDriveScripts+'bridge-path.txt'] = Get-QdHash ($script:QuickDriveText.GetBytes($Bridge))
    return $files
}

function Get-QdPlanId($Game, $Files, [string]$Action, [string]$Extra='') {
    $terms = @($Action, $Game.Build, $Game.Win64, $Extra)
    foreach ($name in ($Files.Keys | Sort-Object)) { $terms += ($name + '=' + $Files[$name]) }
    return (Get-QdHash ($script:QuickDriveText.GetBytes(($terms -join "`n")))).Substring(0,16)
}

function Get-QdReceipt($Game) {
    $path = Get-QdReceiptPath
    Assert-QdPlainPath $path
    if (![IO.File]::Exists($path)) { return $null }
    $r = [IO.File]::ReadAllText($path) | ConvertFrom-Json -ErrorAction Stop
    if ($r.Schema -ne 1 -or $r.Owner -cne 'CreatorRallyQuickDrive' -or $r.Destination -ne $Game.Win64 -or
        $r.Bridge -ne (Get-QdBridge) -or $r.Transaction -notmatch '^[0-9a-f]{32}$' -or
        $r.Build -cne $script:QuickDriveBuild -or $r.State -notin 'installing','installed','removing') {
        throw 'The local installation receipt does not match this game directory.'
    }
    $manifest = Get-QdManifest $r.Bridge
    if (@($r.Files.PSObject.Properties).Count -ne $manifest.Count) { throw 'Unexpected files in ownership receipt.' }
    foreach ($name in $manifest.Keys) {
        $digest = $r.Files.$name
        if ($digest -notmatch '^[0-9a-f]{64}$') { throw "Invalid ownership receipt for $name" }
        if ($name -cne ($script:QuickDriveScripts+'main.lua') -and $digest -cne $manifest[$name]) {
            throw "Unexpected ownership digest for $name"
        }
    }
    # The script and receipt can live on different drives. If interrupted between
    # their atomic replacements, accept only the two digests recorded before the swap.
    if ($r.PSObject.Properties['NextAdapter']) {
        if ($r.State -cne 'installed' -or $r.NextAdapter -cnotmatch '\A[a-f0-9]{64}\z') { throw 'Invalid pending add-on update.' }
        $lua = $script:QuickDriveScripts + 'main.lua'
        $target = Join-Path $Game.Win64 $lua
        Assert-QdPlainPath $target
        if ([IO.File]::Exists($target) -and (Get-QdFileHash $target) -ceq $r.NextAdapter) {
            $r.Files.$lua = $r.NextAdapter
        }
        $r.PSObject.Properties.Remove('NextAdapter')
    }
    return $r
}

function Write-QdReceipt($Receipt, [switch]$New) {
    $path = Get-QdReceiptPath
    $temp = $path + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    try {
        [IO.File]::WriteAllText($temp, ($Receipt | ConvertTo-Json -Depth 5), $script:QuickDriveText)
        if ($New) { [IO.File]::Move($temp,$path) } else { [IO.File]::Replace($temp,$path,[NullString]::Value) }
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}

function Test-QdFiles($Game, $Files, [switch]$ForLaunch) {
    foreach ($name in $Files.Keys) {
        $p = Join-Path $Game.Win64 $name
        Assert-QdPlainPath $p
        if (![IO.File]::Exists($p)) { return $false }
        $hash = Get-QdFileHash $p
        if ($hash -ceq $Files[$name]) { continue }
        # ACR Launcher can add its own entry and normalize the file to CRLF.
        # Recognize these lists only for readiness. Ownership, setup, updates
        # and removal continue to require the original receipt and hashes.
        if (!$ForLaunch -or $name -cne 'ue4ss/Mods/mods.txt') { return $false }
        $session = 'CreatorRallySession : 1'
        $known = foreach ($eol in "`n","`r`n") {
            Get-QdHash ($script:QuickDriveText.GetBytes($session+$eol))
            foreach ($extras in 'AcrLauncherExtras : 1','AcrLauncherExtras : 0') {
                Get-QdHash ($script:QuickDriveText.GetBytes($session+$eol+$extras+$eol))
                Get-QdHash ($script:QuickDriveText.GetBytes($extras+$eol+$session+$eol))
            }
        }
        if ($hash -cnotin $known) { return $false }
    }
    return $true
}

function Get-QdAdapterUpdatePlan {
    $ErrorActionPreference = 'Stop'
    $g = Find-QuickDriveGame
    $r = Get-QdReceipt $g
    if (!$r -or $r.State -cne 'installed' -or $g.Build -cne $script:QuickDriveBuild) {
        throw 'Only a complete Quick Drive installation on a supported build can update its add-on.'
    }
    $lua = $script:QuickDriveScripts + 'main.lua'
    $files = Get-QdManifest $r.Bridge
    $after = $files[$lua]
    $before = $r.Files.$lua
    if ($before -ceq $after) { throw 'This add-on is already current.' }
    $files[$lua] = $before
    if (!(Test-QdFiles $g $files)) { throw 'The installed add-on has been edited or is incomplete. No files were replaced.' }
    $id = Get-QdPlanId $g $files 'update-adapter' ($r.Transaction + ';' + $after)
    $target = Join-Path $g.Win64 $lua
    $backup = Join-Path (Get-QuickDriveDataPath) "adapter-backups\$before.lua"
    Assert-QdPlainPath $backup
    $desc = "With ACR closed, replace the Quick Drive session script at`n$target`n`nKeep a copy at`n$backup`n`nUE4SS, stages and other mods stay in place.`n`nPlan $id"
    [pscustomobject]@{Id=$id; Description=$desc; Receipt=$r; Target=$target; Backup=$backup; Before=$before; After=$after}
}

function Update-QdAdapter([Parameter(Mandatory)][string]$Approval) {
    $ErrorActionPreference = 'Stop'
    $lock = Enter-QdSetupLock
    try {
        Assert-QuickDriveGameClosed
        $p = Get-QdAdapterUpdatePlan
        if ($Approval -cne $p.Id) { throw 'Approval does not match the current add-on update.' }
        $r = $p.Receipt
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($p.Backup))
        if (![IO.File]::Exists($p.Backup)) { [IO.File]::Copy($p.Target,$p.Backup) }
        if ((Get-QdFileHash $p.Backup) -cne $p.Before) { throw 'Could not verify the previous add-on backup.' }
        $tmp = "$($p.Target).$($r.Transaction).partial"
        Assert-QdPlainPath $tmp
        if (![IO.File]::Exists($tmp)) { [IO.File]::Copy($script:QuickDriveMod,$tmp) }
        if ((Get-QdFileHash $tmp) -cne $p.After) { throw 'The staged add-on differs from the reviewed plan.' }
        $r | Add-Member -NotePropertyName NextAdapter -NotePropertyValue $p.After
        Write-QdReceipt $r
        Assert-QuickDriveGameClosed
        if ((Get-QdFileHash $p.Target) -cne $p.Before) { throw 'The installed add-on changed before replacement.' }
        [IO.File]::Replace($tmp,$p.Target,[NullString]::Value)
        if ((Get-QdFileHash $p.Target) -cne $p.After) { throw 'The installed add-on could not be verified.' }
        $lua = $script:QuickDriveScripts + 'main.lua'
        $r.Files.$lua = $p.After
        $r.PSObject.Properties.Remove('NextAdapter')
        Write-QdReceipt $r
    } finally { $lock.Dispose() }
}

function Get-QuickDriveInstallation {
    $ErrorActionPreference = 'Stop'
    $s = [ordered]@{ Ready=$false; CanSetup=$false; CanUpdateAdapter=$false; Owned=$false; Installed=$false; Conflict=$false; Detail=''
        Bridge=(Get-QdBridge); Build=''; GameDirectory=''; Win64=''; Paks='' }
    try {
        $g = Find-QuickDriveGame
        $s.GameDirectory=$g.GameDirectory; $s.Build=$g.Build; $s.Win64=$g.Win64; $s.Paks=$g.Paks
        $r = Get-QdReceipt $g
        $s.Owned=($null -ne $r); $s.Installed=$s.Owned
        if ($g.Build -cne $script:QuickDriveBuild) { throw "Unsupported ACR build $($g.Build). This release supports $script:QuickDriveBuild." }
        if ($s.Owned) {
            if ($r.State -ne 'installed') { throw 'Setup was interrupted. Close ACR, then use Remove adapter to clean up. After that, choose Set up launcher again.' }
            $lua = $script:QuickDriveScripts + 'main.lua'
            if ($r.Files.$lua -cne (Get-QdFileHash $script:QuickDriveMod)) {
                [void](Get-QdAdapterUpdatePlan)
                $s.CanUpdateAdapter = $true
                $s.Detail = 'Close ACR and choose Update add-on to review the session script change.'
                return [pscustomobject]$s
            }
            if (!(Test-QdFiles $g (Get-QdManifest $s.Bridge) -ForLaunch)) { throw 'The Quick Drive add-on is incomplete or has changed. Close ACR and choose Remove adapter to review what can be cleaned up, then set up again.' }
        } else {
            if (!(Test-Path -LiteralPath (Join-Path $g.Win64 'ue4ss')) -and !(Test-Path -LiteralPath (Join-Path $g.Win64 'dwmapi.dll'))) {
                $s.CanSetup=$true
                $s.Detail='Choose Set up launcher to install the included add-on. Keep ACR closed during setup.'
                return [pscustomobject]$s
            }
            $s.Conflict = $true
            $pointer = Join-Path $g.Win64 ($script:QuickDriveScripts+'bridge-path.txt')
            Assert-QdPlainPath $pointer
            if (![IO.File]::Exists($pointer) -or (Get-Item -LiteralPath $pointer).Length -gt 512) { throw 'Another add-on is already installed in ACR. Check its setup or removal instructions before setting up Quick Drive.' }
            $bridge = [IO.File]::ReadAllText($pointer)
            if ($bridge -notmatch '^[A-Za-z]:\\[^\x00-\x1f]*\\\.local\\quickdrive\\bridge$' -or
                [IO.Path]::GetFullPath($bridge) -ne $bridge -or ![IO.Directory]::Exists($bridge)) { throw 'An existing runtime has a different owner or bridge directory.' }
            Assert-QdPlainPath $bridge
            $legacy = Join-Path ([IO.Path]::GetDirectoryName($bridge)) 'loader\installed.json'
            Assert-QdPlainPath $legacy
            if (![IO.File]::Exists($legacy)) { throw 'Could not verify the external launcher installation.' }
            $prior = [IO.File]::ReadAllText($legacy) | ConvertFrom-Json -ErrorAction Stop
            $external = Get-QdManifest $bridge
            # Earlier external adapters can still launch the options they support.
            $lua = $script:QuickDriveScripts+'main.lua'
            $luaPath = Join-Path $g.Win64 $lua
            Assert-QdPlainPath $luaPath
            $installedLua = Get-QdFileHash $luaPath
            switch ($installedLua) {
                'fb99ce54baa13fa9e91eee68f7fc20f292d182be3c0b945666240efd83122f47' {
                    $external[$lua]=$installedLua; $s.LegacyAdapter=$true; $s.NeedsSnowAdapter=$true
                }
                'da4df03dfc1f9f64f79f43b3e76c03c318587c5d538389d22dc1fd2ca05de20f' {
                    $external[$lua]=$installedLua; $s.NeedsSnowAdapter=$true
                }
            }
            if ($prior.state -cne 'installed' -or $prior.plan.destination -ne $g.Win64 -or $prior.plan.build -cne $g.Build -or
                $prior.plan.archive_sha256 -cne $script:QuickDriveZipHash -or !(Test-QdFiles $g $external -ForLaunch)) {
                throw 'The external launcher differs from this release.'
            }
            $s.Bridge=$bridge; $s.Conflict=$false
        }
        $s.Ready=$true; $s.Detail='Ready for local Free Practice.'
    } catch { $s.Detail=$_.Exception.Message }
    return [pscustomobject]$s
}

function Get-QuickDriveInstallPlan {
    param([Parameter(Mandatory)][string]$Archive)
    $ErrorActionPreference = 'Stop'
    $g = Find-QuickDriveGame
    Assert-QdPlainPath $g.Win64
    if ($g.Build -cne $script:QuickDriveBuild) { throw "Unsupported game build $($g.Build)." }
    if ((Test-Path -LiteralPath (Get-QdReceiptPath)) -or (Test-Path -LiteralPath (Join-Path $g.Win64 'ue4ss')) -or
        (Test-Path -LiteralPath (Join-Path $g.Win64 'dwmapi.dll'))) { throw 'A launcher receipt, UE4SS folder or dwmapi.dll already exists. Setup will not replace it.' }
    if ((Get-QdFileHash $Archive) -cne $script:QuickDriveZipHash) { throw 'Select the original UE4SS_v3.0.1-1208-g6f8dc3cc.zip. Its SHA-256 must match the pinned runtime.' }
    $bridge = Get-QdBridge
    Assert-QdPlainPath $bridge
    if ($script:QuickDriveText.GetByteCount($bridge) -gt 512) { throw 'The local session path is too long for the adapter.' }
    $files = Get-QdManifest $bridge
    $id = Get-QdPlanId $g $files 'add'
    $desc = "Install these nine new files under`n$($g.Win64)`n`n" + ($files.Keys -join "`n") +
        "`n`nThis installs the unsigned UE4SS runtime that loads with ACR. No stock files or menu tables are replaced. Temporary sibling files are used during installation.`n`nPlan $id"
    return [pscustomobject]@{ Id=$id; Description=$desc; Files=$files; Game=$g; Bridge=$bridge }
}

function Enter-QdSetupLock {
    $bridge = Get-QdBridge
    Assert-QdPlainPath $bridge
    [void][IO.Directory]::CreateDirectory($bridge)
    $p = Join-Path $bridge 'launcher.lock'
    Assert-QdPlainPath $p
    return [IO.File]::Open($p,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
}

function Install-QuickDrive {
    param([Parameter(Mandatory)][string]$Archive, [Parameter(Mandatory)][string]$Approval)
    $ErrorActionPreference = 'Stop'
    $lock = Enter-QdSetupLock
    try {
        Assert-QuickDriveGameClosed
        $p = Get-QuickDriveInstallPlan -Archive $Archive
        if ($Approval -cne $p.Id) { throw 'Approval does not match the current install plan.' }
        # Hold the same archive stream for verification and extraction.
        Add-Type -AssemblyName System.IO.Compression
        $inputFile = [IO.File]::OpenRead($Archive)
        try {
            $hash = Get-FileHash -InputStream $inputFile -Algorithm SHA256
            if ($hash.Hash.ToLowerInvariant() -cne $script:QuickDriveZipHash) { throw 'The runtime archive changed before installation.' }
            $inputFile.Position = 0
            $zip = [IO.Compression.ZipArchive]::new($inputFile,[IO.Compression.ZipArchiveMode]::Read,$true)
            try {
                $record = [ordered]@{ Schema=1; Owner='CreatorRallyQuickDrive'; Build=$p.Game.Build; Destination=$p.Game.Win64
                    Bridge=$p.Bridge; Transaction=([Guid]::NewGuid().ToString('N')); State='installing'; Files=$p.Files }
                Write-QdReceipt $record -New
                # Activate UE4SS only after every other file is in place.
                $orderedNames = @($p.Files.Keys | Where-Object { $_ -ne 'dwmapi.dll' }) + 'dwmapi.dll'
                foreach ($name in $orderedNames) {
                    $dst = Join-Path $p.Game.Win64 $name
                    Assert-QdPlainPath $dst
                    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
                    $tmp = "$dst.$($record.Transaction).partial"
                    $stream = [IO.File]::Open($tmp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
                    try {
                        if ($script:QuickDriveRuntime.Contains($name)) {
                            $entry = $zip.GetEntry($name)
                            if (!$entry) { throw "Runtime archive missing $name" }
                            $source = $entry.Open()
                            try { $source.CopyTo($stream) } finally { $source.Dispose() }
                        } else {
                            $data = if ($name -eq 'ue4ss/Mods/mods.txt') { $script:QuickDriveText.GetBytes("CreatorRallySession : 1`n") }
                                elseif ($name -eq ($script:QuickDriveScripts+'main.lua')) { [IO.File]::ReadAllBytes($script:QuickDriveMod) }
                                else { $script:QuickDriveText.GetBytes($p.Bridge) }
                            $stream.Write($data,0,$data.Length)
                        }
                        $stream.Flush($true)
                    } finally { $stream.Dispose() }
                    if ((Get-QdFileHash $tmp) -cne $p.Files[$name]) { throw "Staging verification failed for $name." }
                    if ($name -eq 'dwmapi.dll') { Assert-QuickDriveGameClosed }
                    [IO.File]::Move($tmp,$dst)
                }
                $record.State='installed'
                Write-QdReceipt $record
            } finally { $zip.Dispose() }
        } finally { $inputFile.Dispose() }
    } finally { $lock.Dispose() }
}

function Get-QdRuntimeOutputs($Game) {
    # UE4SS creates its own logs, crash dumps and cache under the root that was empty at install.
    $base = Join-Path $Game.Win64 'ue4ss'
    Assert-QdPlainPath $base
    if (![IO.Directory]::Exists($base)) { return }
    $dirs = [Collections.Generic.Queue[string]]::new()
    $dirs.Enqueue($base)
    while ($dirs.Count) {
        $dir = $dirs.Dequeue()
        foreach ($item in (Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop)) {
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            if ($item.PSIsContainer) {
                if ($dir -ne $base -or $item.Name -ieq 'cache') { $dirs.Enqueue($item.FullName) }
            } elseif ($dir -ne $base -or $item.Name -ieq 'UE4SS.log' -or $item.Extension -ieq '.dmp') {
                $item.FullName.Substring($Game.Win64.Length+1).Replace('\','/')
            }
        }
    }
}

function Get-QuickDriveRemovalPlan {
    $ErrorActionPreference = 'Stop'
    $g = Find-QuickDriveGame
    $r = Get-QdReceipt $g
    if (!$r) { throw 'This copy of the launcher does not own the installed files.' }
    $files = [ordered]@{}
    foreach ($name in (Get-QdManifest $r.Bridge).Keys) {
        $dst = Join-Path $g.Win64 $name
        Assert-QdPlainPath $dst
        if ([IO.File]::Exists($dst)) {
            if ((Get-QdFileHash $dst) -cne $r.Files.$name) { throw "An owned file was edited. Review it before removal: $dst" }
            $files[$name] = $r.Files.$name
        }
        $tempName = "$name.$($r.Transaction).partial"
        $temp = Join-Path $g.Win64 $tempName
        Assert-QdPlainPath $temp
        if ([IO.File]::Exists($temp)) { $files[$tempName] = Get-QdFileHash $temp }
    }
    $outputs = @(Get-QdRuntimeOutputs $g)
    $recovery = Join-Path (Join-Path (Get-QuickDriveDataPath) 'removed-runtime') $r.Transaction
    $id = Get-QdPlanId $g $files 'remove' ($r.Transaction + ';' + (($outputs | Sort-Object) -join ';'))
    $desc = "Remove the following owned files from`n$($g.Win64)`n`n" + ($files.Keys -join "`n")
    if ($outputs.Count) {
        $desc += "`n`nArchive these runtime outputs to $recovery`n" + ($outputs -join "`n")
    }
    $desc += "`n`nThe receipt will be cleared and empty setup directories removed. Other mods and menu tables stay in place.`n`nPlan $id"
    return [pscustomobject]@{ Id=$id; Description=$desc; Files=$files; Game=$g; Outputs=$outputs; Recovery=$recovery; Receipt=$r }
}

function Uninstall-QuickDrive {
    param([Parameter(Mandatory)][string]$Approval)
    $ErrorActionPreference = 'Stop'
    $lock = Enter-QdSetupLock
    try {
        Assert-QuickDriveGameClosed
        $p = Get-QuickDriveRemovalPlan
        if ($Approval -cne $p.Id) { throw 'Approval does not match the current removal plan.' }
        $record = $p.Receipt
        $record.State = 'removing'
        Write-QdReceipt $record
        # Remove the loader first, disabling it before removing the script and supporting files.
        $files = @()
        if ($p.Files.Contains('dwmapi.dll')) { $files += 'dwmapi.dll' }
        $files += @($p.Files.Keys | Where-Object { $_ -ne 'dwmapi.dll' })
        foreach ($name in $files) {
            $path = Join-Path $p.Game.Win64 $name
            Assert-QdPlainPath $path
            if ((Get-QdFileHash $path) -cne $p.Files[$name]) { throw "File changed during removal: $path" }
            [IO.File]::Delete($path)
        }
        foreach ($rel in $p.Outputs) {
            $source = Join-Path $p.Game.Win64 $rel
            $archive = Join-Path $p.Recovery $rel
            Assert-QdPlainPath $source
            Assert-QdPlainPath $archive
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($archive))
            if (![IO.File]::Exists($archive)) { [IO.File]::Copy($source,$archive,$false) }
            if ((Get-QdFileHash $source) -cne (Get-QdFileHash $archive)) { throw "Preserve this runtime output manually: $source" }
            [IO.File]::Delete($source)
        }
        $dirs = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($rel in (@((Get-QdManifest $record.Bridge).Keys) + @($p.Outputs) + 'ue4ss/cache/file')) {
            $dir = [IO.Path]::GetDirectoryName([IO.Path]::GetFullPath((Join-Path $p.Game.Win64 $rel)))
            while ($dir.StartsWith($p.Game.Win64+'\',[StringComparison]::OrdinalIgnoreCase)) {
                [void]$dirs.Add($dir)
                $dir = [IO.Path]::GetDirectoryName($dir)
            }
        }
        foreach ($dir in ($dirs | Sort-Object { $_.Length } -Descending)) {
            Assert-QdPlainPath $dir
            if ([IO.Directory]::Exists($dir) -and !([IO.Directory]::GetFileSystemEntries($dir)).Length) {
                [IO.Directory]::Delete($dir,$false)
            }
        }
        [IO.File]::Delete((Get-QdReceiptPath))
    } finally { $lock.Dispose() }
}
