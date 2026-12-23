# Offline host test. Replaces the Steam entry point, install discovery and player-save backup.
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'app/Session.ps1')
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
        Stages=@([pscustomobject]@{Id='TestGorgeForward'; World=$testWorld; Name='Test Gorge'})
        Cars=@([pscustomobject]@{Id='TestCar'; Name='Test Car'})
        Saved=[pscustomobject]@{Stage='TestGorgeForward'; Car='TestCar'}
    }
}
function Assert-QDGameClosed { }
function Backup-QDProfile { }
function Start-QDSteam {
    $req = Read-QDRequest $testBridge
    $fields = "$($req.id) $($req.expires) 26756580 $($req.mode) TestGorgeForward TestCar $testWorld"
    $expected = "ACRQ1 $fields" + [char]10
    if ($null -ne $req.snow_percent) {
        $minute = if ($req.time_of_day -ceq 'default') { '-' } else { $req.start_minute }
        $wet = if ($null -eq $req.wetness_percent) { '-' } else { $req.wetness_percent }
        $expected = "ACRQ8 $fields $($req.time_of_day) $minute $($req.weather) $wet $($req.snow_percent)" + [char]10
    } elseif ($null -ne $req.wetness_percent) {
        $minute = if ($req.time_of_day -ceq 'default') { '-' } else { $req.start_minute }
        $expected = "ACRQ5 $fields $($req.time_of_day) $minute $($req.weather) $($req.wetness_percent)" + [char]10
    } elseif ($req.weather -cne 'default') {
        $minute = if ($req.time_of_day -ceq 'default') { '-' } else { $req.start_minute }
        $expected = "ACRQ4 $fields $($req.time_of_day) $minute $($req.weather)" + [char]10
    } elseif ($req.time_of_day -cne 'default') {
        $expected = "ACRQ3 $fields $($req.time_of_day) $($req.start_minute)" + [char]10
    }
    if ($req.livery_token) {
        $expected = "ACRQ7 $fields default - default - $($req.livery_token)" + [char]10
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
    Must-Fail { Resolve-QDSelection $catalog '26756580' '' '' 'online' } 'local Hot Lap or Free Roam'
    Must-Fail { Resolve-QDSelection $catalog '26756580' 'invented' '' 'hotlap' } 'available stage and car'
    Must-Fail { Resolve-QDSelection $catalog '26756580' '' '' 'hotlap' 'default' 'unknown' } 'available weather'
    foreach ($value in '101','-1','1.5','00','4%','rain','') {
        Must-Fail { Resolve-QDSelection $catalog '26756580' '' '' 'hotlap' -Snow $value } 'whole snow percentage'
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
    Must-Fail { Resolve-QDSelection $catalog '26756580' '' '' 'hotlap' -Snow 50 } 'unavailable on this stage'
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
    function Test-Selection($time, $weather, $wetness='default', $snow='default') {
        $mode = if ($time -ceq 'default') { 'freedrive' } else { 'hotlap' }
        $run = Start-QDLaunch '' '' $mode ($mode -ceq 'hotlap') $time $weather $wetness -Snow $snow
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
            if ($snow -cne 'default') {
                Assert-That ($null -ne $req.snow_percent -and $req.snow_percent -eq [int]$snow) 'Snow selection changed.'
                Write-QDText $file "ACRS1 $($req.id) park $proof"
                Assert-That ((Get-QDState $testBridge $req).state -ceq 'error') 'Missing snow confirmation passed.'
                Write-QDText $file "ACRS1 $($req.id) park $proof snow=1%"
                Assert-That ((Get-QDState $testBridge $req).state -ceq 'error') 'Wrong snow confirmation passed.'
                $proof += " snow=$snow%"
            } else { Assert-That ($null -eq $req.snow_percent) 'Default snow became explicit.' }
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
    Test-Selection 'default' 'default' 'default' '0'
    Test-Selection 'noon' 'blizzard' 'default' '100'
    Test-Selection 'morning' 'clear' '75' '37'
    $testsRun += 8
    Must-Fail { Start-QDLaunch '' '' hotlap $false -Rally } 'explicit timed'
    $run = Start-QDLaunch '' '' hotlap $false morning clear 0 -Snow 0 -Rally
    try {
        $first = $run.Request.id
        $marker = Join-Path $testBridge "rally-$first.txt"
        Assert-That ($run.Request.rally -and [IO.File]::ReadAllText($marker).Trim() -ceq $first) 'Missing opt-in.'
        $proof = "TestGorgeForward TestCar hotlap $testWorld morning $($run.Request.start_clock) clear wetness=0% snow=0%"
        Write-QDText (Join-Path $testBridge 'status.txt') "ACRS1 $first park Service park confirmed $proof"
    } finally { Close-QDLaunch $run }
    Write-QDText (Join-Path $testBridge "pong-$first.txt") ('f' * 32)
    Assert-That (!(Test-QDRallyPark (Get-QuickDriveInstallation) $first 0)) 'Stale pong accepted.'
    Must-Fail { Start-QDLaunch '' '' hotlap $false morning clear 0 -Snow 0 -Rally -PreviousId ('0' * 32) } 'matching active'
    & {
        function Test-QDRallyPark($Install,$Id,$Seconds) { $Id -ceq $first }
        function Start-QDSteam { throw 'Steam opened twice' }
        $next = Start-QDLaunch '' '' hotlap $true evening lightrain 50 -Snow 0 -Rally -PreviousId $first
        try {
            Assert-That (!$next.Request.skip_logos -and $next.RequestFile -ceq "next-$first.txt") 'Wrong handoff.'
            Assert-That (!(Test-Path (Join-Path $testBridge 'request.txt'))) 'Next stage can trigger a new game.'
            Assert-That ([IO.File]::ReadAllText((Join-Path $testBridge $next.RequestFile)) -ceq $next.Wire) 'Missing handoff.'
        } finally { Close-QDLaunch $next }
    }
    & {
        $road = 'ContourLidar123456789abcFullForward'
        $other = 'ContourLidarabc123def123FullForward'
        function Get-QuickDriveCatalog {
            [pscustomobject]@{
                Stages=@([pscustomobject]@{ Id=$road; World='ContourLidar123456789abc'; Name='First' },
                         [pscustomobject]@{ Id=$other; World='ContourLidarabc123def123'; Name='Second' })
                Cars=@([pscustomobject]@{Id='TestCar'; Name='Test Car'})
            }
        }
        function Start-QDSteam { }
        $pair = "${road}:morning:clear:0:0,${other}:evening:lightrain:50:0"
        Must-Fail { Start-QDLaunch $road TestCar hotlap $false morning clear 0 -Snow 0 -Calendar 'one' } '2 to 12'
        Must-Fail { Start-QDLaunch $road TestCar hotlap $false noon clear 0 -Snow 0 -Calendar $pair } 'differs'
        $run = Start-QDLaunch $road TestCar hotlap $false morning clear 0 -Snow 0 -Calendar $pair
        try {
            $id = $run.Request.id
            $calendar = "${road}:485:clear:0:0,${other}:945:lightrain:50:0"
            Assert-That ($run.Wire.StartsWith("ACRQ9 $id ") -and $run.Wire.Trim().EndsWith($calendar)) 'Incomplete native request.'
            $confirmation = "ACRS1 $id park Service park confirmed $road TestCar weekend ContourLidar123456789abc morning 08:05 clear wetness=0% snow=0% calendar="
            Write-QDText (Join-Path $testBridge 'status.txt') ($confirmation + $calendar.Replace('945','720'))
            Assert-That ((Get-QDState $testBridge $run.Request).state -ceq 'error') 'SS2 mismatch passed.'
            Write-QDText (Join-Path $testBridge 'status.txt') ($confirmation + $calendar)
            Assert-That ((Get-QDState $testBridge $run.Request).state -ceq 'park') 'Calendar verification failed.'
        } finally { Close-QDLaunch $run }
    }
    function Get-QDLiveryRoot { Join-Path $testBridge 'Liveries' }
    foreach ($folder in 'Blue Team','_hidden','Bad') {
        $dir = Join-Path (Get-QDLiveryRoot) "TestCar/$folder"
        [void][IO.Directory]::CreateDirectory($dir)
        [IO.File]::WriteAllText((Join-Path $dir 'livery.json'),$(if ($folder -eq 'Bad') {'['} else {'{"UseStickers":true}'}))
    }
    Assert-That (@(Get-QDLiveries TestCar).Count -eq 3) 'Invalid or hidden livery listed.'
    Must-Fail { Get-QDLiveryToken OtherCar 'user:Blue Team' } 'no longer available'
    Must-Fail { Get-QDLiveryToken TestCar 'user:../bad' } 'no longer available'
    foreach ($choice in 'factory','user:Blue Team') {
        $run = Start-QDLaunch '' '' hotlap $false -Livery $choice
        try {
            $req = $run.Request
            $token = if ($choice -eq 'factory') {'factory'} else {'user-426c7565205465616d'}
            Assert-That ($req.livery_token -ceq $token) 'Livery changed'
            $proof = "ACRS1 $($req.id) park Service park confirmed TestGorgeForward TestCar hotlap $testWorld"
            Write-QDText (Join-Path $testBridge 'status.txt') $proof
            Assert-That ((Get-QDState $testBridge $req).state -ceq 'error') 'Missing livery accepted'
            Write-QDText (Join-Path $testBridge 'status.txt') "$proof livery=$token"
            Assert-That ((Get-QDState $testBridge $req).state -ceq 'park') 'Correct livery rejected'
        } finally { Close-QDLaunch $run }
    }
    $run = Start-QDLaunch '' '' 'hotlap' $false
    try {
        Must-Fail { Start-QDLaunch '' '' 'hotlap' $false } 'launcher or setup operation'
        Must-Fail { Stop-QDRequest $testBridge ('0' * 32) } 'current request'
        $end = Stop-QDRequest $testBridge $run.Request.id
        Assert-That ($end.state -ceq 'cancelled') 'Cancellation was lost.'
    } finally { Close-QDLaunch $run }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'app/Window.ps1')
    $script:QuickDriveBuild = '26756580'
    function Get-QuickDriveDataPath { $testRoot }
    function Write-QDJson($Value) { $Value }
    function Get-QuickDriveCatalog {
        param($GameRoot,$Build,$Bridge)
        [pscustomobject]@{
            Stages=@([pscustomobject]@{Id='Other';World='GreeceS3Elatia';Name='Other'},
                     [pscustomobject]@{Id='TestGorgeForward';World=$testWorld;Name='Test Gorge'})
            Cars=@([pscustomobject]@{Id='OtherCar';Name='Other car'},[pscustomobject]@{Id='TestCar';Name='Test Car'})
            Saved=[pscustomobject]@{Stage='Other';Car='OtherCar'}
        }
    }
    $QDUpdateResume = @{Stage='TestGorgeForward'; Car='TestCar'; Time='evening'; Weather='storm'
                        Wetness='75'; Snow='65'; Mode=1; Logos=$false} | ConvertTo-Json -Compress
    $form = Show-QDWindow -CheckForm
    Assert-That ($form.stage -ceq 'Test Gorge' -and $form.car -ceq 'Test Car' -and
        $form.mode -like 'Free Roam*' -and !$form.skip_logos -and $form.time_of_day -like '*15:45*' -and
        $form.snow_enabled -and $form.snow -ceq '65%' -and $form.snow_options.Count -eq 22 -and
        $form.weather -ceq 'Storm' -and $form.wetness -ceq '75%' -and $form.wetness_options[1] -ceq '25%') 'Update lost the active selection.'
    # Exercise desktop polling without showing a form or invoking any real builder.
    $watch = @{Count=0; Busy=$true; State='Merged'}
    function Test-QDMenuBusy { $watch.Busy }
    function Start-QDAutomaticMenu($Installation,$Expected) {
        $watch.Count++
        $worker = [PowerShell]::Create()
        [void]$worker.AddScript({param($value) [pscustomobject]@{State=$value; Detail='Updated'}}).AddArgument($watch.State)
        [pscustomobject]@{Worker=$worker; Read=$worker.BeginInvoke()}
    }
    $group = Join-Path $testBridge 'acr\Content\Paks\~mods\Stages\Community'
    [void][IO.Directory]::CreateDirectory($group)
    function Write-TestPackage([string]$Name) {
        foreach ($ext in 'utoc','ucas','pak') { [IO.File]::WriteAllText("$group\$Name.$ext",'fake') }
    }
    Write-TestPackage 'First'
    Show-QDWindow -CheckForm | Out-Null
    Assert-That (!$watch.Count) 'Form check started a menu change.'
    Show-QDWindow -Demo {
        $finish = {
            Assert-That ($auto.Work -and !$start.Enabled -and !$manage.Enabled) "Expected busy menu. $($status.Text)"
            Assert-That ($auto.Work.Read.AsyncWaitHandle.WaitOne(5000)) 'Menu worker timed out.'
            & $pollMenu
            Assert-That (!$auto.Work -and $manage.Enabled -and $start.Enabled -and $auto.Done) "Menu completion failed. $($status.Text)"
        }
        $before = @($pickers | ForEach-Object { $_.Text })
        & $pollMenu
        & $pollMenu
        Assert-That (!$watch.Count) 'Started while another launcher was busy.'
        $watch.Busy = $false
        & $pollMenu
        & $finish
        & $pollMenu
        & $pollMenu
        Assert-That ($watch.Count -eq 1) 'Unchanged packages triggered another merge.'
        [IO.File]::WriteAllText("$group\Second.utoc",'fake')
        & $pollMenu
        & $pollMenu
        Write-TestPackage 'Second'
        & $pollMenu
        Assert-That ($watch.Count -eq 1) 'Partial or changing packages triggered a merge.'
        & $pollMenu
        & $finish
        foreach ($ext in 'utoc','ucas','pak') { [IO.File]::Delete("$group\First.$ext") }
        $watch.State = 'Current'
        & $pollMenu
        & $pollMenu
        & $finish
        $after = @($pickers | ForEach-Object { $_.Text })
        Assert-That ($watch.Count -eq 3 -and !(Compare-Object $before $after -SyncWindow 0)) 'Menu refresh lost selections or missed removal.'
    }
    $QDUpdateResume = '{"Stage":"Other","Car":"TestCar","Time":"night","Mode":0,"Logos":true}'
    $form = Show-QDWindow -CheckForm
    Assert-That (!$form.snow_enabled -and $form.snow -ceq 'Game setting' -and $form.snow_options.Count -eq 1 -and
        $form.weather -ceq 'Game setting' -and $form.wetness -ceq 'Game setting' -and
        $form.time_of_day -like '*23:00*') 'Older update payload changed the weather.'
    # Exercise the actual form events with a disposable profile and no visible UI.
    $themeFile = Join-Path $testRoot 'theme.txt'
    Assert-That (!$form.dark_mode -and !(Test-Path $themeFile)) 'First launch should leave the profile untouched.'
    [IO.File]::WriteAllText($themeFile, 'unknown')
    Assert-That (!(Get-QDDarkMode)) 'Invalid preference must fall back to light.'
    if (![Windows.Forms.SystemInformation]::HighContrast) {
        $QDUpdateResume = @{Stage='TestGorgeForward'; Car='TestCar'; Time='evening'; Weather='storm'
                            Wetness='75'; Snow='65'; Mode=1; Logos=$false} | ConvertTo-Json -Compress
        function Write-QDJson($Value) {
            Assert-That ($darkMode.Enabled -and !$darkMode.Bounds.IntersectsWith($manage.Bounds)) 'Theme toggle is unavailable or overlaps stage management.'
            Assert-That ($darkMode.Checked -eq $expectDark) 'The form did not restore the saved theme.'
            $before = @($pickers | ForEach-Object { $_.Text })
            $darkMode.Checked = !$expectDark
            Assert-That ((Get-QDDarkMode) -eq $darkMode.Checked) 'Theme selection did not persist.'
            Assert-That (($form.BackColor.GetBrightness() -lt 0.5) -eq $darkMode.Checked) 'Window palette did not switch.'
            foreach ($picker in $pickers) {
                if ($picker -is [Windows.Forms.ComboBox]) {
                    Assert-That (($picker.DrawMode -eq 'OwnerDrawFixed') -eq $darkMode.Checked) 'Picker theme did not switch.'
                    if ($darkMode.Checked) {
                        # Owner-drawn rows alone leave a bright native arrow button and border.
                        $image = [Drawing.Bitmap]::new($picker.Width, $picker.Height)
                        try {
                            $picker.DrawToBitmap($image, $picker.ClientRectangle)
                            $button = $image.GetPixel($image.Width - 5, 4)
                            $border = $image.GetPixel(0, 0)
                            Assert-That ($button.ToArgb() -eq $picker.BackColor.ToArgb() -and
                                $border.GetBrightness() -lt 0.7) "Bright dropdown on $($picker.AccessibleName)."
                        } finally { $image.Dispose() }
                    }
                }
            }
            $after = @($pickers | ForEach-Object { $_.Text })
            Assert-That (!(Compare-Object $before $after -SyncWindow 0) -and !$logos.Checked) 'Changing theme affected session choices.'
        }
        foreach ($expectDark in @($false, $true)) { Show-QDWindow -CheckForm }
        Assert-That (!(Get-QDDarkMode)) 'Light mode was not saved.'
    }
    Write-Output "Passed $testsRun time, weather, wetness and snow combinations, daylight schedules, session modes, logo markers, request ownership, cancellation, park identity and theme checks."
} finally {
    # Only the directory exclusively created for this fixture may be removed.
    if ((Resolve-Path -LiteralPath $testBridge).Path -ceq $testRoot -and
        [IO.Path]::GetDirectoryName($testRoot) -eq [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') -and
        [IO.Path]::GetFileName($testRoot) -cmatch '^quick-drive-test-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}
