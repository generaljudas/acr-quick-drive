# Run in Windows PowerShell 5.1. No game or profile needed.
param([string]$Screenshot)
$ErrorActionPreference = 'Stop'
$exe = & "$PSScriptRoot/Build-Timing.ps1"
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[void][Reflection.Assembly]::LoadFrom($exe.FullName)
[Windows.Forms.Application]::EnableVisualStyles()

function Write-Name($Writer, [string]$Value) {
    $Writer.Write([int]($Value.Length + 1))
    $Writer.Write([Text.Encoding]::ASCII.GetBytes($Value))
    $Writer.Write([byte]0)
}
function New-Board([int]$Penalty=5000, [int]$ErrorMs=0, [int]$Copies=1) {
    $stream = [IO.MemoryStream]::new()
    $w = [IO.BinaryWriter]::new($stream)
    try {
        $w.Write([Text.Encoding]::ASCII.GetBytes('GVAS'))
        $w.Write([int]3)
        $w.Write([byte[]]::new(60))
        $w.Write([int]1)
        Write-Name $w 'ContourLidar83d59aac2cc7FullForward'
        $w.Write($Copies)
        for ($i=0; $i -lt $Copies; $i++) {
            Write-Name $w 'SubaruImprezaS3'
            Write-Name $w 'A8_Evo3'
            Write-Name $w 'EWeatherType::WT_LIGHT_RAIN'
            $w.Write([int](246000+$Penalty+$ErrorMs))
            $w.Write($Penalty)
            $w.Write([int]4)
            foreach ($n in 0,82000,81000,83000) { $w.Write([int]$n) }
            $w.Write([long]([datetime]'2026-12-23T12:34:00').AddMinutes($i).Ticks)
        }
        $w.Flush()
        return ,$stream.ToArray()
    } finally { $w.Dispose(); $stream.Dispose() }
}
function Assert-Rejected([byte[]]$Data) {
    try { [void][QuickDrive.Rally.LocalResults]::Parse($Data) }
    catch [IO.InvalidDataException] { return }
    throw 'Accepted invalid data'
}

$bytes = New-Board
$penalized = [QuickDrive.Rally.LocalResults]::Parse($bytes)
$row = $penalized[0]
if ($row.TotalMs -ne 251000 -or $row.TimeMs -ne 246000 -or $row.PenaltyMs -ne 5000 -or
    $row.Sectors.Length -ne 3 -or $row.Weather -cne 'lightrain') { throw 'Wrong time breakdown' }
$clean = [QuickDrive.Rally.LocalResults]::Parse((New-Board -Penalty 0))
if ($clean[0].TimeMs -ne $clean[0].TotalMs) { throw 'Wrong clean time' }
Assert-Rejected (New-Board -ErrorMs 1)
Assert-Rejected (New-Board -Penalty -1)
Assert-Rejected ($bytes[0..($bytes.Length-2)])
Assert-Rejected ([byte[]]::new(80))
$observer = [QuickDrive.Rally.Observer]::new()
if ($observer.Update($penalized).Length -ne 0 -or $observer.Update($clean).Length -ne 1 -or
    $observer.Update($clean).Length -ne 0 -or $observer.Update($penalized).Length -ne 0) { throw 'History/replay check failed' }
$two = [QuickDrive.Rally.LocalResults]::Parse((New-Board -Copies 2))
if ($observer.Update($two).Length -ne 1) { throw 'Did not detect a second run' }

