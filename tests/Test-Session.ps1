# Offline host test. Replaces the Steam entry point, install discovery and player-save backup.
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'app/Catalog.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'app/Session.ps1')
$stockChoices = Get-QuickDriveStockChoices
$testBridge = Join-Path ([IO.Path]::GetTempPath()) ('quick-drive-test-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($testBridge)
$testRoot = (Resolve-Path -LiteralPath $testBridge).Path
$testsRun = 0
$testWorld = 'ContourLidar123456789abc'

function Assert-That([bool]$Ok, [string]$Detail) {
    if (!$Ok) { throw $Detail }
}
function Must-Fail($Action, [string]$Expected) {
    $message = $null
    try { & $Action | Out-Null } catch { $message=$_.Exception.Message }
    Assert-That ($message -and $message.Contains($Expected)) "Expected refusal containing '$Expected', got '$message'."
}
function Get-QuickDriveInstallation {
    [pscustomobject]@{Build='26756580'; GameDirectory=$testBridge; Bridge=$testBridge; Ready=$true}
}
function Get-QuickDriveCatalog {
    param($GameRoot, $Build, $Bridge)
    [pscustomobject]@{
        Stages=@([pscustomobject]@{Id='TestGorgeForward'; World=$testWorld; Name='Test Gorge'; Stock=$false}) + $stockChoices.Stages
        Cars=@([pscustomobject]@{Id='TestCar'; Name='Test Car'}) + $stockChoices.Cars
        Saved=[pscustomobject]@{Stage='TestGorgeForward'; Car='TestCar'}
    }
}
function Assert-QDGameClosed { }
function Backup-QDProfile { }
function Start-QDSteam {
    $req = Read-QDRequest $testBridge
    if ($req.mode -ceq 'timeattack') {
        $expected = "ACRQ6 $($req.id) $($req.expires) 26756580 timeattack WelesS4HafrenSouthFullForward SubaruImprezaS3 WalesS4HafrenSouth" + [char]10
        Assert-That ([IO.File]::ReadAllText((Join-Path $testBridge 'request.txt')) -ceq $expected) 'Wrong Time Attack request.'
        return
    }
    $fields = "$($req.id) $($req.expires) 26756580 $($req.mode) TestGorgeForward TestCar $testWorld"
    $expected = "ACRQ1 $fields" + [char]10
    if ($null -ne $req.wetness_percent) {
        $minute = if ($req.time_of_day -ceq 'default') { '-' } else { $req.start_minute }
        $expected = "ACRQ5 $fields $($req.time_of_day) $minute $($req.weather) $($req.wetness_percent)" + [char]10
    } elseif ($req.weather -cne 'default') {
        $minute = if ($req.time_of_day -ceq 'default') { '-' } else { $req.start_minute }
        $expected = "ACRQ4 $fields $($req.time_of_day) $minute $($req.weather)" + [char]10
    } elseif ($req.time_of_day -cne 'default') {
        $expected = "ACRQ3 $fields $($req.time_of_day) $($req.start_minute)" + [char]10
    }
    Assert-That ([IO.File]::ReadAllText((Join-Path $testBridge 'request.txt')) -ceq $expected) 'Wrong session wire format.'
    Assert-That ($req.expires -gt [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) 'Expired request.'
    Assert-That ($req.mode -cin 'freedrive','hotlap') 'Wrong event mode.'
    $marker = Join-Path $testBridge "skip-logos-$($req.id).txt"
    Assert-That (([IO.File]::Exists($marker)) -eq $req.skip_logos) 'Logo marker disagrees with request.'
    if ($req.skip_logos) {
        Assert-That ([IO.File]::ReadAllText($marker) -ceq ($req.id + [char]10)) 'Wrong logo marker.'
    }
    [IO.File]::Move((Join-Path $testBridge 'request.txt'), (Join-Path $testBridge "claimed-$($req.id).txt"))
}
try {
    $catalog = Get-QuickDriveCatalog
    Must-Fail { Resolve-QDSelection $catalog '26756580' '' '' 'online' } 'Choose Hot Lap'
    $stage = 'WelesS4HafrenSouthFullForward'
    $car = 'SubaruImprezaS3'
    Must-Fail { Start-QDLaunch '' $car 'timeattack' $false } 'stock stage'
    Must-Fail { Start-QDLaunch $stage '' 'timeattack' $false } 'stock car'
    Must-Fail { Start-QDLaunch $stage $car 'timeattack' $false 'noon' } 'Game setting'
    Must-Fail { Start-QDLaunch $stage $car 'timeattack' $false 'default' 'clear' } 'Game setting'
    Must-Fail { Start-QDLaunch $stage $car 'timeattack' $false 'default' 'default' '0' } 'Game setting'
    Must-Fail { Resolve-QDSelection $catalog '1234' $stage $car 'timeattack' } '26756580'
    $fake = $catalog.Stages[0]
    $fake.Stock = $true
    $fake.World = 'WalesS4HafrenSouth'
    Must-Fail { Resolve-QDSelection $catalog '26756580' '' $car 'timeattack' } 'stock stage'
    $fake.Stock = $false
    Assert-That (!(Test-Path (Join-Path $testBridge 'request.txt'))) 'Rejected request was published.'
    $run = Start-QDLaunch $stage $car 'timeattack' $false
    try {
        $file = Join-Path $testBridge 'status.txt'
        $prefix = "ACRS1 $($run.Request.id) park Service park confirmed $stage $car"
        Write-QDText $file "$prefix hotlap WalesS4HafrenSouth"
        Assert-That ((Get-QDState $testBridge $run.Request).state -ceq 'error') 'Free Practice was mistaken for Time Attack.'
        Write-QDText $file "$prefix timeattack WalesS4HafrenSouth"
        Assert-That ((Get-QDState $testBridge $run.Request).state -ceq 'park') 'Time Attack park proof failed.'
    } finally { Close-QDLaunch $run }
    Must-Fail { Resolve-QDSelection $catalog '26756580' 'invented' '' 'hotlap' } 'available stage and car'
    Must-Fail { Resolve-QDSelection $catalog '26756580' '' '' 'hotlap' 'default' 'unknown' } 'available weather'
    foreach ($value in '101','-1','1.5','00','4%','rain','') {
        Must-Fail { Resolve-QDSelection $catalog '26756580' '' '' 'hotlap' 'default' 'clear' $value } 'whole wetness percentage'
    }
    foreach ($weather in 'lightrain','heavyrain','storm') {
        $min = if ($weather -ceq 'lightrain') {20} else {25}
        Must-Fail { Resolve-QDSelection $catalog '26756580' '' '' 'hotlap' 'default' $weather ($min-1) } "at least $min%"
        $options = @(Get-QDWetnessOptions $weather)
        Assert-That ($options[0].id -ceq 'default' -and $options[1].id -ceq "$min" -and $options[-1].id -ceq '100') "Wrong minimum for $weather."
    }
    $options = @(Get-QDWetnessOptions 'clear')
    Assert-That ($options.Count -eq 22 -and $options[1].id -ceq '0' -and $options[-1].id -ceq '100') 'Missing wetness choices.'
    $catalog.Stages[0].World = 'GreeceS3Elatia'
    Must-Fail { Resolve-QDSelection $catalog '26756580' '' '' 'hotlap' 'default' 'blizzard' } 'available weather'
    $common = 'default,clear,lightclouds,heavyclouds,lightrain,heavyrain,storm,lightfog,heavyfog'
    foreach ($world in 'GreeceS3Elatia','GreeceS4Loutraki','TestGorge') {
        Assert-That (((Get-QDWeatherOptions $world '26756580') -join ',') -ceq $common) "Wrong weather for $world."
    }
    $presets = @(Get-QDWeatherOptions $testWorld '26756580')
    Assert-That (($presets -join ',') -ceq "$common,lightsnow,heavysnow,blizzard") 'Wrong Contour weather.'
    foreach ($world in 'WalesS4HafrenSouth','ContourLidare87e31c4b60e','ContourLidar39a667ff8c65') {
        $opts = @(Get-QDTimeOptions $world '26756580')
        Assert-That (($opts.clock -join ',') -ceq ',08:05,12:00,15:45,23:00') "Wrong Wales sky times for $world."
    }
    $opts = @(Get-QDTimeOptions 'GreeceS3Elatia' '26756580')
    Assert-That (($opts.clock -join ',') -ceq ',05:45,12:00,19:10,23:00') 'Wrong Greece sky times.'
    $opts = @(Get-QDTimeOptions 'TestGorge' '26756580')
    Assert-That (($opts.clock -join ',') -ceq ',09:00,12:00,15:00,23:00') 'Wrong fallback times.'
    function Test-Selection($time, $weather, $wetness='default') {
        $mode = if ($time -ceq 'default') { 'freedrive' } else { 'hotlap' }
        $run = Start-QDLaunch '' '' $mode ($mode -ceq 'hotlap') $time $weather $wetness
        try {
            $req = $run.Request
            Assert-That ($req.weather -ceq $weather -and $req.time_of_day -ceq $time) 'Requested conditions changed.'
            $proof = "Service park confirmed TestGorgeForward TestCar $mode $testWorld"
            if ($time -cne 'default') {
                Write-QDText (Join-Path $testBridge 'status.txt') "ACRS1 $($req.id) park $proof"
                Assert-That ((Get-QDState $testBridge $req).state -ceq 'error') 'Missing time confirmation passed.'
                Write-QDText (Join-Path $testBridge 'status.txt') "ACRS1 $($req.id) park $proof $time 00:00"
                Assert-That ((Get-QDState $testBridge $req).state -ceq 'error') 'Wrong clock passed.'
                $proof += ' ' + $time + ' ' + $req.start_clock
            }
            $file = Join-Path $testBridge 'status.txt'
            if ($weather -cne 'default') {
                Write-QDText $file "ACRS1 $($req.id) park $proof"
                Assert-That ((Get-QDState $testBridge $req).state -ceq 'error') 'Missing weather confirmation passed.'
                Write-QDText $file "ACRS1 $($req.id) park $proof other"
                Assert-That ((Get-QDState $testBridge $req).state -ceq 'error') 'Wrong weather passed.'
                $proof += ' ' + $weather
            }
            if ($wetness -cne 'default') {
                Assert-That ($null -ne $req.wetness_percent -and $req.wetness_percent -eq [int]$wetness) 'Wetness changed.'
                Write-QDText $file "ACRS1 $($req.id) park $proof"
                Assert-That ((Get-QDState $testBridge $req).state -ceq 'error') 'Missing wetness confirmation passed.'
                Write-QDText $file "ACRS1 $($req.id) park $proof wetness=1%"
                Assert-That ((Get-QDState $testBridge $req).state -ceq 'error') 'Wrong wetness passed.'
                $proof += " wetness=$wetness%"
            } else {
                Assert-That ($null -eq $req.wetness_percent) 'Default wetness became explicit.'
            }
            Write-QDText $file ('ACRS1 '+('0'*32)+' park '+$proof)
            Assert-That ((Get-QDState $testBridge $req).state -ceq 'waiting') 'Stale request passed.'
            Write-QDText $file "ACRS1 $($req.id) park Service park confirmed Other TestCar $mode $testWorld"
            Assert-That ((Get-QDState $testBridge $req).state -ceq 'error') 'Wrong selection passed.'
            Write-QDText $file "ACRS1 $($req.id) park $proof"
            Assert-That ((Get-QDState $testBridge $req).state -ceq 'park') 'Correct selection failed.'
        } finally { Close-QDLaunch $run }
    }
    foreach ($time in 'default','morning','noon','evening','night') {
        foreach ($weather in $presets) {
            Test-Selection $time $weather
            Test-Selection $time $weather '100'
            $testsRun += 2
        }
    }
    Test-Selection 'default' 'default' '0'
    Test-Selection 'noon' 'clear' '0'
    Test-Selection 'morning' 'lightrain' '20'
    Test-Selection 'default' 'storm' '25'
    Test-Selection 'evening' 'default' '37'
    $testsRun += 5
    $run = Start-QDLaunch '' '' 'hotlap' $false
    try {
        Must-Fail { Start-QDLaunch '' '' 'hotlap' $false } 'launcher or setup operation'
        Must-Fail { Stop-QDRequest $testBridge ('0' * 32) } 'current request'
        $end = Stop-QDRequest $testBridge $run.Request.id
        Assert-That ($end.state -ceq 'cancelled') 'Cancellation was lost.'
    } finally { Close-QDLaunch $run }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'app/Window.ps1')
    $script:QuickDriveBuild = '26756580'
    function Write-QDJson($Value) { $Value }
    function Get-QuickDriveCatalog {
        param($GameRoot,$Build,$Bridge)
        [pscustomobject]@{
            Stages=@([pscustomobject]@{Id='Other';World='GreeceS3Elatia';Name='Other';Stock=$true},
                     [pscustomobject]@{Id='TestGorgeForward';World=$testWorld;Name='Test Gorge';Stock=$false})
            Cars=@([pscustomobject]@{Id='OtherCar';Name='Other car'},[pscustomobject]@{Id='TestCar';Name='Test Car'})
            Saved=[pscustomobject]@{Stage='Other';Car='OtherCar'}
        }
    }
    $QDUpdateResume = @{Stage='TestGorgeForward'; Car='TestCar'; Time='evening'; Weather='storm'
                        Wetness='75'; Mode=1; Logos=$false} | ConvertTo-Json -Compress
    $form = Show-QDWindow -CheckForm
    Assert-That ($form.stage -ceq 'Test Gorge' -and $form.car -ceq 'Test Car' -and
        $form.mode -like 'Free Roam*' -and !$form.skip_logos -and $form.time_of_day -like '*15:45*' -and
        $form.weather -ceq 'Storm' -and $form.wetness -ceq '75%' -and $form.wetness_options[1] -ceq '25%') 'Update lost the active selection.'
    $QDUpdateResume = '{"Stage":"Other","Car":"TestCar","Time":"night","Mode":0,"Logos":true}'
    $form = Show-QDWindow -CheckForm
    Assert-That ($form.weather -ceq 'Game setting' -and $form.wetness -ceq 'Game setting' -and
        $form.time_of_day -like '*23:00*') 'Older update payload changed the weather.'
    Assert-That (!$form.time_attack_available) 'Night allowed online.'
    $resume = @{Stage='Other'; Car='TestCar'; Time='default'; Weather='default'; Wetness='default'
                Mode=1; Logos=$true; TimeAttack=$true}
    $QDUpdateResume = $resume | ConvertTo-Json -Compress
    $form = Show-QDWindow -CheckForm
    Assert-That ($form.time_attack_available -and !$form.conditions_enabled -and $form.stages -eq 1 -and
        $form.mode -ceq 'Online Time Attack') 'Time Attack did not restrict the form.'
    foreach ($field in 'Stage','Time','Weather','Wetness') {
        $invalid = $resume.Clone()
        $invalid[$field] = @{Stage='TestGorgeForward'; Time='night'; Weather='clear'; Wetness='0'}[$field]
        $QDUpdateResume = $invalid | ConvertTo-Json -Compress
        $form = Show-QDWindow -CheckForm
        Assert-That (!$form.time_attack_available -and $form.conditions_enabled -and $form.stages -eq 2 -and
            $form.mode -like 'Free Roam*') "Time Attack accepted incompatible $field."
    }
    Write-Output "Passed $testsRun time, weather and wetness combinations, daylight schedules, local modes, stock Time Attack, online restrictions, logo markers, request ownership, cancellation, and park identity checks."
} finally {
    # Only the directory exclusively created for this fixture may be removed.
    if ((Resolve-Path -LiteralPath $testBridge).Path -ceq $testRoot -and
        [IO.Path]::GetDirectoryName($testRoot) -eq [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') -and
        [IO.Path]::GetFileName($testRoot) -cmatch '^quick-drive-test-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}
