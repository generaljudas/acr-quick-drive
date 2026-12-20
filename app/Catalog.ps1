# Offline selection catalog. The row IDs are interoperability keys for the audited
# Steam build. Stock distances are audited from that build's TracksVariants table.
if ('QuickDriveScripts' -as [type]) { . ([QuickDriveScripts]::Load('Workshop.ps1')) }
else { . (Join-Path $PSScriptRoot 'Workshop.ps1') }

function Get-QuickDriveStockChoices {
    $lengths = Read-QuickDriveCatalogFile (Join-Path $PSScriptRoot 'StockStageLengths.json')
    # Region, picker name, variant row prefix, world object, split prefix, split names.
    # The Welsh variant row prefixes really are spelled "Weles".
    $routes = @(
        ,@('Alsace', 'Munster Valley', 'AlsaceS2Munster', 'AlsaceS2Munster', 'Short', @('Luttenbach', 'Petit Ballon'))
        ,@('Alsace', 'Saverne Forest', 'AlsaceS4Saverne', 'AlsaceS4Saverne', 'Short', @('Obersteigen'))
        ,@('Monte Carlo', 'La Bollene to Peira Cava', 'MonteCarloS1Bollene', 'MonteCarloS1Bollene', 'Cut', @('La Bollene to Turini', 'Turini to Peira Cava', "Pra d'Alart"))
        ,@('Monte Carlo', 'Sisteron to Saint-Geniez', 'MonteCarloS2Sisteron', 'MonteCarloS2Sisteron', 'Cut', @('Sisteron to Mezien', 'Mezien to Saint-Geniez'))
        ,@('Wales', 'Cwmbiga to Afon Biga', 'WelesS3HafrenNorth', 'WalesS3HafrenNorth', 'Cut', @('Cwmbiga to Fedw Fain', 'Banc Gwyn to Afon Biga'))
        ,@('Wales', 'Afon Bidno to Severn', 'WelesS4HafrenSouth', 'WalesS4HafrenSouth', 'Cut', @())
        ,@('Livigno', 'Ice driving circuit', 'LivignoTestTrack01', 'LivignoIceDrivingSchool', '', @())
        ,@('Greece', 'Elatia to Zeli', 'GreeceS3Elatia', 'GreeceS3Elatia', 'Cut', @('Elatia', 'Zeli'))
        ,@('Greece', 'Loutraki to Aghii Theodori', 'GreeceS4Loutraki', 'GreeceS4Loutraki', 'Cut', @('Loutraki', 'Aghii Theodori'))
        ,@('Sweden', 'Vargasen', 'SwedenS1Vargasen', 'SwedenS1Vargasen', 'Cut', @('Vargasen East', 'Vargasen West', 'Vargasen South'))
        ,@('Sweden', 'Fredriksberg', 'SwedenS3Fredriksberg', 'SwedenS3Fredriksberg', 'Cut', @('Fredriksberg West', 'Fredriksberg East'))
    )
    $stages = [System.Collections.Generic.List[object]]::new()
    foreach ($route in $routes) {
        $splits = @($route[5])
        for ($i = 0; $i -le $splits.Count; $i++) {
            $section = if ($i -eq 0) { 'Full' } else { $route[4] + $i }
            $name = if ($i -eq 0) { $route[1] } else { $splits[$i-1] }
            foreach ($direction in 'Forward', 'Reverse') {
                $id = $route[2] + $section + $direction
                if ($id -ceq 'SwedenS3FredriksbergCut1Reverse') { $id = 'SwedenS3FredriksbergCu1Reverse' }
                $length = $lengths.PSObject.Properties[$id].Value
                $stages.Add([pscustomobject]@{ Id=$id; Name="$name ($direction)"; World=$route[3]; Region=$route[0]; LengthKm=$length })
            }
        }
    }
    # Only these known car rows go into a session request. A description for a
    # custom stage cannot register additional vehicles or session modes.
    $names = [ordered]@{
        AlfaRomeoGTA1300='Alfa Romeo GTA 1300'; AlpineA110='Alpine A110'; AudiQuattroGr4='Audi Quattro Group 4'
        CitroenXsaraWRC='Citroen Xsara WRC'; Fiat124Abarth='Fiat 124 Abarth'; Fiat131Abarth='Fiat 131 Abarth'
        HyundaiI20NRally2='Hyundai i20 N Rally2'; LanciaDeltaIntegraleEvo='Lancia Delta Integrale Evo'
        LanciaDeltaS4='Lancia Delta S4'; LanciaDeltaS4Evo2='Lancia Delta S4 Evo 2'; LanciaFulviaHF='Lancia Fulvia HF'
        LanciaRally037Evo2='Lancia 037 Evo 2'; LanciaStratosHF='Lancia Stratos HF'; MiniCooperS1275='Mini Cooper S 1275'
        Peugeot206='Peugeot 206 WRC'; Peugeot208Rally4='Peugeot 208 Rally4'; Peugeot306IIMaxiKitCar='Peugeot 306 Maxi'
        SkodaFabiaRSRally2='Skoda Fabia RS Rally2'; SubaruImprezaS3='Subaru Impreza S3'; VWPoloGTIR5='Volkswagen Polo GTI R5'
    }
    $cars = @(foreach ($entry in $names.GetEnumerator()) {
        [pscustomobject]@{ Id=$entry.Key; Name=$entry.Value }
    })
    return [pscustomobject]@{ Stages=$stages.ToArray(); Cars=$cars }
}

