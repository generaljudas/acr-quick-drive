if ('QuickDriveScripts' -as [type]) { . ([QuickDriveScripts]::Load('Liveries.ps1')) }
else { . (Join-Path $PSScriptRoot 'Liveries.ps1') }
# Host side of the single-player session protocol. Windows PowerShell 5.1.
$script:QDTimeLabels = [ordered]@{
    default='Game setting'; morning='Morning'; noon='Noon'
    evening='Evening light'; night='Night'
}
$script:QDWeatherLabels = [ordered]@{
    default='Game setting'; clear='Clear'; lightclouds='Light clouds'; heavyclouds='Heavy clouds'
    lightrain='Light rain'; heavyrain='Heavy rain'; storm='Storm'; lightfog='Light fog'; heavyfog='Heavy fog'
    lightsnow='Light snow'; heavysnow='Heavy snow'; blizzard='Blizzard'
}

# Native minimums in OptionHandlerStartingTrackWetness on build 26756580.
$script:QDMinWetness = @{lightrain=20; heavyrain=25; storm=25}

function Get-QDWetnessOptions([string]$Weather) {
    [pscustomobject]@{id='default'; name='Game setting'}
    for ($percent = [int]$script:QDMinWetness[$Weather]; $percent -le 100; $percent += 5) {
        $name = "$percent%"
        if ($percent -eq 0) { $name += ' (dry)' }
        if ($percent -eq 100) { $name += ' (fully wet)' }
        [pscustomobject]@{id=[string]$percent; name=$name}
    }
}

function Test-QDSnowAllowed([string]$World, [string]$Build) {
    # Only these location configs enable snow on 26756580. Contour inherits Wales.
    return $Build -ceq '26756580' -and ($World -cmatch '\AContourLidar[a-f0-9]{12}\z' -or
        $World -cin 'WalesS3HafrenNorth','WalesS4HafrenSouth','AlsaceS2Munster','AlsaceS4Saverne',
                   'MonteCarloS1Bollene','MonteCarloS2Sisteron','SwedenS1Vargasen','SwedenS3Fredriksberg','LivignoIceDrivingSchool')
}

function Get-QDSnowOptions([string]$World, [string]$Build) {
    [pscustomobject]@{id='default'; name='Game setting'}
    if (Test-QDSnowAllowed $World $Build) {
        for ($percent = 0; $percent -le 100; $percent += 5) {
            [pscustomobject]@{id=[string]$percent; name="$percent%"}
        }
    }
}

function Get-QDWeatherOptions([string]$World, [string]$Build) {
    $snow = Test-QDSnowAllowed $World $Build
    foreach ($key in $script:QDWeatherLabels.Keys) {
        if (!$snow -and $key -cin 'lightsnow','heavysnow','blizzard') { continue }
        $key
    }
}

# UE sky CardinalHours for Steam build 26756580. A unit is 1/100 of an hour.
# The Contour-generated LiDAR worlds inherit the Hafren South sky.
$script:QDDaylight = @{
    AlsaceS2Munster          = @(690, 2001)
    AlsaceS4Saverne          = @(696, 1998)
    GreeceS3Elatia           = @(497, 1991)
    GreeceS4Loutraki         = @(514, 1978)
    LivignoIceDrivingSchool  = @(709, 1792)
    MonteCarloS2Sisteron     = @(808, 1752)
    SwedenS1Vargasen         = @(785, 1671)
    SwedenS3Fredriksberg     = @(781, 1667)
    WalesS3HafrenNorth       = @(735, 1649)
    WalesS4HafrenSouth       = @(735, 1649)
}

function Get-QDTimeOptions([string]$World, [string]$Build) {
    # Use conservative daylight hours for worlds with no verified sky schedule.
    $morning = 9 * 60
    $evening = 15 * 60
    if ($Build -ceq '26756580') {
        if ($World -cmatch '\AContourLidar[a-f0-9]{12}\z') { $World = 'WalesS4HafrenSouth' }
        if ($World -ceq 'MonteCarloS1Bollene') { $World = 'MonteCarloS2Sisteron' }
        if ($script:QDDaylight.ContainsKey($World)) {
            $sunrise, $sunset = $script:QDDaylight[$World]
            $morning = [int](5 * [Math]::Round(($sunrise * 0.6 + 45) / 5))
            $evening = [int](5 * [Math]::Round(($sunset * 0.6 - 45) / 5))
        }
    }
    $minutes = @{morning=$morning; noon=720; evening=$evening; night=1380}
    foreach ($key in $script:QDTimeLabels.Keys) {
        if ($key -ceq 'default') {
            [pscustomobject]@{id=$key; name=$script:QDTimeLabels[$key]; minute=$null; clock=$null}
        } else {
            $minute = $minutes[$key]
            $clock = '{0:00}:{1:00}' -f [Math]::Floor($minute / 60),($minute % 60)
            [pscustomobject]@{id=$key; name=('{0} ({1})' -f $script:QDTimeLabels[$key],$clock); minute=$minute; clock=$clock}
        }
    }
}

