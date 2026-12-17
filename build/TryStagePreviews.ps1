# Standalone UI study. No Steam, user profile, add-on or launcher updates.
param([switch]$Verify, [switch]$Light)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$cache = Join-Path $root '.local/stage-previews/26756580'
. (Join-Path $root 'app/Catalog.ps1')
. (Join-Path $root 'app/Session.ps1')
. (Join-Path $root 'app/Window.ps1')
. (Join-Path $root 'app/Game.ps1')
Add-Type -Path (Join-Path $PSScriptRoot 'StagePreview.cs') -ReferencedAssemblies System.Drawing,System.Windows.Forms
$demoGame = (Find-QdRegisteredGame).GameDirectory
function Get-QDDarkMode { return !$Light }
function Save-QDDarkMode {}
function Get-QuickDriveInstallation {
    @{GameDirectory=$demoGame; Build=$script:QuickDriveBuild; Ready=$true}
}
function Get-QuickDriveCatalog {
    $rows = Get-QuickDriveStockChoices
    $rows.Stages += @(
        @{Id='ExampleRoad'; Name='Example Road (Forward)'; Region='Local stages'; LengthKm=2.3}
    )
        $rows.Stages += @(
            @{Id='ContourLidar83d59aac2cc7FullForward'; Name='El Habal - La Noria (Forward)'; Region='Local stages'; LengthKm=6.002}
            @{Id='ContourLidarb757e67b50c8FullForward'; Name='Castle Creek, Arizona (Forward)'; Region='Local stages'; LengthKm=6.361}
            @{Id='ContourLidar50fc9107d53dFullForward'; Name="P$([char]0xE1)nuco - Copala (Forward)"; Region='Local stages'; LengthKm=13.347}
        )
    @{Stages=$rows.Stages; Cars=$rows.Cars; Saved=@{Stage='WelesS4HafrenSouthFullForward';Car='SubaruImprezaS3'}}
}