function Test-QuickDriveCatalogId ($Value) {
    return $Value -is [string] -and $Value -cmatch '\A[A-Za-z][A-Za-z0-9_]{0,119}\z'
}

function Test-QuickDriveCatalogName ($Value) {
    return $Value -is [string] -and ![string]::IsNullOrWhiteSpace($Value) -and
        $Value.Length -le 160 -and $Value -notmatch '[\p{C}]'
}

function Read-QuickDriveCatalogFile ([string]$Path) {
    $file = Get-Item -LiteralPath $Path -ErrorAction Stop
    if ($file.PSIsContainer -or $file.Length -gt 2MB) { throw 'Unexpected catalog size.' }
    return [IO.File]::ReadAllText($file.FullName) | ConvertFrom-Json -ErrorAction Stop
}

function Test-QuickDriveMenuFingerprint ($Signature, [string]$Build, $InstalledTocs) {
    if ($Signature.Count -ne 2 -or $Signature[0] -cne $Build -or $Signature[1].Count -ne $InstalledTocs.Count) {
        return $false
    }
    $seen = @{}
    foreach ($row in $Signature[1]) {
        if ($row.Count -ne 3 -or $seen.ContainsKey([string]$row[0])) { return $false }
        $toc = $InstalledTocs[[string]$row[0]]
        if (!$toc) { return $false }
        $ns = ($toc.LastWriteTimeUtc.Ticks - 621355968000000000L) * 100L
        if ($toc.Length -ne $row[1] -or $ns -ne $row[2]) { return $false }
        $seen[[string]$row[0]] = $true
    }
    return $true
}

function Add-QuickDriveCatalogStage ($Stages, $Id, $Name, $World, $Region, $LengthKm) {
    if (!(Test-QuickDriveCatalogId $Id) -or !(Test-QuickDriveCatalogId $World) -or
        !(Test-QuickDriveCatalogName $Name) -or !(Test-QuickDriveCatalogName $Region) -or $Stages.ContainsKey($Id)) { return }
    $length = $null
    if ($LengthKm -is [ValueType] -and $LengthKm -isnot [bool]) {
        $value = [double]$LengthKm
        if (![double]::IsNaN($value) -and ![double]::IsInfinity($value) -and $value -gt 0 -and $value -le 1000) { $length = $value }
    }
    $Stages[$Id] = [pscustomobject]@{ Id=$Id; Name=$Name; World=$World; Region=$Region; LengthKm=$length }
}