$file = Join-Path ([IO.Path]::GetTempPath()) ('rally-' + [guid]::NewGuid().ToString('N') + '.fixture')
$window = [QuickDrive.Rally.TimingWindow]::new($file)
try {
    if ([QuickDrive.Rally.LocalResults]::ReadHistory($file).Length) { throw 'Missing profile returned history' }
    $empty = [byte[]]::new(72)
    [Text.Encoding]::ASCII.GetBytes('GVAS').CopyTo($empty,0)
    $empty[4]=3
    [IO.File]::WriteAllBytes($file,$empty)
    if ([QuickDrive.Rally.LocalResults]::ReadHistory($file).Length) { throw 'Empty leaderboard returned history' }
    Assert-Rejected $empty
    [IO.File]::WriteAllBytes($file,[byte[]]$bytes[0..($bytes.Length-2)])
    $invalidHistory=$false
    try { [void][QuickDrive.Rally.LocalResults]::ReadHistory($file) }
    catch [IO.InvalidDataException] { $invalidHistory=$true }
    if (!$invalidHistory) { throw 'Incomplete leaderboard treated as empty' }
    [IO.File]::WriteAllBytes($file,$empty)
    $freshWindow=[QuickDrive.Rally.TimingWindow]::new($file)
    try {
        $freshWindow.RefreshSave()
        $freshWindow.RefreshSave()
        [IO.File]::WriteAllBytes($file,$bytes)
        [IO.File]::SetLastWriteTimeUtc($file,[datetime]::UtcNow.AddMinutes(1))
        $freshWindow.RefreshSave()
        $freshWindow.RefreshSave()
        $first=$freshWindow.Controls | Where-Object { $_ -is [Windows.Forms.ListView] }
        if ($first.Items[0].Text -ne 'New') { throw 'Lost first recorded time' }
    } finally { $freshWindow.Dispose() }
    $board = $window.Controls | Where-Object { $_ -is [Windows.Forms.ListView] }
    [IO.File]::WriteAllBytes($file,$bytes)
    $window.RefreshSave()
    $window.RefreshSave()
    if ($board.Items[0].Text -ne 'History') { throw 'Baseline must be history' }
    [IO.File]::WriteAllBytes($file, [byte[]]::new(80))
    [IO.File]::SetLastWriteTimeUtc($file,[datetime]::UtcNow.AddMinutes(1))
    $window.RefreshSave()
    if ($board.Items.Count -ne 1) { throw 'Lost the baseline on partial write' }
    [IO.File]::WriteAllBytes($file,(New-Board -Copies 2))
    $window.RefreshSave()
    if ($board.Items.Count -ne 1) { throw 'Read an unstable file' }
    $window.RefreshSave()
    if ($board.Items.Count -ne 2 -or $board.Items[0].Text -ne 'New' -or
        $board.Items[0].SubItems[6].Text -ne '4:11.000') { throw 'Wrong new result' }
    if ($Screenshot) {
        $window.StartPosition = 'Manual'
        $window.Location = [Drawing.Point]::new(-32000,-32000)
        $window.ShowInTaskbar = $false
        $window.Show()
        $window.Refresh()
        $bitmap = [Drawing.Bitmap]::new($window.Width,$window.Height)
        try {
            $window.DrawToBitmap($bitmap,[Drawing.Rectangle]::new(0,0,$window.Width,$window.Height))
            $bitmap.Save($Screenshot,[Drawing.Imaging.ImageFormat]::Png)
        } finally { $bitmap.Dispose() }
    }
    . "$PSScriptRoot/Timing-Drive.ps1"
    $catalog = Get-QuickDriveStockChoices
    $catalog.Stages += [pscustomobject]@{Id=$row.Stage; World='ContourLidar83d59aac2cc7'
        Name='FENCING/CONES TEST (Forward)'; LengthKm=0.07}
    $selection = Get-TimingSelection $catalog '26756580'
    if ($selection.weather -cne 'clear' -or $selection.mode -cne 'hotlap' -or $selection.start_clock -cne '12:00' -or
        $selection.wetness_percent -ne 0) { throw 'Test session conditions changed' }
    $backup = "$file.base"
    [IO.File]::WriteAllBytes($backup,$bytes)
    function Read-QDRequest($Bridge) { [pscustomobject]@{id='fixture'} }
    try {
        $rejected = $false
        try { Wait-TimingResult $selection $backup $file 'test' 'fixture' }
        catch { $rejected = $_.Exception.Message -like 'Multiple results*' }
        if (!$rejected) { throw 'Accepted wrong weather' }
        $selection.weather = 'lightrain'
        $observed = Wait-TimingResult $selection $backup $file 'test' 'fixture'
        if ($observed.TotalMs -ne 251000) { throw 'Incorrect result after service park' }
    } finally { Remove-Item -LiteralPath $backup }
    'Timing viewer and result checks passed.'
} finally {
    $window.Dispose()
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
}
