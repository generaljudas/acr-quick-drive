# Offline host test. Replaces the Steam entry point, install discovery and player-save backup.
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'app/Session.ps1')
$testBridge = Join-Path ([IO.Path]::GetTempPath()) ('quick-drive-test-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($testBridge)
$testRoot = (Resolve-Path -LiteralPath $testBridge).Path
$testsRun = 0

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
        Stages=@([pscustomobject]@{Id='TestGorgeForward'; World='TestGorge'; Name='Test Gorge'})
        Cars=@([pscustomobject]@{Id='TestCar'; Name='Test Car'})
        Saved=[pscustomobject]@{Stage='TestGorgeForward'; Car='TestCar'}
    }
}
function Assert-QDGameClosed { }
function Backup-QDProfile { }
function Start-QDSteam {
    $req = Read-QDRequest $testBridge
    $expected = "ACRQ1 $($req.id) $($req.expires) 26756580 $($req.mode) TestGorgeForward TestCar TestGorge" + [char]10
    Assert-That ([IO.File]::ReadAllText((Join-Path $testBridge 'request.txt')) -ceq $expected) 'Wrong ACRQ1 wire format.'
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
    foreach ($mode in 'hotlap','freedrive') {
        $run = Start-QDLaunch '' '' $mode ($mode -ceq 'hotlap')
        try {
            $req = $run.Request
            $proof = "Service park confirmed TestGorgeForward TestCar $mode TestGorge"
            $file = Join-Path $testBridge 'status.txt'
            Write-QDText $file ('ACRS1 '+('0'*32)+' park '+$proof)
            Assert-That ((Get-QDState $testBridge $req).state -ceq 'waiting') 'Stale request passed.'
            Write-QDText $file "ACRS1 $($req.id) park Service park confirmed Other TestCar $mode TestGorge"
            Assert-That ((Get-QDState $testBridge $req).state -ceq 'error') 'Wrong selection passed.'
            Write-QDText $file "ACRS1 $($req.id) park $proof"
            Assert-That ((Get-QDState $testBridge $req).state -ceq 'park') 'Correct selection failed.'
        } finally { Close-QDLaunch $run }
        $testsRun++
    }
    $run = Start-QDLaunch '' '' 'hotlap' $false
    try {
        Must-Fail { Start-QDLaunch '' '' 'hotlap' $false } 'launcher or setup operation'
        Must-Fail { Stop-QDRequest $testBridge ('0' * 32) } 'current request'
        $end = Stop-QDRequest $testBridge $run.Request.id
        Assert-That ($end.state -ceq 'cancelled') 'Cancellation was lost.'
    } finally { Close-QDLaunch $run }
    Write-Output "Passed $testsRun local modes, default selection, logo markers, request ownership, cancellation, and park identity checks."
} finally {
    # Only the directory exclusively created for this fixture may be removed.
    if ((Resolve-Path -LiteralPath $testBridge).Path -ceq $testRoot -and
        [IO.Path]::GetDirectoryName($testRoot) -eq [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') -and
        [IO.Path]::GetFileName($testRoot) -cmatch '^quick-drive-test-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}