function Get-QuickDriveSavedChoice ($Stages, $Cars, [string]$SavePath) {
    $none = [pscustomobject]@{ Stage=''; Car='' }
    if (![IO.File]::Exists($SavePath)) { return $none }
    try {
        if ((Get-Item -LiteralPath $SavePath -ErrorAction Stop).Length -gt 16MB) { return $none }
        $data = [IO.File]::ReadAllBytes($SavePath)
        $text = [Text.Encoding]::GetEncoding(28591).GetString($data)
        $found = @{}
        # The Free Practice selection stores two consecutive length-prefixed
        # row IDs followed by an array of weather options. Read for defaults only.
        foreach ($stage in $Stages.Keys) {
            $token = $stage + [char]0
            $pos = $text.IndexOf($token, [StringComparison]::Ordinal)
            while ($pos -ge 0) {
                $tail = $pos + $token.Length
                if ($pos -ge 4 -and $tail + 4 -lt $data.Length -and
                    [BitConverter]::ToInt32($data,$pos-4) -eq $token.Length) {
                    $size = [BitConverter]::ToInt32($data,$tail)
                    if ($size -ge 2 -and $size -le 121 -and $tail+4+$size+8 -lt $data.Length) {
                        $carId = $text.Substring($tail+4,$size-1)
                        $at = $tail+4+$size
                        $count = [BitConverter]::ToInt32($data,$at)
                        $keySize = [BitConverter]::ToInt32($data,$at+4)
                        if ($data[$at-1] -eq 0 -and $Cars -ccontains $carId -and $count -in (1..16) -and
                            $keySize -gt 1 -and $keySize -lt 160 -and $at+8+$keySize -le $data.Length -and
                            $text.Substring($at+8,$keySize-1).StartsWith('/Script/acr.WeatherOptions/',[StringComparison]::Ordinal)) {
                            $found["$stage/$carId"] = [pscustomobject]@{Stage=$stage; Car=$carId}
                        }
                    }
                }
                $pos = $text.IndexOf($token,$tail,[StringComparison]::Ordinal)
            }
        }
        if ($found.Count -eq 1) { return @($found.Values)[0] }
    } catch [IO.IOException] { return $none } catch [UnauthorizedAccessException] { return $none }
    return $none
}

function Get-QuickDriveMenuIndex ([string]$Mods) {
    # The game's ~mods mount may itself be a junction to another drive.
    # Walk ordinary children only. A linked child could leave the mount or loop.
    $pending = [Collections.Generic.Stack[string]]::new()
    $pending.Push($Mods)
    $tocs = @{}
    $flat = $true
    while ($pending.Count) {
        $folder = $pending.Pop()
        foreach ($entry in Get-ChildItem -LiteralPath $folder -Force -ErrorAction SilentlyContinue) {
            $linked = $entry.Attributes -band [IO.FileAttributes]::ReparsePoint
            if ($entry.PSIsContainer) {
                if (!$linked) { $pending.Push($entry.FullName) }
                continue
            }
            if ($entry.Extension -ine '.utoc') { continue }
            if ($folder -ine $Mods) { $flat = $false }
            # Descriptors identify a basename. Never let traversal order choose
            # between two providers, even when their indexes have the same hash.
            if ($linked -or $tocs.ContainsKey($entry.Name)) {
                $tocs[$entry.Name] = $null
            } else {
                $tocs[$entry.Name] = $entry
            }
        }
    }
    return [pscustomobject]@{ Tocs=$tocs; Flat=$flat }
}