Show-QDWindow -Demo {
    $form.Text = 'Quick Drive | Stage preview study'
    $manage.Visible = $false
    $start.Enabled = $false
    $status.Text = 'Preview only. Browse the stage list with the mouse or arrow keys. Press Esc to dismiss the list.'
    $previewToggle.Checked = $true
    $card = $preview
    [void][IO.Directory]::CreateDirectory($cache)
    if (!$Verify) { [void]$form.ShowDialog(); return }
    $form.Opacity = 0
    $form.ShowInTaskbar = $false
    $form.Show()
    [Windows.Forms.Application]::DoEvents()
    $stageBox.SelectedIndex = 0
    $stageBox.DroppedDown = $true
    [PreviewTest]::SimulateHover($stageBox)
    Start-Sleep -Milliseconds 110
    [Windows.Forms.Application]::DoEvents()
    if (!$preview.AccessibleName.StartsWith($ui.Stages[1].Name)) {
        throw "Highlight failed. Preview $($preview.AccessibleName), selected $($stageBox.SelectedIndex)."
    }
    [PreviewTest]::SimulateKey($stageBox, 'Escape')
    [Windows.Forms.Application]::DoEvents()
    if ($stageBox.DroppedDown -or $stageBox.SelectedIndex -ne 0 -or !$preview.AccessibleName.StartsWith($ui.Stages[0].Name)) {
        throw "After Esc preview $($preview.AccessibleName), selected $($stageBox.SelectedIndex), open $($stageBox.DroppedDown)."
    }
    [PreviewTest]::SimulateKey($stageBox, 'Down')
    if ($stageBox.SelectedIndex -ne 1 -or !$preview.AccessibleName.StartsWith($ui.Stages[1].Name)) { throw 'Arrow key failed' }
    'Highlight, Escape and keyboard selection passed.'
    $watch = [Diagnostics.Stopwatch]::StartNew()
    foreach ($row in $ui.Stages) {
        $index = [array]::IndexOf($ui.Stages,$row)
        $stageBox.SelectedIndex = $index
        $timeout = [DateTime]::UtcNow.AddSeconds(10)
        while ($card.Busy -and [DateTime]::UtcNow -lt $timeout) {
            Start-Sleep -Milliseconds 5
            [Windows.Forms.Application]::DoEvents()
        }
        if (!$card.AccessibleName.StartsWith($row.Name) -or
            $card.HasPair -ne ($row.Id -ne 'ExampleRoad')) { throw "Wrong preview for $($row.Id)" }
        if ($row.Id -in 'WelesS4HafrenSouthFullForward','MonteCarloS1BolleneCut1Reverse','ContourLidarb757e67b50c8FullForward','ExampleRoad') {
            $bitmap = [Drawing.Bitmap]::new($form.Width,$form.Height)
            try {
                $form.DrawToBitmap($bitmap,[Drawing.Rectangle]::new(0,0,$form.Width,$form.Height))
                $theme = if ($Light) {'light'} else {'dark'}
                $bitmap.Save("$cache\$($row.Id)-$theme.png",[Drawing.Imaging.ImageFormat]::Png)
            } finally { $bitmap.Dispose() }
        }
    }
    $fakeLiveries = Join-Path $cache 'test-liveries'
    function Get-QDLiveryRoot { $fakeLiveries }
    $design = Join-Path $fakeLiveries 'SubaruImprezaS3/Blue Team'
    [void][IO.Directory]::CreateDirectory($design)
    [IO.File]::WriteAllText((Join-Path $design 'livery.json'),'{"UseStickers":true}')
    Copy-Item -LiteralPath (Join-Path $root 'app/showcases/CastleCreek.photo.jpg') -Destination (Join-Path $design 'preview.jpg') -Force
    $carBox.SelectedIndex = [array]::IndexOf($ui.Cars.Id,'SubaruImprezaS3')
    & $showCar
    $gear.PerformClick()
    if ($menu.Items.Count -ne 3 -or $menu.Items[2].Text -cne 'Blue Team') { throw 'Livery discovery failed' }
    $menu.Items[2].PerformClick()
    $menu.Close()
    if ($choices.SubaruImprezaS3.Key -cne 'user:Blue Team' -or !$card.AccessibleName.Contains('Blue Team')) { throw 'Livery selection failed' }
    $gear.PerformClick()
    if (!$menu.Items[2].Checked) { throw 'Livery check mark missing' }
    $menu.Items[0].PerformClick()
    $menu.Close()
    if ($choices.SubaruImprezaS3.Key) { throw 'Livery reset failed' }
    'Gear menu selection and reset passed.'
    foreach ($row in $ui.Cars) {
        $carBox.SelectedIndex = [array]::IndexOf($ui.Cars,$row)
        $timeout = [DateTime]::UtcNow.AddSeconds(10)
        while ($card.Busy -and [DateTime]::UtcNow -lt $timeout) {
            Start-Sleep -Milliseconds 5
            [Windows.Forms.Application]::DoEvents()
        }
        if (!$card.HasPhoto -or !$card.Vehicle -or !$card.AccessibleName.StartsWith($row.Name)) { throw "Car preview failed $($row.Id)" }
        if ($row.Id -in 'SubaruImprezaS3','CitroenXsaraWRC','LanciaDeltaS4','AlfaRomeoGTA1300') {
            $bitmap = [Drawing.Bitmap]::new($form.Width,$form.Height)
            try {
                $form.DrawToBitmap($bitmap,[Drawing.Rectangle]::new(0,0,$form.Width,$form.Height))
                $bitmap.Save("$cache\$($row.Id)-$theme.png",[Drawing.Imaging.ImageFormat]::Png)
            } finally { $bitmap.Dispose() }
        }
    }
    "Checked $($ui.Cars.Count) cars."
    "Checked $($ui.Stages.Count) selections in $($watch.ElapsedMilliseconds) ms including form renders."
}
