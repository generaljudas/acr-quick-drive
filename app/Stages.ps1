# Installed-stage management uses a versioned packaged service, never a sibling checkout.
$script:QDStageProviderCache = $null

function Get-QDStageProvider {
    param([string]$Root=(Split-Path -Parent $PSScriptRoot),
          [string]$DataPath=(Join-Path $env:LOCALAPPDATA 'CreatorRallyQuickDrive'),[string]$ServiceRoot)
    $bundled = Join-Path $Root 'providers/contour'
    $expectedManifest = $null
    if ($ServiceRoot) {
        $service=[IO.Path]::GetFullPath($ServiceRoot)
    } elseif ([IO.File]::Exists((Join-Path $bundled 'SERVICE-MANIFEST.json'))) {
        $service = [IO.Path]::GetFullPath($bundled)
    } else {
        $pointer = Join-Path $DataPath 'providers/contour.json'
        if (![IO.File]::Exists($pointer)) { throw [IO.FileNotFoundException]::new('To uninstall or restore tracks here, register the optional Contour stage-management service. You can still drive installed tracks or manage them with their original installer.', $pointer) }
        $location = [IO.File]::ReadAllText($pointer) | ConvertFrom-Json
        if ($location.format -cne 'acr-stage-manager-location/1' -or
            $location.manifest_sha256 -notmatch '\A[0-9a-f]{64}\z') { throw 'The stage-management service registration is invalid.' }
        $service = [IO.Path]::GetFullPath([string]$location.root)
        $expectedManifest = [string]$location.manifest_sha256
    }
    $manifestPath = Join-Path $service 'SERVICE-MANIFEST.json'
    $manifestHash = (Get-FileHash -LiteralPath $manifestPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($expectedManifest -and $expectedManifest -cne $manifestHash) { throw 'The stage-management service changed. Restore the complete package.' }
    $manifest = [IO.File]::ReadAllText($manifestPath) | ConvertFrom-Json
    if ($manifest.format -cne 'acr-stage-manager-package/1' -or
        $manifest.provider.id -cne 'contour-lidar' -or
        $manifest.provider.protocol -cne 'contour-stage-management/1' -or
        $manifest.provider.python -cne 'runtime/python/python.exe' -or
        $manifest.provider.script -cne 'stage_management.py') { throw 'This stage-management service is not supported.' }
    $prefix = $service.TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
    # Recheck every file on each invocation. Avoid thousands of PowerShell
    # provider and hashing cmdlet calls on the interactive uninstall path.
    $hash = if ($PSVersionTable.PSEdition -eq 'Desktop') { [Security.Cryptography.SHA256Cng]::new() }
            else { [Security.Cryptography.SHA256]::Create() }
    try {
        foreach ($entry in $manifest.files.PSObject.Properties) {
            if ([IO.Path]::IsPathRooted($entry.Name) -or $entry.Value -notmatch '\A[0-9a-f]{64}\z') { throw 'Invalid stage-service manifest path.' }
            $file = [IO.Path]::GetFullPath([IO.Path]::Combine($service,$entry.Name))
            if (!$file.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)) { throw 'Stage-service file escapes its package.' }
            if ([IO.File]::GetAttributes($file) -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Directory)) {
                throw ('Invalid stage-management service file: ' + $entry.Name)
            }
            $stream = [IO.File]::OpenRead($file)
            try { $digest = [BitConverter]::ToString($hash.ComputeHash($stream)).Replace('-','').ToLowerInvariant() }
            finally { $stream.Dispose() }
            if ($digest -cne $entry.Value) { throw ('The stage-management service file changed: ' + $entry.Name) }
        }
    } finally { $hash.Dispose() }
    foreach ($required in @('stage_management.py','runtime/python/python.exe')) {
        if (!$manifest.files.PSObject.Properties[$required]) { throw 'The stage-management service is incomplete.' }
    }
    $script:QDStageProviderCache = [pscustomobject]@{
        Root=$service; Manifest=$manifestHash; Executable=(Join-Path $service 'runtime/python/python.exe');
        Script=(Join-Path $service 'stage_management.py')
        PermanentUninstall=($manifest.provider.permanent_uninstall -eq $true)
    }
    return $script:QDStageProviderCache
}

