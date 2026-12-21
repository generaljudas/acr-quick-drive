foreach ($moduleName in 'Theme.ps1','MenuMerge.ps1') {
    if ('QuickDriveScripts' -as [type]) { . ([QuickDriveScripts]::Load($moduleName)) }
    else { . (Join-Path $PSScriptRoot $moduleName) }
}

function Show-QDWindow([switch]$CheckForm, [scriptblock]$Demo) {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    # The desktop host already includes the picker. Support direct script runs too.
    if (!('QuickDrivePicker' -as [type])) {
        $pickerSource = Join-Path $PSScriptRoot 'QuickDrivePicker.cs'
        if (Test-Path -LiteralPath $pickerSource) {
            Add-Type -Path @($pickerSource,(Join-Path $PSScriptRoot "StagePreview.cs")) -ReferencedAssemblies System.Windows.Forms,System.Drawing
        } else {
            [void][Reflection.Assembly]::LoadFrom((Join-Path (Split-Path $PSScriptRoot) 'Quick Drive.exe'))
        }
    }
    [Windows.Forms.Application]::EnableVisualStyles()
    $form = New-Object Windows.Forms.Form
    $icon = New-Object Drawing.Icon((Join-Path $PSScriptRoot 'QuickDrive.ico'))
    $form.Icon = $icon
    $form.Text = 'Quick Drive | Assetto Corsa Rally'
    $form.AutoScaleMode = 'Dpi'
    $form.ClientSize = New-Object Drawing.Size(550,493)
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.StartPosition = 'CenterScreen'
    $form.Font = New-Object Drawing.Font('Segoe UI', 10)
    function Add-QDLabel($Text, $X, $Y, $Width, $Height) {
        $item = New-Object Windows.Forms.Label
        $item.Text = $Text
        $item.Location = New-Object Drawing.Point($X,$Y)
        $item.Size = New-Object Drawing.Size($Width,$Height)
        $form.Controls.Add($item)
        return $item
    }
    function Add-QDPicker($Text, $Y, $X=24, $Width=500, $LabelWidth=$Width) {
        [void](Add-QDLabel $Text $X $Y $LabelWidth 23)
        $box = New-Object QuickDrivePicker
        $box.AccessibleName = $Text
        $box.Location = New-Object Drawing.Point($X,($Y + 23))
        $box.Width = $Width
        $box.DropDownStyle = 'DropDownList'
        $box.MaxDropDownItems = 14
        $box.Add_DrawItem(${function:Draw-QDSelection})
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
    $stageBox = Add-QDPicker 'Stage' 18 -LabelWidth 175
    $manage = New-Object Windows.Forms.LinkLabel
    $manage.Text = 'Installed stages...'
    $manage.Location = New-Object Drawing.Point(225,16)
    $manage.Size = New-Object Drawing.Size(159,23)
    $manage.TextAlign = 'MiddleRight'
    $form.Controls.Add($manage)
    $manage.BringToFront()
    $darkMode = New-Object Windows.Forms.CheckBox
    $darkMode.Text = '&Dark mode'
    $darkMode.AccessibleName = 'Dark mode'
    $darkMode.SetBounds(410,15,114,25)
    $darkMode.Enabled = ![Windows.Forms.SystemInformation]::HighContrast
    $darkMode.Checked = $darkMode.Enabled -and (Get-QDDarkMode)
    $form.Controls.Add($darkMode)
    $darkMode.BringToFront()
    $preview = New-Object StagePreview
    $preview.SetBounds(548,20,380,452)
    $form.Controls.Add($preview)
    $previewToggle = New-Object Windows.Forms.CheckBox
    $previewToggle.Text = '&Preview'
    $previewToggle.SetBounds(96,15,120,25)
    $form.Controls.Add($previewToggle)
    $previewToggle.BringToFront()
    $previewToggle.Add_CheckedChanged({
        $preview.Visible = $previewToggle.Checked
        $form.ClientSize = [Drawing.Size]::new($(if ($previewToggle.Checked) {952} else {550}),493)
        if ($form.Visible) {
            $screen = [Windows.Forms.Screen]::FromControl($form).WorkingArea
            $form.Left = [Math]::Max($screen.Left,[Math]::Min($form.Left,($screen.Right - $form.Width)))
        }
    })
    $previewToggle.Checked = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Width -ge 980
    $preview.Visible = $previewToggle.Checked
    $carBox = Add-QDPicker 'Car' 82
    $modeBox = Add-QDPicker 'Local session' 146 24 320
    [void]$modeBox.Items.Add('Hot Lap (timed Free Practice)')
    [void]$modeBox.Items.Add('Free Roam (untimed Free Drive)')
    $modeBox.SelectedIndex = 0
    $timeBox = Add-QDPicker 'Time of day' 210 24 242
    $weatherBox = Add-QDPicker 'Weather' 210 282 242
    $wetnessBox = Add-QDPicker 'Starting road wetness' 274 24 242
    $snowBox = Add-QDPicker 'Starting snow cover' 274 282 242
    $logos = New-Object Windows.Forms.CheckBox
    $logos.Location = New-Object Drawing.Point(364,166)
    $logos.Size = New-Object Drawing.Size(160,32)
    $logos.Text = 'Skip startup logos'
    $logos.Checked = $true
    $form.Controls.Add($logos)
    $start = New-Object Windows.Forms.Button
    $start.Text = 'Start Session'
    $start.Location = New-Object Drawing.Point(24,342)
    $start.Size = New-Object Drawing.Size(155,40)
    $form.Controls.Add($start)
    $cancel = New-Object Windows.Forms.Button
    $cancel.Text = 'Cancel request'
    $cancel.Location = New-Object Drawing.Point(191,342)
    $cancel.Size = New-Object Drawing.Size(135,40)
    $cancel.Visible = $false
    $form.Controls.Add($cancel)
    $remove = New-Object Windows.Forms.LinkLabel
    $remove.Text = 'Remove adapter'
    $remove.Location = New-Object Drawing.Point(395,353)
    $remove.Size = New-Object Drawing.Size(130,24)
    $form.Controls.Add($remove)
    $status = Add-QDLabel '' 24 397 500 77
    $status.AccessibleName = 'Session status'
    $form.AcceptButton = $start
    $timer = New-Object Windows.Forms.Timer
    $timer.Interval = 400
    $menuTimer = New-Object Windows.Forms.Timer
    $menuTimer.Interval = 2000
    $auto = @{Work=$null; Closing=$false; Seen=$null; Done=$null; Initial=$null}
    $ui = @{Run=$null; Install=$null; Stages=@(); Cars=@(); Times=@(); Weather=@(); Wetness=@(); Snow=@()}
    $pickers = @($stageBox,$carBox,$modeBox,$timeBox,$weatherBox,$wetnessBox,$snowBox,$logos)
    $weatherBox.Add_SelectedIndexChanged({
        if ($weatherBox.SelectedIndex -lt 0) { return }
        $previous = if ($wetnessBox.SelectedIndex -ge 0) { $ui.Wetness[$wetnessBox.SelectedIndex].id }
        $ui.Wetness = @(Get-QDWetnessOptions $ui.Weather[$weatherBox.SelectedIndex])
        Set-QDRows $wetnessBox $ui.Wetness $previous $false
    })
    $update = @{Task=$null; Release=$null; Ticket=$null; Installing=$false; Cancellation=$null; Closing=$false}
    $updateTimer = New-Object Windows.Forms.Timer
    $updateTimer.Interval = 200
    $updateButton = New-Object Windows.Forms.Button
    $updateButton.Text = 'Update and restart'
    $updateButton.Location = New-Object Drawing.Point(190,342)
    $updateButton.Size = New-Object Drawing.Size(196,40)
    $updateButton.Visible = $false
    $form.Controls.Add($updateButton)
    Set-QDTheme $form $darkMode.Checked
    $darkMode.Add_CheckedChanged({
        Set-QDTheme $form $darkMode.Checked
        Save-QDDarkMode $darkMode.Checked
    })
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
            Snow = $ui.Snow[$snowBox.SelectedIndex].id
            Wetness = $ui.Wetness[$wetnessBox.SelectedIndex].id
            Livery = $(if ($carBox.SelectedIndex -ge 0) { [string]$choices[$ui.Cars[$carBox.SelectedIndex].Id].Key })
            Mode = $modeBox.SelectedIndex
            Logos = $logos.Checked
        } | ConvertTo-Json -Compress
        $QDDesktopUpdate.Begin($update.Ticket, $resume)
        $update.Installing = $true
        $form.Close()
    }
    $updateButton.Add_Click({
        if ($ui.Run -or $update.Task -or $auto.Work) { return }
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
                $updateButton.Enabled = !$ui.Run -and !$auto.Work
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
        if ($auto.Work) {
            $eventArgs.Cancel = $true
            $auto.Closing = $true
            $status.Text = 'Finishing the stage menu before closing...'
            return
        }
        if ($update.Release -and $update.Task) {
            $eventArgs.Cancel = $true
            $update.Closing = $true
            $update.Cancellation.Cancel()
            $status.Text = 'Cancelling the update download...'
        }
    })
    $refreshConditions = {
        if ($ui.Rebinding) { return }
        $previous = $timeBox.SelectedIndex
        $world = if ($stageBox.SelectedIndex -ge 0) { $ui.Stages[$stageBox.SelectedIndex].World }
        $build = if ($ui.Install) { $ui.Install.Build }
        $snow = if ($snowBox.SelectedIndex -ge 0) { $ui.Snow[$snowBox.SelectedIndex].id }
        $ui.Snow = @(Get-QDSnowOptions $world $build)
        Set-QDRows $snowBox $ui.Snow $snow $false
        $snowBox.Enabled = $ui.Install.Ready -and !$ui.Install.NeedsSnowAdapter -and $ui.Snow.Count -gt 1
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

    $specs = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'CarSpecs.json')) | ConvertFrom-Json
    $choices = @{}
    $gear = New-Object Windows.Forms.Button
    $gear.AccessibleName = 'Choose car livery'
    $gear.Text = [char]0x2699
    $gear.Font = [Drawing.Font]::new('Segoe UI Symbol',14)
    $gear.SetBounds(341,5,34,34)
    $gear.FlatStyle = 'Flat'
    $gear.FlatAppearance.BorderSize = 0
    $gear.BackColor = $preview.BackColor
    $gear.ForeColor = [Drawing.Color]::White
    $gear.Visible = $false
    $preview.Controls.Add($gear)
    $hint = New-Object Windows.Forms.ToolTip
    $hint.SetToolTip($gear,'Choose a livery for this car')
    $ui.Vehicle = $false
    $showPreview = {
        $gear.Visible = $previewToggle.Checked -and $ui.Vehicle -and $carBox.SelectedIndex -ge 0
        if ($previewToggle.Checked -and $ui.Vehicle -and $carBox.SelectedIndex -ge 0) {
            $row = $ui.Cars[$carBox.SelectedIndex]
            $spec = $specs.($row.Id)
            if (!$spec) {
                $preview.Display($PSScriptRoot,'','',$row.Name,'Car details unavailable')
                $gear.Visible = $false
                return
            }
            $choice = $choices[$row.Id]
            $years = if ($spec.first -ne $spec.last) { "$($spec.first)-$($spec.last)" } else { $spec.year }
            $summary = '{0}   /   {1}   /   {2}' -f $years,($spec.group -replace 'Group','Group '),($spec.category -replace '_',' ')
            $label = if ($choice) { $choice.Label } else { 'Game setting' }
            $preview.DisplayCar($PSScriptRoot,$ui.Install.GameDirectory,$row.Id,$row.Name,$summary,
                [string[]]@(Get-QDCarLines $spec),$label,$choice.Photo)
            return
        }
        if (!$previewToggle.Checked -or $stageBox.SelectedIndex -lt 0 -or !$ui.Stages.Count) {
            $preview.Display($PSScriptRoot,'','','Stage preview','Choose a stage')
            return
        }
        $row = $ui.Stages[$stageBox.SelectedIndex]
        $detail = $row.Region
        if ($row.LengthKm -ge 1) { $detail += ('   /   {0:0.##} km' -f $row.LengthKm) }
        elseif ($row.LengthKm -gt 0) { $detail += ('   /   {0:0} m' -f ($row.LengthKm * 1000)) }
        $preview.Display($PSScriptRoot,$ui.Install.GameDirectory,$row.Id,$row.Name,$detail)
    }
    $browse = New-Object Windows.Forms.Timer
    $browse.Interval = 80
    $browse.Add_Tick($showPreview)
    $showStage = { if (!$ui.Rebinding) { $ui.Vehicle=$false; & $showPreview } }
    $showCar = { $ui.Vehicle=$true; & $showPreview }
    $stageBox.Add_Enter($showStage)
    $stageBox.Add_MouseDown($showStage)
    $carBox.Add_Enter($showCar)
    $carBox.Add_MouseDown($showCar)
    $carBox.Add_DropDown({ & $showCar; $browse.Start() })
    $carBox.Add_DropDownClosed({ $browse.Stop(); & $showCar })
    $carBox.Add_SelectedIndexChanged({ if ($ui.Vehicle) { & $showPreview } })
    $stageBox.Add_DropDown({ & $showStage; $browse.Start() })
    $stageBox.Add_DropDownClosed({ $browse.Stop(); & $showPreview })
    $stageBox.Add_SelectedIndexChanged($showStage)
    $previewToggle.Add_CheckedChanged($showPreview)

    $menu = New-Object Windows.Forms.ContextMenuStrip
    $gear.Add_Click({
        if ($carBox.SelectedIndex -lt 0 -or $ui.Run) { return }
        $carId = $ui.Cars[$carBox.SelectedIndex].Id
        $available = @(Get-QDLiveries $carId)
        foreach ($oldItem in @($menu.Items)) { $oldItem.Dispose() }
        $menu.Items.Clear()
        foreach ($entry in $available) {
            $item = $menu.Items.Add($entry.Label.Replace('&','&&'))
            $item.Tag = $entry
            if ($ui.Install.LegacyAdapter -and $entry.Key) { $item.Enabled = $false }
            $item.Checked = $entry.Key -ceq [string]$choices[$carId].Key
            $item.Add_Click({
                param($sender,$eventArgs)
                $choices[$ui.Cars[$carBox.SelectedIndex].Id] = $sender.Tag
                & $showCar
            })
        }
        if ($available.Count -eq 2) {
            $empty = $menu.Items.Add('No custom liveries installed')
            $empty.Enabled = $false
        }
        if ($ui.Install.LegacyAdapter) {
            $info = $menu.Items.Add('External add-on needs a livery update')
            $info.Enabled = $false
        }
        $menu.Show($gear,[Drawing.Point]::new($gear.Width,$gear.Height),'BelowLeft')
    })
    $refresh = {
        $ui.Vehicle = $false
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
                $ui.Stages = @($catalog.Stages | Sort-Object Region,Name,Id)
                $ui.Cars = @($catalog.Cars | Sort-Object Name,Id)
                Set-QDRows $stageBox $ui.Stages $catalog.Saved.Stage $true
                Set-QDRows $carBox $ui.Cars $catalog.Saved.Car $false
                if ($ui.Install.Ready -and $ui.Stages.Count -and $ui.Cars.Count) {
                    $start.Enabled = $true
                    $status.Text = if ($catalog.Unregistered.Count) {
                        'Some maps need compatible menu entries. See Installed stages.'
                    } else { 'Start with ACR closed. The launcher takes you to the service park.' }
                }
            }
        } catch { $status.Text = $_.Exception.Message }
        & $refreshConditions
        & $showPreview
        foreach ($box in $pickers) { $box.Enabled = $ui.Install.Ready }
        $snowBox.Enabled = $ui.Install.Ready -and !$ui.Install.NeedsSnowAdapter -and $ui.Snow.Count -gt 1
        $auto.Message = $status.Text
        $auto.Done = $auto.Seen = $auto.Initial = $null
    }
    # Two identical samples let a multi-file install settle. Only the desktop
    # starts this timer. CLI discovery, previews, demos and form checks stay read-only.
    $reloadMenu = {
        $catalog = Get-QuickDriveCatalog -GameRoot $ui.Install.GameDirectory -Build $ui.Install.Build -Bridge $ui.Install.Bridge
        $selected = if ($stageBox.SelectedIndex -ge 0) { $ui.Stages[$stageBox.SelectedIndex].Id }
        $ui.Rebinding = $true
        $stageBox.BeginUpdate()
        try {
            $ui.Stages = @($catalog.Stages | Sort-Object Region,Name,Id)
            Set-QDRows $stageBox $ui.Stages $selected $true
        } finally {
            $stageBox.EndUpdate()
            $ui.Rebinding = $false
        }
        & $refreshConditions
        & $showPreview
        if ($selected -and $selected -notin $ui.Stages.Id) {
            $status.Text = 'The selected stage was removed. Choose another stage.'
        } elseif ($catalog.Unregistered.Count) {
            $status.Text = 'Some maps still need compatible menu entries. See Installed stages.'
        }
    }
    $pollMenu = {
        if ($auto.Work) {
            if (!$auto.Work.Read.IsCompleted) { return }
            $work = $auto.Work
            try {
                $result = $work.Worker.EndInvoke($work.Read)[0]
                if (!$result -or $result.State -notin 'Current','Deferred','Merged') { throw 'No menu status returned.' }
                $after = Get-QDMenuSnapshot $ui.Install.GameDirectory
                if ($result.State -eq 'Deferred' -or $after.Inputs -cne $auto.Before.Inputs) {
                    $auto.Seen = $null
                    $status.Text = 'Waiting for stage changes to finish...'
                } else {
                    $status.Text = $auto.Message
                    if ($result.State -eq 'Merged') { $status.Text = $result.Detail }
                    if ($auto.Done -or $result.State -eq 'Merged' -or $after.Key -cne $auto.Initial) {
                        if ($ui.Install.Ready -and $result.State -eq 'Current') { $status.Text = 'Stage list refreshed.' }
                        & $reloadMenu
                    }
                    $auto.Done = $after.Key
                }
            } catch {
                $auto.Done = $auto.Before.Key
                $status.Text = 'Menu update paused. ' + $_.Exception.GetBaseException().Message
            } finally {
                $work.Worker.Dispose()
                $auto.Work = $null
                $menuTimer.Interval = 2000
                $start.Enabled = $auto.StartEnabled
                $manage.Enabled = $remove.Enabled = $true
                $updateButton.Enabled = !$update.Task
                if ($auto.Closing) { $form.Close() }
            }
            return
        }
        if ($auto.Paused -or !$form.Enabled -or $ui.Run -or $update.Installing -or ($update.Release -and $update.Task) -or
            !$ui.Install.GameDirectory -or $ui.Install.Build -cne $script:QuickDriveBuild) { return }
        try {
            $snapshot = Get-QDMenuSnapshot $ui.Install.GameDirectory
            if ($snapshot.Key -ceq $auto.Done) {
                if ($auto.Seen -and $auto.Seen -cne $auto.Done) { $status.Text = $auto.Message }
                $auto.Seen = $null
                return
            }
            if (!$snapshot.Complete -or $snapshot.Key -cne $auto.Seen) {
                $auto.Seen = $snapshot.Key
                if (!$snapshot.Complete) { $status.Text = 'Waiting for complete stage packages...' }
                return
            }
            if ($snapshot.Empty) {
                $status.Text = $auto.Message
                if ($auto.Done -or $auto.Initial -cne $snapshot.Key) { & $reloadMenu }
                $auto.Done = $snapshot.Key
                return
            }
            if (Test-QDMenuBusy) {
                $status.Text = 'The menu will update when ACR, ACR Launcher and Contour are closed.'
                return
            }
            if ($stageBox.DroppedDown -or $carBox.DroppedDown) { return }
            $auto.Before = $snapshot
            $auto.Work = Start-QDAutomaticMenu $ui.Install $snapshot.Key
            $auto.StartEnabled = $start.Enabled
            $start.Enabled = $manage.Enabled = $remove.Enabled = $updateButton.Enabled = $false
            $status.Text = 'Checking and updating the stage menu...'
            $menuTimer.Interval = 150
        } catch {
            $status.Text = 'Menu update paused. ' + $_.Exception.GetBaseException().Message
        }
    }
    $menuTimer.Add_Tick($pollMenu)
    $start.Add_Click({
        $auto.Paused = $true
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
            $mode = if ($modeBox.SelectedIndex -eq 0) {'hotlap'} else {'freedrive'}
            $conditions = @{
                Livery=[string]$choices[$ui.Cars[$carBox.SelectedIndex].Id].Key
                TimeOfDay=$ui.Times[$timeBox.SelectedIndex].id
                Weather=$ui.Weather[$weatherBox.SelectedIndex]
                Snow=$ui.Snow[$snowBox.SelectedIndex].id
                Wetness=$ui.Wetness[$wetnessBox.SelectedIndex].id
            }
            $ui.Run = Start-QDLaunch $ui.Stages[$stageBox.SelectedIndex].Id $ui.Cars[$carBox.SelectedIndex].Id $mode $logos.Checked @conditions
            $gear.Enabled = $false
            $updateButton.Visible = $false
            $updateButton.Enabled = $false
            $start.Enabled = $false
            foreach ($box in $pickers + @($remove,$manage)) { $box.Enabled = $false }
            $cancel.Visible = $true
            $status.Text = 'Starting ACR through Steam...'
            $timer.Start()
        } catch { $status.Text = $_.Exception.Message }
        finally { $auto.Paused = $false }
    })
    $manage.Add_LinkClicked({
        $auto.Paused = $true
        try {
            Show-QDStagesWindow -Owner $form -Installation $ui.Install
            & $refresh
        } catch { $status.Text = $_.Exception.Message }
        finally { $auto.Paused = $false }
    })
    $remove.Add_LinkClicked({
        $auto.Paused = $true
        try {
            $plan = Get-QuickDriveRemovalPlan
            if ([Windows.Forms.MessageBox]::Show($form, $plan.Description, 'Remove local adapter?', 'YesNo', 'Question',
                [Windows.Forms.MessageBoxDefaultButton]::Button2) -eq 'Yes') {
                Uninstall-QuickDrive -Approval $plan.Id | Out-Null
                & $refresh
            }
        } catch { $status.Text = $_.Exception.Message }
        finally { $auto.Paused = $false }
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
                    if ($ui.Run.Request.weather -cne 'default') {
                        $status.Text += " Weather: $($weatherBox.Text)."
                    }
                    if ($null -ne $ui.Run.Request.snow_percent) {
                        $status.Text += " Starting snow cover $($ui.Run.Request.snow_percent)%."
                    }
                    if ($null -ne $ui.Run.Request.wetness_percent) {
                        $status.Text += " Starting wetness $($ui.Run.Request.wetness_percent)%."
                    }
                }
                Close-QDLaunch $ui.Run
                $ui.Run = $null
                $gear.Enabled = $true
                $updateButton.Enabled = !$update.Task
                $cancel.Visible = $false
                $updateButton.Visible = $null -ne $update.Release
                foreach ($box in $pickers + @($start,$remove,$manage)) { $box.Enabled = $true }
                $snowBox.Enabled = !$ui.Install.NeedsSnowAdapter -and $ui.Snow.Count -gt 1
            }
        } catch { $status.Text = $_.Exception.Message }
    })
    try {
        & $refresh
        if ($QDUpdateResume) {
            $previous = $QDUpdateResume | ConvertFrom-Json
            if ($ui.Stages.Count) { Set-QDRows $stageBox $ui.Stages $previous.Stage $true }
            if ($ui.Cars.Count) { Set-QDRows $carBox $ui.Cars $previous.Car $false }
            if ($previous.Livery -and $carBox.SelectedIndex -ge 0 -and $ui.Cars[$carBox.SelectedIndex].Id -ceq $previous.Car) {
                $choices[$previous.Car] = Get-QDLiveries $previous.Car | Where-Object { $_.Key -ceq $previous.Livery }
            }
            $modeBox.SelectedIndex = $previous.Mode
            $logos.Checked = $previous.Logos
            $timeBox.SelectedIndex = [Math]::Max(0,[Array]::IndexOf($ui.Times.id,$previous.Time))
            $weatherBox.SelectedIndex = [Math]::Max(0,[Array]::IndexOf($ui.Weather,$previous.Weather))
            $snowBox.SelectedIndex = [Math]::Max(0,[Array]::IndexOf(@($ui.Snow | ForEach-Object id),$previous.Snow))
            $wetnessBox.SelectedIndex = [Math]::Max(0,[Array]::IndexOf($ui.Wetness.id,$previous.Wetness))
        }
        if ($Demo) {
            & $Demo
        } elseif ($CheckForm) {
            [void]$form.CreateControl()
            Write-QDJson @{stage=$stageBox.Text; car=$carBox.Text; mode=$modeBox.Text; time_of_day=$timeBox.Text; times=@($timeBox.Items);
                weather=$weatherBox.Text; weather_options=@($weatherBox.Items);
                snow=$snowBox.Text; snow_options=@($snowBox.Items); snow_enabled=$snowBox.Enabled;
                wetness=$wetnessBox.Text; wetness_options=@($wetnessBox.Items);
                stages=$stageBox.Items.Count; cars=$carBox.Items.Count; modes=@($modeBox.Items | ForEach-Object { [string]$_ });
                dark_mode=$darkMode.Checked; button=$start.Text; enabled=$start.Enabled; skip_logos=$logos.Checked; detail=$status.Text}
        } else {
            if ($QDDesktopUpdate -and $QDDesktopUpdate.Available) {
                $update.Task = $QDDesktopUpdate.Check()
                $updateTimer.Start()
            }
            $form.Add_Shown({
                & $pollMenu
                $auto.Initial = $auto.Seen
                $menuTimer.Start()
            })
            [void]$form.ShowDialog()
        }
    } finally {
        $menuTimer.Dispose()
        if ($auto.Work) { $auto.Work.Worker.Dispose() }
        $updateTimer.Dispose()
        if ($update.Cancellation) { $update.Cancellation.Dispose() }
        if ($update.Ticket -and !$update.Installing) { $QDDesktopUpdate.Discard($update.Ticket) }
        $menu.Dispose()
        $hint.Dispose()
        $browse.Dispose()
        $timer.Dispose()
        if ($ui.Run) { Close-QDLaunch $ui.Run }
        $form.Dispose()
        $icon.Dispose()
    }
}