function Get-QuickDriveCatalog {
    param([Parameter(Mandatory)][string]$GameRoot, [Parameter(Mandatory)][string]$Build,
          [string]$Bridge, [string]$DataPath=(Join-Path $env:LOCALAPPDATA 'CreatorRallyQuickDrive'),
          [string]$SavePath=(Join-Path $env:LOCALAPPDATA 'acr/Saved/SaveGames/PlayerDataSaveSlot.sav'))
    if ($Build -cne '26756580') { throw "Quick Drive has no verified catalog for ACR build $Build." }
    $stock = Get-QuickDriveStockChoices
    $stages = @{}
    foreach ($row in $stock.Stages) { $stages[$row.Id] = $row }
    $mods = Join-Path $GameRoot 'acr/Content/Paks/~mods'
    $index = Get-QuickDriveMenuIndex $mods
    $tocs = $index.Tocs
    if ($Bridge -and $index.Flat) {
        # The project installation can share its private, build-specific catalog
        # with the portable UI. Only accept a scan of this exact mounted mod set.
        $cached = Join-Path (Split-Path -Parent $Bridge) 'session-catalog.json'
        if ([IO.File]::Exists($cached)) {
            try {
                $wrapper = Read-QuickDriveCatalogFile $cached
                if ($wrapper.catalog.build -ceq $Build -and (Test-QuickDriveMenuFingerprint $wrapper.signature $Build $tocs)) {
                    foreach ($p in $wrapper.catalog.stages.PSObject.Properties) {
                        Add-QuickDriveCatalogStage $stages $p.Name $p.Value.label $p.Value.world $p.Value.region $(if ($p.Value.PSObject.Properties['length_km']) { $p.Value.length_km } else { $null })
                    }
                }
            } catch { Write-Verbose "Skipped private catalog: $($_.Exception.Message)" }
        }
    }
    # Legacy descriptors can use distances audited from the exact same provider.
    $legacyLengths = $null
    $legacyPath = Join-Path $DataPath 'stage-lengths.json'
    if ([IO.File]::Exists($legacyPath)) {
        try { $legacyLengths = Read-QuickDriveCatalogFile $legacyPath }
        catch { Write-Verbose "Skipped distance audit: $($_.Exception.Message)" }
    }
    $descriptors = Join-Path $DataPath 'catalogs'
    $specs = @(Get-ChildItem -LiteralPath $descriptors -File -Filter '*.json' -ErrorAction SilentlyContinue | Sort-Object Name)
    $workshop = Find-QDWorkshop -DataPath $DataPath
    if ($workshop) {
        $release = Join-Path $workshop 'releases/ajo-quickdrive.json'
        if ([IO.File]::Exists($release)) { $specs += Get-Item -LiteralPath $release }
    }
    foreach ($spec in $specs) {
        try {
            $d = Read-QuickDriveCatalogFile $spec.FullName
            if ($d.schema -ne 1 -or $d.build -cne $Build -or $d.provider -notmatch '\A[\w. -]+\.utoc\z' -or
                $d.sha256 -notmatch '\A[0-9a-fA-F]{64}\z' -or !$tocs.ContainsKey($d.provider)) { continue }
            $provider = $tocs[$d.provider]
            if (!$provider -or !$provider.Length) { continue }
            $payload = Get-Item -LiteralPath ([IO.Path]::ChangeExtension($provider.FullName,'.ucas')) -Force -ErrorAction SilentlyContinue
            if (!$payload -or $payload.PSIsContainer -or !$payload.Length -or ($payload.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
                (Get-FileHash -LiteralPath $provider.FullName -Algorithm SHA256).Hash -ne $d.sha256) { continue }
            $audited = if ($legacyLengths -and $legacyLengths.PSObject.Properties[$d.sha256]) { $legacyLengths.PSObject.Properties[$d.sha256].Value }
            foreach ($row in @($d.stages)) {
                $length = if ($row.PSObject.Properties['length_km']) { $row.length_km }
                          elseif ($audited -and (Test-QuickDriveCatalogId $row.id) -and $audited.PSObject.Properties[$row.id]) { $audited.PSObject.Properties[$row.id].Value }
                Add-QuickDriveCatalogStage $stages $row.id $row.name $row.world $row.region $length
            }
        } catch { Write-Verbose "Skipped mod descriptor $($spec.Name): $($_.Exception.Message)" }
    }
    $unregistered = [Collections.Generic.List[object]]::new()
    # Launcher imports have no descriptor. Include world indexes and let the
    # active menu supply the variant. Verified descriptors keep precedence.
    $archives = @($tocs.Values | Where-Object { $_ -and $_.Name -notlike 'pakchunk99-ContourPaint*' })
    if (@($archives | Where-Object Name -NotLike 'pakchunk99-ContourMenu*').Count) {
        try {
            if (!('QuickDrive.StageDiscovery' -as [type])) {
                Add-Type -Path (Join-Path $PSScriptRoot 'StageDiscovery.cs') -ErrorAction Stop
            }
            $rows = [QuickDrive.StageDiscovery]::Read([string[]]$archives.FullName, [string[]]$stock.Stages.World)
            foreach ($row in $rows) {
                if (!$row.Id) {
                    $unregistered.Add([pscustomobject]@{ World=$row.World; Name=$row.Name })
                } else {
                    Add-QuickDriveCatalogStage $stages $row.Id $row.Name $row.World $row.Region $row.LengthKm
                }
            }
        } catch { Write-Verbose "Skipped automatic stage discovery: $($_.Exception.Message)" }
    }
    $saved = Get-QuickDriveSavedChoice $stages $stock.Cars.Id $SavePath
    return [pscustomobject]@{ Stages=@($stages.Values | Sort-Object Region,Name,Id); Cars=$stock.Cars; Saved=$saved
        Unregistered=@($unregistered | Where-Object World -NotIn @($stages.Values.World) | Sort-Object World) }
}