function Write-QDText([string]$Path, [string]$Text) {
    $tmp = $Path + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
    try {
        [IO.File]::WriteAllText($tmp, $Text, (New-Object Text.UTF8Encoding($false)))
        if ([IO.File]::Exists($Path)) {
            [IO.File]::Replace($tmp, $Path, [System.Management.Automation.Language.NullString]::Value)
        } else {
            [IO.File]::Move($tmp, $Path)
        }
    } finally {
        if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) }
    }
}

function Read-QDRequest([string]$Bridge) {
    $file = Join-Path $Bridge 'last-session.json'
    if ([IO.File]::Exists($file)) {
        return ([IO.File]::ReadAllText($file) | ConvertFrom-Json -ErrorAction Stop)
    }
}

function Get-QDState([string]$Bridge, $Request) {
    if (!$Request) { return [pscustomobject]@{state='idle'; detail='Ready.'} }
    $id = [string]$Request.id
    if ($id -cnotmatch '\A[a-f0-9]{32}\z') { throw 'The last request is unreadable.' }
    $state = 'waiting'
    $detail = 'Waiting for ACR to initialize.'
    try {
        $line = [IO.File]::ReadAllText((Join-Path $Bridge 'status.txt')).TrimEnd()
        if ($line -cmatch "^ACRS1 $id (waiting|setup|starting|park|error) ([^\r\n]+)$") {
            $state = $Matches[1]
            $detail = $Matches[2]
        }
    } catch [IO.IOException] { } # The adapter publishes a new status between reads.
    if ($state -ceq 'park') {
        $proof = 'Service park confirmed {0} {1} {2} {3}' -f $Request.stage,$Request.car,$Request.mode,$Request.world
        if ($Request.time_of_day -and $Request.time_of_day -cne 'default') {
            $proof += ' ' + $Request.time_of_day
            if ($Request.start_clock) { $proof += ' ' + $Request.start_clock }
        }
        if ($Request.weather -and $Request.weather -cne 'default') { $proof += ' ' + $Request.weather }
        if ($null -ne $Request.wetness_percent) { $proof += " wetness=$($Request.wetness_percent)%" }
        if ($null -ne $Request.snow_percent) { $proof += " snow=$($Request.snow_percent)%" }
        if ($Request.livery_token) { $proof += " livery=$($Request.livery_token)" }
        if ($Request.mode -ceq 'weekend') { $proof += " calendar=$($Request.calendar)" }
        if ($detail -cne $proof) {
            $state = 'error'
            $detail = 'The service park did not match the requested session settings.'
        }
    }
    if ($state -notin 'park','error') {
        if ([IO.File]::Exists((Join-Path $Bridge "cancel-$id.txt"))) {
            $state = 'cancelled'
            $detail = 'Cancelled. A stage load already in progress may finish.'
        } elseif ([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() -ge [long]$Request.expires) {
            $state = 'expired'
            $detail = 'ACR did not confirm the service park within five minutes.'
        }
    }
    [pscustomobject]@{id=$id; state=$state; detail=$detail}
}

function Resolve-QDSelection($Catalog, [string]$Build, [string]$Stage, [string]$Car, [string]$Mode,
                             [string]$TimeOfDay='default', [string]$Weather='default', [string]$Wetness='default', [string]$Snow='default') {
    if ($TimeOfDay -cnotin $script:QDTimeLabels.Keys) { throw 'Choose an available time of day.' }
    if ($Mode -cnotin 'hotlap','freedrive') { throw 'Choose a local Hot Lap or Free Roam session.' }
    if (!$Stage) { $Stage = $Catalog.Saved.Stage }
    if (!$Car) { $Car = $Catalog.Saved.Car }
    $stageRows = @($Catalog.Stages | Where-Object { $_.Id -ceq $Stage })
    $carRows = @($Catalog.Cars | Where-Object { $_.Id -ceq $Car })
    if ($stageRows.Count -ne 1 -or $carRows.Count -ne 1) {
        throw 'Choose an available stage and car. Use Catalog to list their IDs.'
    }
    $world = [string]$stageRows[0].World
    foreach ($value in @($Stage,$Car,$world)) {
        if ($value -cnotmatch '\A[A-Za-z0-9_]{1,120}\z') { throw 'Invalid selection identifier.' }
    }
    if ($Build -cnotmatch '\A[0-9]+\z') { throw 'Unrecognized Steam build.' }
    if ($Weather -cnotin @(Get-QDWeatherOptions $world $Build)) { throw 'Choose available weather for this stage.' }
    $percent = $null
    if ($Wetness -cne 'default') {
        if ($Wetness -cnotmatch '\A(?:0|[1-9][0-9]?|100)\z') { throw 'Choose a whole wetness percentage from 0 to 100.' }
        $percent = [int]$Wetness
        $minimum = [int]$script:QDMinWetness[$Weather]
        if ($percent -lt $minimum) { throw "$($script:QDWeatherLabels[$Weather]) requires at least $minimum% starting road wetness." }
    }
    $snowPercent = $null
    if ($Snow -cne 'default') {
        if (!(Test-QDSnowAllowed $world $Build)) { throw 'Starting snow cover is unavailable on this stage.' }
        if ($Snow -cnotmatch '\A(?:0|[1-9][0-9]?|100)\z') { throw 'Choose a whole snow percentage from 0 to 100.' }
        $snowPercent = [int]$Snow
    }
    $time = Get-QDTimeOptions $world $Build | Where-Object id -CEQ $TimeOfDay
    [pscustomobject]@{stage=$Stage; car=$Car; world=$world; mode=$Mode; time_of_day=$TimeOfDay; weather=$Weather; build=$Build;
        wetness_percent=$percent; snow_percent=$snowPercent; start_minute=$time.minute; start_clock=$time.clock; stage_name=$stageRows[0].Name; car_name=$carRows[0].Name}
}

function Assert-QDGameClosed {
    if (@(Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $_.ProcessName -match '^(acr($|-)|AssettoCorsaRally)'
    }).Count) { throw 'Close Assetto Corsa Rally before starting a new session.' }
}

