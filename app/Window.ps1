function Show-QDWindow([switch]$CheckForm) {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [Windows.Forms.Application]::EnableVisualStyles()
    $form = New-Object Windows.Forms.Form
    $form.Text = 'Quick Drive | Assetto Corsa Rally'
    $form.AutoScaleMode = 'Dpi'
    $form.ClientSize = New-Object Drawing.Size(550,405)
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.StartPosition = 'CenterScreen'
    $form.Font = New-Object Drawing.Font('Segoe UI', 10)
    $form.BackColor = [Drawing.Color]::White
    function Add-QDLabel($Text, $X, $Y, $Width, $Height) {
        $item = New-Object Windows.Forms.Label
        $item.Text = $Text
        $item.Location = New-Object Drawing.Point($X,$Y)
        $item.Size = New-Object Drawing.Size($Width,$Height)
        $form.Controls.Add($item)
        return $item
    }
    function Add-QDPicker($Text, $Y) {
        [void](Add-QDLabel $Text 24 $Y 495 23)
        $box = New-Object Windows.Forms.ComboBox
        $box.AccessibleName = $Text
        $box.Location = New-Object Drawing.Point(24,($Y + 23))
        $box.Width = 500
        $box.DropDownStyle = 'DropDownList'
        $box.MaxDropDownItems = 14
        $form.Controls.Add($box)
        return $box
    }
    function Set-QDRows($Box, $Rows, $Selected, [bool]$ShowRegion) {
        $Box.Items.Clear()
        foreach ($row in $Rows) {
            $name = $row.Name
            if ($ShowRegion -and $row.Region) { $name = $row.Region + '  /  ' + $name }
            $index = $Box.Items.Add($name)
            if ($row.Id -ceq $Selected) { $Box.SelectedIndex = $index }
        }
        if ($Box.SelectedIndex -eq -1 -and $Box.Items.Count) { $Box.SelectedIndex = 0 }
    }
    $stageBox = Add-QDPicker 'Stage' 18
    $carBox = Add-QDPicker 'Car' 82
    $modeBox = Add-QDPicker 'Local session' 146
    [void]$modeBox.Items.Add('Hot Lap (timed Free Practice)')
    [void]$modeBox.Items.Add('Free Roam (untimed Free Drive)')
    $modeBox.SelectedIndex = 0
    $logos = New-Object Windows.Forms.CheckBox
    $logos.Location = New-Object Drawing.Point(24,210)
    $logos.Size = New-Object Drawing.Size(230,32)
    $logos.Text = 'Skip startup logos'
    $logos.Checked = $true
    $form.Controls.Add($logos)
    $workshop = New-Object Windows.Forms.LinkLabel
    $workshop.Text = 'Stage Workshop...'
    $workshop.Location = New-Object Drawing.Point(359,218)
    $workshop.Size = New-Object Drawing.Size(165,24)
    $workshop.TextAlign = 'MiddleRight'
    $form.Controls.Add($workshop)
    $start = New-Object Windows.Forms.Button
    $start.Text = 'Start Session'
    $start.Location = New-Object Drawing.Point(24,254)
    $start.Size = New-Object Drawing.Size(155,40)
    $form.Controls.Add($start)
    $cancel = New-Object Windows.Forms.Button
    $cancel.Text = 'Cancel request'
    $cancel.Location = New-Object Drawing.Point(191,254)
    $cancel.Size = New-Object Drawing.Size(135,40)
    $cancel.Visible = $false
    $form.Controls.Add($cancel)
    $remove = New-Object Windows.Forms.LinkLabel
    $remove.Text = 'Remove adapter'
    $remove.Location = New-Object Drawing.Point(395,265)
    $remove.Size = New-Object Drawing.Size(130,24)
    $form.Controls.Add($remove)
    $status = Add-QDLabel '' 24 309 500 77
    $status.AccessibleName = 'Session status'
    $status.ForeColor = [Drawing.Color]::FromArgb(65,71,78)
    $form.AcceptButton = $start
    $timer = New-Object Windows.Forms.Timer
    $timer.Interval = 400
    $ui = @{Run=$null; Install=$null; Stages=@(); Cars=@()}

    $refresh = {
        $ui.Install = Get-QuickDriveInstallation
        $ui.Stages = @()
        $ui.Cars = @()
        $start.Enabled = $false
        $remove.Visible = ($ui.Install.Owned -and $ui.Install.Installed)
        $status.Text = [string]$ui.Install.Detail
        $start.Text = if ($ui.Install.Ready) { 'Start Session' } else { 'Set up launcher...' }
        if (!$ui.Install.Ready -and $ui.Install.GameDirectory -and !$ui.Install.Conflict) {
            $start.Enabled = $true
        }
        try {
            $stageBox.Items.Clear()
            $carBox.Items.Clear()
            if ($ui.Install.GameDirectory) {
                $catalog = Get-QuickDriveCatalog -GameRoot $ui.Install.GameDirectory -Build $ui.Install.Build -Bridge $ui.Install.Bridge
                $ui.Stages = @($catalog.Stages | Sort-Object Region,Name,Id)
                $ui.Cars = @($catalog.Cars | Sort-Object Name,Id)
                Set-QDRows $stageBox $ui.Stages $catalog.Saved.Stage $true
                Set-QDRows $carBox $ui.Cars $catalog.Saved.Car $false
                if ($ui.Install.Ready -and $ui.Stages.Count -and $ui.Cars.Count) {
                    $start.Enabled = $true
                    $status.Text = 'Start with ACR closed. The launcher takes you to the service park.'
                }
            }
        } catch { $status.Text = $_.Exception.Message }
        foreach ($box in @($stageBox,$carBox,$modeBox,$logos)) { $box.Enabled = $ui.Install.Ready }
    }
    $start.Add_Click({
        try {
            if (!$ui.Install.Ready) {
                $name = 'UE4SS_v3.0.1-1208-g6f8dc3cc.zip'
                $archive = Join-Path (Split-Path -Parent $PSScriptRoot) $name
                if (![IO.File]::Exists($archive)) {
                    $dialog = New-Object Windows.Forms.OpenFileDialog
                    try {
                        $dialog.Title = "Select $name"
                        $dialog.Filter = 'Runtime archive (*.zip)|*.zip'
                        if ($dialog.ShowDialog($form) -ne 'OK') { return }
                        $archive = $dialog.FileName
                    } finally { $dialog.Dispose() }
                }
                $plan = Get-QuickDriveInstallPlan -Archive $archive
                if ([Windows.Forms.MessageBox]::Show($form, $plan.Description, 'Install local adapter?', 'YesNo', 'Question',
                    [Windows.Forms.MessageBoxDefaultButton]::Button2) -eq 'Yes') {
                    Install-QuickDrive -Archive $archive -Approval $plan.Id | Out-Null
                    & $refresh
                }
                return
            }
            $mode = if ($modeBox.SelectedIndex -eq 0) {'hotlap'} else {'freedrive'}
            $ui.Run = Start-QDLaunch $ui.Stages[$stageBox.SelectedIndex].Id $ui.Cars[$carBox.SelectedIndex].Id $mode $logos.Checked
            $start.Enabled = $false
            foreach ($box in @($stageBox,$carBox,$modeBox,$logos,$remove,$workshop)) { $box.Enabled = $false }
            $cancel.Visible = $true
            $status.Text = 'Starting ACR through Steam...'
            $timer.Start()
        } catch { $status.Text = $_.Exception.Message }
    })
    $workshop.Add_LinkClicked({
        try {
            $dataPath = Join-Path $env:LOCALAPPDATA 'CreatorRallyQuickDrive'
            $root = Find-QDWorkshop -DataPath $dataPath
            if (!$root) {
                $dialog = New-Object Windows.Forms.FolderBrowserDialog
                $dialog.Description = 'Select the extracted Stage Workshop folder that contains Workshop.ps1.'
                $dialog.ShowNewFolderButton = $false
                try {
                    if ($dialog.ShowDialog($form) -ne 'OK') { return }
                    $root = $dialog.SelectedPath
                } finally { $dialog.Dispose() }
                if (!(Test-QDWorkshopRoot $root)) { throw 'This folder does not contain Stage Workshop.' }
                [void][IO.Directory]::CreateDirectory($dataPath)
                [IO.File]::WriteAllText((Join-Path $dataPath 'workshop-location.txt'),$root)
            }
            & (Join-Path $root 'launcher/StageWorkshop.ps1') -Game $ui.Install.GameDirectory -Owner $form
            & $refresh
        } catch { $status.Text = $_.Exception.Message }
    })
    $remove.Add_LinkClicked({
        try {
            $plan = Get-QuickDriveRemovalPlan
            if ([Windows.Forms.MessageBox]::Show($form, $plan.Description, 'Remove local adapter?', 'YesNo', 'Question',
                [Windows.Forms.MessageBoxDefaultButton]::Button2) -eq 'Yes') {
                Uninstall-QuickDrive -Approval $plan.Id | Out-Null
                & $refresh
            }
        } catch { $status.Text = $_.Exception.Message }
    })
    $cancel.Add_Click({
        try { if ($ui.Run) { [void](Stop-QDRequest $ui.Run.Bridge $ui.Run.Request.id) } }
        catch { $status.Text = $_.Exception.Message }
    })
    $timer.Add_Tick({
        try {
            $result = Get-QDState $ui.Run.Bridge $ui.Run.Request
            $status.Text = $result.detail
            if ($result.state -in 'park','error','cancelled','expired') {
                $timer.Stop()
                if ($result.state -eq 'park') {
                    $status.Text = "At service park: $($ui.Run.Request.stage_name) / $($ui.Run.Request.car_name)."
                }
                Close-QDLaunch $ui.Run
                $ui.Run = $null
                $cancel.Visible = $false
                foreach ($box in @($stageBox,$carBox,$modeBox,$logos,$start,$remove,$workshop)) { $box.Enabled = $true }
            }
        } catch { $status.Text = $_.Exception.Message }
    })
    try {
        & $refresh
        if ($CheckForm) {
            [void]$form.CreateControl()
            Write-QDJson @{stage=$stageBox.Text; car=$carBox.Text; mode=$modeBox.Text;
                stages=$stageBox.Items.Count; cars=$carBox.Items.Count; modes=@($modeBox.Items | ForEach-Object { [string]$_ });
                button=$start.Text; enabled=$start.Enabled; skip_logos=$logos.Checked; detail=$status.Text; workshop=$workshop.Text}
        } else { [void]$form.ShowDialog() }
    } finally {
        $timer.Dispose()
        if ($ui.Run) { Close-QDLaunch $ui.Run }
        $form.Dispose()
    }
}
