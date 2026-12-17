# Standalone UI study. No Steam, user profile, add-on or launcher updates.
param([switch]$Verify, [switch]$Light, [string]$Contour)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$cache = Join-Path $root '.local/stage-previews/26756580'
. (Join-Path $root 'app/Catalog.ps1')
. (Join-Path $root 'app/Session.ps1')
. (Join-Path $root 'app/Window.ps1')
Add-Type -Path (Join-Path $PSScriptRoot 'StagePreview.cs') -ReferencedAssemblies System.Drawing,System.Windows.Forms
$script:QuickDriveBuild = '26756580'
# The three demo rows use Contour's published website art, independent of
# installed catalogs. Read only the known M x,y ... polyline format.
if ($Contour) {
    $images = Join-Path $Contour 'docs/images'
    [void][IO.Directory]::CreateDirectory($cache)
    $art = @{CastleCreek='castle-creek'; ElHabal='el-habal'; Panuco='panuco-forward'}
    foreach ($id in $art.Keys) {
        $base = Join-Path $images $art[$id]
        $svg = [IO.File]::ReadAllText("$base.svg")
        if ($svg -cnotmatch '<path d="M([0-9., ]+)"') { throw 'Unexpected outline' }
        [Drawing.PointF[]]$points = foreach ($pair in $Matches[1].Split(' ')) {
            $x,$y = $pair.Split(',')
            [Drawing.PointF]::new([float]$x,[float]$y)
        }
        $bitmap = [Drawing.Bitmap]::new(680,370)
        $g = [Drawing.Graphics]::FromImage($bitmap)
        $pen = [Drawing.Pen]::new([Drawing.Color]::White,1.6)
        try {
            $g.ScaleTransform(5,5)
            $g.SmoothingMode = 'AntiAlias'
            $pen.LineJoin = 'Round'
            $g.DrawLines($pen,$points)
            $g.FillEllipse([Drawing.Brushes]::Gold,($points[0].X-3),($points[0].Y-3),6,6)
            $g.FillEllipse([Drawing.Brushes]::White,($points[-1].X-3),($points[-1].Y-3),6,6)
            $bitmap.Save("$cache\$id.route.png",[Drawing.Imaging.ImageFormat]::Png)
        } finally { $pen.Dispose(); $g.Dispose(); $bitmap.Dispose() }
        Copy-Item -LiteralPath "$base.png" -Destination "$cache\$id.photo.png"
    }
}
function Get-QDDarkMode { return !$Light }
function Save-QDDarkMode {}
function Get-QuickDriveInstallation {
    @{GameDirectory='Demo'; Build=$script:QuickDriveBuild; Ready=$true}
}
function Get-QuickDriveCatalog {
    $rows = Get-QuickDriveStockChoices
    $rows.Stages += @(
        @{Id='ExampleRoad'; Name='Example Road (Forward)'; Region='Local stages'; LengthKm=2.3}
    )
    if (Test-Path -LiteralPath "$cache\ElHabal.photo.png") {
        $rows.Stages += @(
            @{Id='ElHabal'; Name='El Habal - La Noria (Forward)'; Region='Local stages'; LengthKm=6.002}
            @{Id='CastleCreek'; Name='Castle Creek, Arizona (Forward)'; Region='Local stages'; LengthKm=6.361}
            @{Id='Panuco'; Name="P$([char]0xE1)nuco - Copala (Forward)"; Region='Local stages'; LengthKm=13.347}
        )
    }
    @{Stages=$rows.Stages; Cars=$rows.Cars; Saved=@{Stage='WelesS4HafrenSouthFullForward';Car='SubaruImprezaS3'}}
}

Show-QDWindow -Demo {
    $form.Text = 'Quick Drive | Stage preview study'
    $manage.Visible = $false
    $start.Enabled = $false
    $status.Text = 'Preview only. Browse the stage list with the mouse or arrow keys. Press Esc to dismiss the list.'
    $form.ClientSize = [Drawing.Size]::new(952,493)
    $card = [StagePreview]::new()
    $card.SetBounds(548,20,380,452)
    $form.Controls.Add($card)
    $state = @{Index=-1}
    $showStage = {
        $index = $stageBox.SelectedIndex
        if ($index -lt 0 -or $index -eq $state.Index) { return }
        $row = $ui.Stages[$index]
        $detail = '{0}   /   {1:0.##} km' -f $row.Region,$row.LengthKm
        $card.Display((Join-Path $cache $row.Id),$row.Name,$detail)
        $state.Index = $index
    }
    $hover = New-Object Windows.Forms.Timer
    $hover.Interval = 75
    $hover.Add_Tick($showStage)
    $stageBox.Add_DropDown({ $hover.Start() })
    $stageBox.Add_DropDownClosed({ $hover.Stop(); $state.Index = -1; & $showStage })
    $stageBox.Add_SelectedIndexChanged($showStage)
    try {
        & $showStage
        if (!$Verify) { [void]$form.ShowDialog(); return }
        $form.Opacity = 0
        $form.ShowInTaskbar = $false
        $form.Show()
        [Windows.Forms.Application]::DoEvents()
        $stageBox.SelectedIndex = 0
        $stageBox.DroppedDown = $true
        [StagePreview]::SimulateHover($stageBox)
        Start-Sleep -Milliseconds 110
        [Windows.Forms.Application]::DoEvents()
        if ($state.Index -ne 1) {
            throw "Highlight failed. Preview $($state.Index), selected $($stageBox.SelectedIndex)."
        }
        [StagePreview]::SimulateKey($stageBox, 'Escape')
        [Windows.Forms.Application]::DoEvents()
        if ($stageBox.DroppedDown -or $stageBox.SelectedIndex -ne 0 -or $state.Index -ne 0) {
            throw "After Esc preview $($state.Index), selected $($stageBox.SelectedIndex), open $($stageBox.DroppedDown)."
        }
        [StagePreview]::SimulateKey($stageBox, 'Down')
        if ($stageBox.SelectedIndex -ne 1 -or $state.Index -ne 1) { throw 'Arrow key failed' }
        'Highlight, Escape and keyboard selection passed.'
        $watch = [Diagnostics.Stopwatch]::StartNew()
        foreach ($row in $ui.Stages) {
            $index = [array]::IndexOf($ui.Stages,$row)
            $stageBox.SelectedIndex = $index
            if ($index -ne $state.Index -or !$card.AccessibleName.StartsWith($row.Name) -or
                $card.HasPair -ne ($row.Id -ne 'ExampleRoad')) { throw "Wrong preview for $($row.Id)" }
            if ($row.Id -in 'WelesS4HafrenSouthFullForward','MonteCarloS1BolleneCut1Reverse','CastleCreek','ExampleRoad') {
                $bitmap = [Drawing.Bitmap]::new($form.Width,$form.Height)
                try {
                    $form.DrawToBitmap($bitmap,[Drawing.Rectangle]::new(0,0,$form.Width,$form.Height))
                    $theme = if ($Light) {'light'} else {'dark'}
                    $bitmap.Save("$cache\$($row.Id)-$theme.png",[Drawing.Imaging.ImageFormat]::Png)
                } finally { $bitmap.Dispose() }
            }
        }
        "Checked $($ui.Stages.Count) selections in $($watch.ElapsedMilliseconds) ms including form renders."
    } finally { $hover.Dispose() }
}
