function Show-QDWindow([switch]$CheckForm) {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [Windows.Forms.Application]::EnableVisualStyles()
    $form = New-Object Windows.Forms.Form
    $icon = New-Object Drawing.Icon((Join-Path $PSScriptRoot 'QuickDrive.ico'))
    $form.Icon = $icon
    $form.Text = 'Quick Drive | Assetto Corsa Rally'
    $form.AutoScaleMode = 'Dpi'
    $form.ClientSize = New-Object Drawing.Size(550,523)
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
    function Add-QDPicker($Text, $Y, $X=24, $Width=500) {
        [void](Add-QDLabel $Text $X $Y $Width 23)
        $box = New-Object Windows.Forms.ComboBox
        $box.AccessibleName = $Text
        $box.Location = New-Object Drawing.Point($X,($Y + 23))
        $box.Width = $Width
        $box.DropDownStyle = 'DropDownList'
        $box.MaxDropDownItems = 14
        $form.Controls.Add($box)
        return $box
    }
    function Set-QDRows($Box, $Rows, $Selected, [bool]$ShowRegion) {
        $Box.Items.Clear()
        foreach ($row in $Rows) {
            $name = $row.Name
            if ($ShowRegion) {
                if ($row.Region) { $name = $row.Region + '  /  ' + $name }
                if ($row.LengthKm -ge 1) { $name += ('  -  {0:0.##} km' -f $row.LengthKm) }
                elseif ($row.LengthKm -gt 0) { $name += ('  -  {0:0} m' -f ($row.LengthKm * 1000)) }
            }
            $index = $Box.Items.Add($name)
            if ($row.Id -ceq $Selected) { $Box.SelectedIndex = $index }
        }
        if ($Box.SelectedIndex -eq -1 -and $Box.Items.Count) { $Box.SelectedIndex = 0 }
    }
    $stageBox = Add-QDPicker 'Stage' 18
    $manage = New-Object Windows.Forms.LinkLabel
    $manage.Text = 'Installed stages...'
    $manage.Location = New-Object Drawing.Point(365,18)
    $manage.Size = New-Object Drawing.Size(159,23)
    $manage.TextAlign = 'MiddleRight'
    $form.Controls.Add($manage)
    $manage.BringToFront()
    $carBox = Add-QDPicker 'Car' 82
    $modeBox = Add-QDPicker 'Local session' 146 24 258
    [void]$modeBox.Items.Add('Hot Lap (timed Free Practice)')
    [void]$modeBox.Items.Add('Free Roam (untimed Free Drive)')
    $modeBox.SelectedIndex = 0
    $online = New-Object Windows.Forms.CheckBox
    $online.Text = 'Online Time Attack'
    $online.Location = New-Object Drawing.Point(300,166)
    $online.Size = New-Object Drawing.Size(224,32)
    $form.Controls.Add($online)
    $hint = Add-QDLabel '' 24 204 500 26
    $hint.ForeColor = [Drawing.Color]::FromArgb(65,71,78)
    $hint.AccessibleName = 'Time Attack requirements'
    $timeBox = Add-QDPicker 'Time of day' 240 24 242
    $weatherBox = Add-QDPicker 'Weather' 240 282 242
    $wetnessBox = Add-QDPicker 'Starting road wetness' 304 24 242
    $logos = New-Object Windows.Forms.CheckBox
    $logos.Location = New-Object Drawing.Point(282,324)
    $logos.Size = New-Object Drawing.Size(230,32)
    $logos.Text = 'Skip startup logos'
    $logos.Checked = $true
    $form.Controls.Add($logos)
    $start = New-Object Windows.Forms.Button
    $start.Text = 'Start Session'
    $start.Location = New-Object Drawing.Point(24,372)
    $start.Size = New-Object Drawing.Size(155,40)
    $form.Controls.Add($start)
    $cancel = New-Object Windows.Forms.Button
    $cancel.Text = 'Cancel request'
    $cancel.Location = New-Object Drawing.Point(191,372)
    $cancel.Size = New-Object Drawing.Size(135,40)
    $cancel.Visible = $false
    $form.Controls.Add($cancel)
    $remove = New-Object Windows.Forms.LinkLabel
    $remove.Text = 'Remove adapter'
    $remove.Location = New-Object Drawing.Point(395,383)
    $remove.Size = New-Object Drawing.Size(130,24)
    $form.Controls.Add($remove)
    $status = Add-QDLabel '' 24 427 500 77
    $status.AccessibleName = 'Session status'
    $status.ForeColor = [Drawing.Color]::FromArgb(65,71,78)
    $form.AcceptButton = $start
    $timer = New-Object Windows.Forms.Timer
    $timer.Interval = 400
    $ui = @{Run=$null; Install=$null; Stages=@(); Cars=@(); Times=@(); Weather=@(); Wetness=@()}
    $pickers = @($stageBox,$carBox,$modeBox,$online,$timeBox,$weatherBox,$wetnessBox,$logos)
    $refreshOnline = {
        $ready = $ui.Install.Ready -and !$ui.Run
        $stock = $stageBox.SelectedIndex -ge 0 -and $ui.Stages[$stageBox.SelectedIndex].Stock
        $defaults = $timeBox.SelectedIndex -eq 0 -and $weatherBox.SelectedIndex -eq 0 -and $wetnessBox.SelectedIndex -eq 0
        $online.Enabled = $ready -and $stock -and $defaults
        $modeBox.Enabled = $timeBox.Enabled = $weatherBox.Enabled = $wetnessBox.Enabled = $ready -and !$online.Checked
        $hint.Text = if (!$ui.Install.Ready) { '' }
            elseif ($online.Checked) { 'ACR sets conditions and may publish your time to the leaderboard.' }
            elseif (!$stock) { 'Choose a stock stage to enable Online Time Attack.' }
            elseif (!$defaults) { 'Set time, weather and wetness to Game setting for Time Attack.' }
            else { 'Online Time Attack uses stock stages and ACR conditions.' }
    }
    $online.Add_CheckedChanged({
        $selected = $ui.Stages[$stageBox.SelectedIndex].Id
        $ui.Stages = $ui.AllStages
        if ($online.Checked) { $ui.Stages = @($ui.AllStages | Where-Object Stock) }
        Set-QDRows $stageBox $ui.Stages $selected $true
        & $refreshOnline
    })
    $timeBox.Add_SelectedIndexChanged($refreshOnline)
    $wetnessBox.Add_SelectedIndexChanged($refreshOnline)
    $weatherBox.Add_SelectedIndexChanged({
        if ($weatherBox.SelectedIndex -lt 0) { return }
        $previous = if ($wetnessBox.SelectedIndex -ge 0) { $ui.Wetness[$wetnessBox.SelectedIndex].id }
        $ui.Wetness = @(Get-QDWetnessOptions $ui.Weather[$weatherBox.SelectedIndex])
        Set-QDRows $wetnessBox $ui.Wetness $previous $false
        & $refreshOnline
    })
    $update = @{Task=$null; Release=$null; Ticket=$null; Installing=$false; Cancellation=$null; Closing=$false}
    $updateTimer = New-Object Windows.Forms.Timer
    $updateTimer.Interval = 200
    $updateButton = New-Object Windows.Forms.Button
    $updateButton.Text = 'Update and restart'
    $updateButton.Location = New-Object Drawing.Point(190,372)
    $updateButton.Size = New-Object Drawing.Size(196,40)
    $updateButton.Visible = $false
    $form.Controls.Add($updateButton)
    $installUpdate = {
        if ($ui.Run) {
            $updateButton.Text = 'Restart to update'
            $updateButton.Enabled = $true
            return
        }
        $resume = @{
            Stage = $(if ($stageBox.SelectedIndex -ge 0) { $ui.Stages[$stageBox.SelectedIndex].Id })
            Car = $(if ($carBox.SelectedIndex -ge 0) { $ui.Cars[$carBox.SelectedIndex].Id })
            Time = $ui.Times[$timeBox.SelectedIndex].id
            Weather = $ui.Weather[$weatherBox.SelectedIndex]
            Wetness = $ui.Wetness[$wetnessBox.SelectedIndex].id
            Mode = $modeBox.SelectedIndex
            TimeAttack = $online.Checked
            Logos = $logos.Checked
        } | ConvertTo-Json -Compress
        $QDDesktopUpdate.Begin($update.Ticket, $resume)
        $update.Installing = $true
        $form.Close()
    }
    $updateButton.Add_Click({
        if ($ui.Run -or $update.Task) { return }
        $updateButton.Enabled = $false
        try {
            if ($update.Ticket) { & $installUpdate; return }
            $updateButton.Text = 'Downloading update...'
            $update.StartEnabled = $start.Enabled
            $update.ManageEnabled = $manage.Enabled
            $start.Enabled = $manage.Enabled = $remove.Enabled = $false
            $update.Cancellation = [Threading.CancellationTokenSource]::new()
            $update.Task = $QDDesktopUpdate.Prepare($update.Release, $null, $update.Cancellation.Token)
            $updateTimer.Start()
        } catch {
            $start.Enabled = $update.StartEnabled
            $manage.Enabled = $update.ManageEnabled
            $remove.Enabled = $true
            $status.Text = $_.Exception.GetBaseException().Message
            $updateButton.Text = 'Retry update'
            $updateButton.Enabled = $true
        }
    })
    $updateTimer.Add_Tick({
        if (!$update.Task.IsCompleted) { return }
        $updateTimer.Stop()
        $task = $update.Task
        $update.Task = $null
        try {
            $result = $task.GetAwaiter().GetResult()
            if (!$update.Release) {
                if (!$result) { return }
                $update.Release = $result
                $updateButton.Text = "Update to $($result.Version)"
                $updateButton.Visible = !$ui.Run
                $updateButton.Enabled = !$ui.Run
            } else {
                $update.Ticket = $result
                if (!$update.Closing) { & $installUpdate }
            }
        } catch {
            if ($update.Release) {
                $start.Enabled = $update.StartEnabled
                $manage.Enabled = $update.ManageEnabled
                $remove.Enabled = $true
                $status.Text = $_.Exception.GetBaseException().Message
                $updateButton.Text = 'Retry update'
                $updateButton.Enabled = !$ui.Run
            }
        } finally {
            if ($update.Cancellation) { $update.Cancellation.Dispose(); $update.Cancellation = $null }
            if ($update.Closing) { $form.Close() }
        }
    })
    $form.Add_FormClosing({
        param($sender,$eventArgs)
        if ($update.Release -and $update.Task) {
            $eventArgs.Cancel = $true
            $update.Closing = $true
            $update.Cancellation.Cancel()
            $status.Text = 'Cancelling the update download...'
        }
    })
    $refreshConditions = {
        $previous = $timeBox.SelectedIndex
        $world = if ($stageBox.SelectedIndex -ge 0) { $ui.Stages[$stageBox.SelectedIndex].World }
        $build = if ($ui.Install) { $ui.Install.Build }
        $ui.Times = @(Get-QDTimeOptions $world $build)
        $timeBox.Items.Clear()
        foreach ($time in $ui.Times) { [void]$timeBox.Items.Add($time.name) }
        $timeBox.SelectedIndex = [Math]::Max(0,$previous)
        $weather = if ($weatherBox.SelectedIndex -ge 0) { $ui.Weather[$weatherBox.SelectedIndex] }
        $ui.Weather = @(Get-QDWeatherOptions $world $build)
        $weatherBox.Items.Clear()
        foreach ($key in $ui.Weather) { [void]$weatherBox.Items.Add($script:QDWeatherLabels[$key]) }
        $weatherBox.SelectedIndex = [Math]::Max(0,[Array]::IndexOf($ui.Weather,$weather))
    }
    $stageBox.Add_SelectedIndexChanged($refreshConditions)

    $refresh = {
        $online.Checked = $false
        $ui.Install = Get-QuickDriveInstallation
        $manage.Enabled = [bool]$ui.Install.GameDirectory
        $ui.Stages = @()
        $ui.Cars = @()
        $start.Enabled = $false
        $remove.Visible = ($ui.Install.Owned -and $ui.Install.Installed)
        $status.Text = [string]$ui.Install.Detail
        if (!$ui.Install.GameDirectory) {
            $start.Text = 'Locate ACR...'
            $start.Enabled = $true
        } elseif ($ui.Install.Ready) {
            $start.Text = 'Start Session'
        } elseif ($ui.Install.CanUpdateAdapter) {
            $start.Text = 'Update add-on...'
            $start.Enabled = $true
        } else {
            $start.Text = 'Set up launcher...'
            $start.Enabled = $ui.Install.CanSetup
        }
        try {
            $stageBox.Items.Clear()
            $carBox.Items.Clear()
            if ($ui.Install.GameDirectory -and $ui.Install.Build -ceq $script:QuickDriveBuild) {
                $catalog = Get-QuickDriveCatalog -GameRoot $ui.Install.GameDirectory -Build $ui.Install.Build -Bridge $ui.Install.Bridge
                $ui.AllStages = $ui.Stages = @($catalog.Stages | Sort-Object Region,Name,Id)
                $ui.Cars = @($catalog.Cars | Sort-Object Name,Id)
                Set-QDRows $stageBox $ui.Stages $catalog.Saved.Stage $true
                Set-QDRows $carBox $ui.Cars $catalog.Saved.Car $false
                if ($ui.Install.Ready -and $ui.Stages.Count -and $ui.Cars.Count) {
                    $start.Enabled = $true
                    $status.Text = 'Start with ACR closed. The launcher takes you to the service park.'
                }
            }
        } catch { $status.Text = $_.Exception.Message }
        & $refreshConditions
        foreach ($box in $pickers) { $box.Enabled = $ui.Install.Ready }
        & $refreshOnline
    }
    $start.Add_Click({
        try {
            if (!$ui.Install.GameDirectory) {
                $dialog = New-Object Windows.Forms.FolderBrowserDialog
                try {
                    $dialog.Description = 'Select the Assetto Corsa Rally game folder inside steamapps\common.'
                    $dialog.ShowNewFolderButton = $false
                    if ($dialog.ShowDialog($form) -ne 'OK') { return }
                    Set-QuickDriveGameFolder $dialog.SelectedPath
                } finally { $dialog.Dispose() }
                & $refresh
                return
            }
            if ($ui.Install.CanUpdateAdapter) {
                $plan = Get-QdAdapterUpdatePlan
                if ([Windows.Forms.MessageBox]::Show($form, $plan.Description, 'Update Quick Drive add-on?', 'YesNo',
                    'Question', [Windows.Forms.MessageBoxDefaultButton]::Button2) -eq 'Yes') {
                    Update-QdAdapter -Approval $plan.Id
                    & $refresh
                }
                return
            }
            if (!$ui.Install.Ready) {
                $setupMessage = Show-QDSetupWindow $form
                & $refresh
                if ($setupMessage -and $ui.Install.Ready) { $status.Text = $setupMessage }
                return
            }
            $mode = if ($online.Checked) {'timeattack'} elseif ($modeBox.SelectedIndex -eq 0) {'hotlap'} else {'freedrive'}
            $conditions = @{
                TimeOfDay=$ui.Times[$timeBox.SelectedIndex].id
                Weather=$ui.Weather[$weatherBox.SelectedIndex]
                Wetness=$ui.Wetness[$wetnessBox.SelectedIndex].id
            }
            $ui.Run = Start-QDLaunch $ui.Stages[$stageBox.SelectedIndex].Id $ui.Cars[$carBox.SelectedIndex].Id $mode $logos.Checked @conditions
            $updateButton.Visible = $false
            $updateButton.Enabled = $false
            $start.Enabled = $false
            foreach ($box in $pickers + @($remove,$manage)) { $box.Enabled = $false }
            $cancel.Visible = $true
            $status.Text = 'Starting ACR through Steam...'
            $timer.Start()
        } catch { $status.Text = $_.Exception.Message }
    })
    $manage.Add_LinkClicked({
        try {
            Show-QDStagesWindow -Owner $form -Installation $ui.Install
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
                    if ($ui.Run.Request.mode -ceq 'timeattack') {
                        $status.Text += ' Time Attack confirmed. Check ACR for leaderboard results.'
                    }
                    if ($ui.Run.Request.weather -cne 'default') {
                        $status.Text += " Weather: $($weatherBox.Text)."
                    }
                    if ($null -ne $ui.Run.Request.wetness_percent) {
                        $status.Text += " Starting wetness $($ui.Run.Request.wetness_percent)%."
                    }
                }
                Close-QDLaunch $ui.Run
                $ui.Run = $null
                $updateButton.Enabled = !$update.Task
                $cancel.Visible = $false
                $updateButton.Visible = $null -ne $update.Release
                foreach ($box in $pickers + @($start,$remove,$manage)) { $box.Enabled = $true }
                & $refreshOnline
            }
        } catch { $status.Text = $_.Exception.Message }
    })
    try {
        & $refresh
        if ($QDUpdateResume) {
            $previous = $QDUpdateResume | ConvertFrom-Json
            if ($ui.Stages.Count) { Set-QDRows $stageBox $ui.Stages $previous.Stage $true }
            if ($ui.Cars.Count) { Set-QDRows $carBox $ui.Cars $previous.Car $false }
            $modeBox.SelectedIndex = $previous.Mode
            $logos.Checked = $previous.Logos
            $timeBox.SelectedIndex = [Math]::Max(0,[Array]::IndexOf($ui.Times.id,$previous.Time))
            $weatherBox.SelectedIndex = [Math]::Max(0,[Array]::IndexOf($ui.Weather,$previous.Weather))
            $wetnessBox.SelectedIndex = [Math]::Max(0,[Array]::IndexOf($ui.Wetness.id,$previous.Wetness))
            if ($previous.TimeAttack -eq $true -and $online.Enabled -and
                $ui.Stages[$stageBox.SelectedIndex].Id -ceq $previous.Stage -and
                $ui.Cars[$carBox.SelectedIndex].Id -ceq $previous.Car -and
                $previous.Time -ceq 'default' -and $previous.Weather -ceq 'default' -and $previous.Wetness -ceq 'default') {
                $online.Checked = $true
            }
        }
        if ($CheckForm) {
            [void]$form.CreateControl()
            Write-QDJson @{stage=$stageBox.Text; car=$carBox.Text; mode=$(if ($online.Checked) { $online.Text } else { $modeBox.Text })
                time_attack_available=$online.Enabled; conditions_enabled=$timeBox.Enabled; hint=$hint.Text
                time_of_day=$timeBox.Text; times=@($timeBox.Items);
                weather=$weatherBox.Text; weather_options=@($weatherBox.Items);
                wetness=$wetnessBox.Text; wetness_options=@($wetnessBox.Items);
                stages=$stageBox.Items.Count; cars=$carBox.Items.Count; modes=@($modeBox.Items | ForEach-Object { [string]$_ });
                button=$start.Text; enabled=$start.Enabled; skip_logos=$logos.Checked; detail=$status.Text}
        } else {
            if ($QDDesktopUpdate -and $QDDesktopUpdate.Available) {
                $update.Task = $QDDesktopUpdate.Check()
                $updateTimer.Start()
            }
            [void]$form.ShowDialog()
        }
    } finally {
        $updateTimer.Dispose()
        if ($update.Cancellation) { $update.Cancellation.Dispose() }
        if ($update.Ticket -and !$update.Installing) { $QDDesktopUpdate.Discard($update.Ticket) }
        $timer.Dispose()
        if ($ui.Run) { Close-QDLaunch $ui.Run }
        $form.Dispose()
        $icon.Dispose()
    }
}