function Invoke-QDStageService {
    param([ValidateSet('list','plan','apply','recover','discard','copies','restore','delete-copy','register-workspace')][string]$Action,
          [string]$Stage,[string]$PlanId,[string]$Approval,
          [string]$GameRoot,[object]$Provider,[string]$Workspace)
    if (!$Provider) { $Provider = Get-QDStageProvider }
    if ($Action -eq 'plan' -and $Stage -notmatch '\Alidar-[0-9a-f]{12}\z') { throw 'Choose a supported installed stage.' }
    if ($Action -in 'apply','recover','restore','delete-copy' -and ($PlanId -notmatch '\A[0-9a-f]{24}\z' -or $Approval -cne $PlanId)) {
        throw 'Approve the exact displayed stage-removal plan.'
    }
    if ($Action -eq 'discard' -and $PlanId -notmatch '\A[0-9a-f]{24}\z') { throw 'Choose an exact removal review.' }
    if ($Action -eq 'plan' -and !$Provider.PermanentUninstall) {
        throw 'Register Contour Stage Manager 1.0.0-preview.8 or later to uninstall without a backup and support newer Contour menus.'
    }
    if ($Action -in 'plan','apply','recover','restore') { Assert-QuickDriveGameClosed }
    $arguments = @('-I','-B',$Provider.Script,$Action)
    if ($Action -eq 'plan') { $arguments += @('--stage',$Stage,'--permanent') }
    if ($Action -in 'apply','recover','restore','delete-copy') { $arguments += @('--id',$PlanId,'--approval',$Approval) }
    if ($Action -eq 'discard') { $arguments += @('--id',$PlanId) }
    if ($Action -eq 'register-workspace') {
        if (!$Workspace -or ![IO.Directory]::Exists($Workspace)) {throw 'Choose an existing Contour workspace.'}
        $arguments += @('--workspace',[IO.Path]::GetFullPath($Workspace).TrimEnd('\'))
    }
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $Provider.Executable
    $start.Arguments = (($arguments | ForEach-Object { '"' + ([string]$_).Replace('"','\"') + '"' }) -join ' ')
    $start.WorkingDirectory = $Provider.Root
    $start.UseShellExecute=$false; $start.CreateNoWindow=$true
    $start.RedirectStandardOutput=$true; $start.RedirectStandardError=$true
    $start.StandardOutputEncoding=New-Object Text.UTF8Encoding($false)
    $start.StandardErrorEncoding=New-Object Text.UTF8Encoding($false)
    foreach ($key in @('CONTOUR_DATA','CONTOUR_GAME_ROOT','ACR_STAGE_LAB','PYTHONPATH','PYTHONHOME')) { $start.EnvironmentVariables.Remove($key) }
    $start.EnvironmentVariables['PYTHONIOENCODING']='utf-8'
    if ($GameRoot) { $start.EnvironmentVariables['CONTOUR_GAME_ROOT']=$GameRoot }
    $process=New-Object Diagnostics.Process
    $process.StartInfo=$start
    $started=$false
    try {
        $started=$process.Start()
        $stdout=$process.StandardOutput.ReadToEndAsync(); $stderr=$process.StandardError.ReadToEndAsync()
        while (!$process.WaitForExit(75)) {
            if ($Action -ne 'list' -and 'System.Windows.Forms.Application' -as [type]) { [Windows.Forms.Application]::DoEvents() }
        }
        $raw=$stdout.Result; $errorText=$stderr.Result
        try { $result=$raw | ConvertFrom-Json } catch { throw ('The stage service returned an unreadable response. ' + $errorText) }
        if ($process.ExitCode -ne 0 -or $result.state -eq 'error') {
            throw $(if ($result.detail) { [string]$result.detail } else { 'Stage management failed. ' + $errorText })
        }
        if ($result.protocol -cne 'contour-stage-management/1') { throw 'Unexpected stage-management response.' }
        if ($Action -eq 'plan' -and ($result.permanent -ne $true -or $result.recovery)) {
            throw 'Stage Manager did not confirm permanent removal. Update the registered service.'
        }
        return $result
    } finally {
        try {
            # The installed-stages dialog can cancel its read-only scan when closed.
            if ($Action -eq 'list' -and $started -and !$process.HasExited) {
                try { $process.Kill() } catch [InvalidOperationException] { } # Already exited.
            }
        } finally { $process.Dispose() }
    }
}

function Get-QuickDriveInstalledStages {
    param([Parameter(Mandatory)][string]$GameRoot,[Parameter(Mandatory)][string]$Build,
          [string]$Bridge,[string]$DataPath=(Join-Path $env:LOCALAPPDATA 'CreatorRallyQuickDrive'))
    $catalog=Get-QuickDriveCatalog -GameRoot $GameRoot -Build $Build -Bridge $Bridge -DataPath $DataPath
    $stockWorlds=@((Get-QuickDriveStockChoices).Stages | Select-Object -ExpandProperty World -Unique)
    $rows=@{}; $pending=@(); $providerError=''; $serviceMissing=$false; $hasBackups=$false
    try {
        $managed=Invoke-QDStageService -Action list -GameRoot $GameRoot
        $pending=@($managed.pending)
        # Older services have no inventory flag but may still have recoverable stages.
        $hasBackups=$managed.has_backups -ne $false
        foreach ($row in @($managed.stages)) {
            $mods=Join-Path $GameRoot 'acr/Content/Paks/~mods'
            if ($row.build -cne $Build -or [IO.Path]::GetFullPath($row.destination).TrimEnd('\') -ine [IO.Path]::GetFullPath($mods).TrimEnd('\')) { continue }
            $rows[$row.world]=[pscustomobject]@{Id=$row.id;World=$row.world;Name=$row.name;Bytes=[long]$row.bytes;
                CanUninstall=[bool]$row.can_uninstall;Reason=[string]$row.reason;Managed=$true}
        }
    } catch [IO.FileNotFoundException] {
        $serviceMissing=$true
        $providerError=$_.Exception.Message
    } catch { $providerError=$_.Exception.Message }
    foreach ($row in @($catalog.Stages)) {
        if ($row.World -in $stockWorlds -or $rows.ContainsKey($row.World)) { continue }
        $rows[$row.World]=[pscustomobject]@{Id=$row.Id;World=$row.World;Name=$row.Name;Bytes=0;
            CanUninstall=$false;Managed=$false;Reason=$(if ($providerError) {$providerError} else {'No supported installation record. Use the original mod installer.'})}
    }
    foreach ($row in $catalog.Unregistered) {
        if ($rows.ContainsKey($row.World)) { continue }
        $rows[$row.World]=[pscustomobject]@{Id='';World=$row.World;Name="$($row.Name) (needs menu)";Bytes=0;
            CanUninstall=$false;Managed=$false;Reason='No matching menu entry. Quick Drive checks automatically on return to the picker. Use Merge menu to retry.'}
    }
    return [pscustomobject]@{Stages=@($rows.Values | Sort-Object Name,Id);Pending=$pending;ServiceError=$providerError;ServiceMissing=$serviceMissing;HasBackups=$hasBackups}
}

function Format-QDStageSize([long]$Bytes) {
    if ($Bytes -ge 1GB) { return ('{0:0.00} GB' -f ($Bytes / 1GB)) }
    return ('{0:0} MB' -f ($Bytes / 1MB))
}