function Backup-QDProfile([string]$Bridge) {
    $save = Join-Path $env:LOCALAPPDATA 'acr\Saved\SaveGames\PlayerDataSaveSlot.sav'
    if (![IO.File]::Exists($save)) { return }
    $data = [IO.File]::ReadAllBytes($save)
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $hash = [BitConverter]::ToString($sha.ComputeHash($data)).Replace('-','').ToLowerInvariant() }
    finally { $sha.Dispose() }
    $dir = Join-Path (Split-Path -Parent $Bridge) 'backups'
    [void][IO.Directory]::CreateDirectory($dir)
    $backup = Join-Path $dir "before-session-$hash.sav"
    if (![IO.File]::Exists($backup)) {
        $tmp = $backup + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
        try {
            [IO.File]::WriteAllBytes($tmp, $data)
            [IO.File]::Move($tmp, $backup)
        } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
    }
    if ((Get-FileHash -LiteralPath $backup -Algorithm SHA256).Hash.ToLowerInvariant() -cne $hash) {
        throw 'Could not verify the local player-save backup.'
    }
    $backup
}

function Start-QDSteam {
    # Steam performs its ordinary startup. Only the local adapter chooses the session.
    Start-Process 'steam://rungameid/3917090' -ErrorAction Stop
}

function Stop-QDRequest([string]$Bridge, [string]$RequestId) {
    $request = Read-QDRequest $Bridge
    if ($RequestId -cnotmatch '\A[a-f0-9]{32}\z' -or !$request -or $RequestId -cne $request.id) {
        throw 'The cancellation must match the current request.'
    }
    $result = Get-QDState $Bridge $request
    if ($result.state -notin 'park','error','expired','cancelled') {
        Write-QDText (Join-Path $Bridge "cancel-$RequestId.txt") ($RequestId + [char]10)
    }
    Get-QDState $Bridge $request
}

function Close-QDLaunch($Run) {
    try {
        $res = Get-QDState $Run.Bridge $Run.Request
        if ($res.state -notin 'park','error','expired','cancelled') {
            [void](Stop-QDRequest $Run.Bridge $Run.Request.id)
        }
        $requestFile = Join-Path $Run.Bridge $Run.RequestFile
        try {
            if ([IO.File]::ReadAllText($requestFile) -ceq $Run.Wire) {
                [IO.File]::Delete($requestFile)
            }
        } catch [IO.FileNotFoundException] { } # The game claimed it first.
        [IO.File]::Delete((Join-Path $Run.Bridge ('skip-logos-' + $Run.Request.id + '.txt')))
    } finally { $Run.Lock.Dispose() }
}

function Test-QDRallyPark($Install,[string]$Id,[int]$Seconds=15) {
    if (!$Install.Ready -or $Id -cnotmatch '\A[a-f0-9]{32}\z') { return $false }
    $b = $Install.Bridge
    $prior = Read-QDRequest $b
    if ($prior.id -cne $Id -or !$prior.rally -or (Get-QDState $b $prior).state -cne 'park') { return $false }
    $ping = Join-Path $b "ping-$Id.txt"
    $pong = Join-Path $b "pong-$Id.txt"
    $nonce = [guid]::NewGuid().ToString('N')
    $timer = [Diagnostics.Stopwatch]::StartNew()
    try {
        Write-QDText $ping $nonce
        do {
            Start-Sleep -Milliseconds 250
            try { if ([IO.File]::ReadAllText($pong) -ceq $nonce) { return $true } }
            catch [IO.IOException] { }
        } while ($timer.Elapsed.TotalSeconds -lt $Seconds)
        return $false
    } finally {
        [IO.File]::Delete($ping)
        [IO.File]::Delete($pong)
    }
}

function Start-QDLaunch([string]$Stage, [string]$Car, [string]$Mode, [bool]$SkipLogos,
                        [string]$TimeOfDay='default', [string]$Weather='default', [string]$Wetness='default',
                        [string]$Livery='', [string]$Snow='default', [switch]$Rally, [string]$PreviousId='', [string]$Calendar='') {
    if (!$PreviousId) { Assert-QDGameClosed }
    if (($Rally -or $Calendar) -and ($Mode -cne 'hotlap' -or $Livery -or 'default' -in @($TimeOfDay,$Weather,$Wetness,$Snow))) {
        throw 'Rally stages require an explicit timed Free Practice selection.'
    }
    $install = Get-QuickDriveInstallation
    if (!$install.Ready) { throw $install.Detail }
    $bridge = $install.Bridge
    $catalog = Get-QuickDriveCatalog -GameRoot $install.GameDirectory -Build $install.Build -Bridge $bridge
    $s = Resolve-QDSelection $catalog $install.Build $Stage $Car $Mode $TimeOfDay $Weather $Wetness $Snow
    if ($Calendar) {
        if ($Rally -or $PreviousId) {
            throw 'Native Weekend requires a new offline session.'
        }
        $rows = @($Calendar.Split(','))
        if ($rows.Count -lt 2 -or $rows.Count -gt 12) { throw 'Choose 2 to 12 Contour stages.' }
        $calendarWire = @()
        foreach ($row in $rows) {
            if ($row -cnotmatch '\A(ContourLidar[a-f0-9]{12}FullForward):(morning|noon|evening|night):([a-z]+):([0-9]{1,3}):([0-9]{1,3})\z') {
                throw 'Invalid Contour calendar row.'
            }
            $item = Resolve-QDSelection $catalog $install.Build $Matches[1] $Car hotlap $Matches[2] $Matches[3] $Matches[4] -Snow $Matches[5]
            if ($item.weather -ceq 'default' -or $item.stage -cne ($item.world + 'FullForward')) { throw 'Invalid native stage.' }
            $calendarWire += "$($item.stage):$($item.start_minute):$($item.weather):$($item.wetness_percent):$($item.snow_percent)"
        }
        if ($calendarWire[0] -cne "$($s.stage):$($s.start_minute):$($s.weather):$($s.wetness_percent):$($s.snow_percent)") {
            throw 'First stage differs from the calendar.'
        }
    }
    if ($Snow -cne 'default' -and $install.NeedsSnowAdapter) { throw 'Update the external session add-on to set starting snow cover.' }
    if ($Livery -and $install.LegacyAdapter) { throw 'The external session add-on needs a livery update. Choose Game setting in the gear menu to use the current add-on.' }
    $liveryToken = Get-QDLiveryToken $s.car $Livery
    [void][IO.Directory]::CreateDirectory($bridge)
    $lock = $null
    $run = $null
    try {
        try {
            $lock = [IO.File]::Open((Join-Path $bridge 'launcher.lock'), 'OpenOrCreate','ReadWrite','ReadWrite')
            $lock.Lock(0,1)
        } catch [IO.IOException] { throw 'Another launcher or setup operation is active.' }
        $previous = Read-QDRequest $bridge
        $previousState = Get-QDState $bridge $previous
        if ($previousState.state -in 'waiting','setup','starting') {
            throw 'A session request is already pending. Cancel it or wait for it to expire.'
        }
        if ($PreviousId) {
            if (!$Rally -or $previous.car -cne $s.car -or !(Test-QDRallyPark $install $PreviousId 4)) {
                throw 'No matching active rally service park.'
            }
            $requestFile = "next-$PreviousId.txt"
            $SkipLogos = $false
            $backup = $previous.profile_backup
        } else {
            Assert-QDGameClosed
            $requestFile = 'request.txt'
            $backup = Backup-QDProfile $bridge
        }
        $id = [guid]::NewGuid().ToString('N')
        $expiry = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + 300
        $request = [ordered]@{id=$id; expires=$expiry; build=$s.build; mode=$s.mode; stage=$s.stage; car=$s.car;
            world=$s.world; time_of_day=$s.time_of_day; start_minute=$s.start_minute; start_clock=$s.start_clock;
            weather=$s.weather; wetness_percent=$s.wetness_percent; snow_percent=$s.snow_percent; stage_name=$s.stage_name; car_name=$s.car_name; skip_logos=$SkipLogos;
            livery_token=$liveryToken; profile_backup=$backup; rally=[bool]$Rally}
        $fields = "$id $expiry $($s.build) $($s.mode) $($s.stage) $($s.car) $($s.world)"
        $minute = if ($s.time_of_day -ceq 'default') { '-' } else { $s.start_minute }
        if ($null -ne $s.snow_percent) {
            $wet = if ($null -ne $s.wetness_percent) { $s.wetness_percent } else { '-' }
            $wire = "ACRQ8 $fields $($s.time_of_day) $minute $($s.weather) $wet $($s.snow_percent)"
            if ($liveryToken) { $wire += " $liveryToken" }
        } elseif ($liveryToken) {
            $wet = if ($null -ne $s.wetness_percent) { $s.wetness_percent } else { '-' }
            $wire = "ACRQ7 $fields $($s.time_of_day) $minute $($s.weather) $wet $liveryToken"
        } elseif ($null -ne $s.wetness_percent) {
            $wire = "ACRQ5 $fields $($s.time_of_day) $minute $($s.weather) $($s.wetness_percent)"
        } elseif ($s.weather -cne 'default') {
            $wire = "ACRQ4 $fields $($s.time_of_day) $minute $($s.weather)"
        } elseif ($s.time_of_day -cne 'default') {
            $wire = "ACRQ3 $fields $($s.time_of_day) $($s.start_minute)"
        } else {
            $wire = "ACRQ1 $fields"
        }
        if ($Calendar) {
            $request.mode = 'weekend'
            $request.calendar = $calendarWire -join ','
            $wire = "ACRQ9 $id $expiry $($s.build) weekend $($s.stage) $($s.car) $($s.world) $($s.time_of_day) $($request.calendar)"
        }
        $wire += [char]10
        Write-QDText (Join-Path $bridge 'last-session.json') ($request | ConvertTo-Json -Compress)
        $run = [pscustomobject]@{Request=[pscustomobject]$request; Wire=$wire; Lock=$lock;
            Bridge=$bridge; RequestFile=$requestFile; Timer=[Diagnostics.Stopwatch]::StartNew()}
        if ($SkipLogos) { Write-QDText (Join-Path $bridge "skip-logos-$id.txt") ($id + [char]10) }
        if ($Rally) { Write-QDText (Join-Path $bridge "rally-$id.txt") ($id + [char]10) }
        Write-QDText (Join-Path $bridge $requestFile) $wire
        if (!$PreviousId) { Start-QDSteam }
        return $run
    } catch {
        if ($run) { Close-QDLaunch $run } elseif ($lock) { $lock.Dispose() }
        throw
    }
}
