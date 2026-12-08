function Show-QDSetupWindow($Owner) {
    $dialog = New-Object Windows.Forms.Form
    $dialog.Icon = $Owner.Icon
    $dialog.Text = 'Set up Quick Drive'
    $dialog.ClientSize = New-Object Drawing.Size(550,385)
    $dialog.AutoScaleMode = 'Dpi'
    $dialog.FormBorderStyle = 'FixedDialog'
    $dialog.MinimizeBox = $false
    $dialog.MaximizeBox = $false
    $dialog.StartPosition = 'CenterParent'
    $dialog.Font = $Owner.Font
    $dialog.BackColor = [Drawing.Color]::White

    $intro = New-Object Windows.Forms.Label
    $intro.Text = 'Quick Drive uses an add-on called UE4SS to tell ACR which stage and car you chose, so you can start without picking them again in the game.'
    $intro.SetBounds(20,18,510,47)
    $dialog.Controls.Add($intro)
    $status = New-Object Windows.Forms.Label
    $status.AccessibleName = 'Setup status'
    $status.SetBounds(20,76,510,58)
    $dialog.Controls.Add($status)
    $details = New-Object Windows.Forms.TextBox
    $details.AccessibleName = 'Setup details'
    $details.Multiline = $true
    $details.ReadOnly = $true
    $details.ScrollBars = 'Vertical'
    $details.SetBounds(20,140,510,182)
    $details.Visible = $false
    $dialog.Controls.Add($details)

    $primary = New-Object Windows.Forms.Button
    $primary.Text = 'Install add-on'
    $primary.SetBounds(20,337,139,32)
    $primary.Enabled = $false
    $dialog.Controls.Add($primary)
    $browse = New-Object Windows.Forms.Button
    $browse.Text = 'Use a ZIP...'
    $browse.SetBounds(172,337,114,32)
    $dialog.Controls.Add($browse)
    $manual = New-Object Windows.Forms.LinkLabel
    $manual.Text = 'Get ZIP in browser'
    $manual.TextAlign = 'MiddleCenter'
    $manual.SetBounds(294,337,126,32)
    $manual.Visible = $false
    $dialog.Controls.Add($manual)
    $close = New-Object Windows.Forms.Button
    $close.Text = 'Cancel'
    $close.SetBounds(428,337,102,32)
    $close.DialogResult = 'Cancel'
    $dialog.Controls.Add($close)
    $dialog.CancelButton = $close

    $state = @{ Plan=$null; Archive=$null; Message='' }
    $notice = {
        param($Message,$Reason)
        $state.Plan = $null
        $status.Text = $Message
        $details.Text = $Reason
        $details.Visible = [bool]$Reason
        $primary.Text = 'Try again'
        $primary.Enabled = $true
    }
    $review = {
        param([string]$Archive)
        Assert-QuickDriveGameClosed
        $state.Plan = Get-QuickDriveInstallPlan -Archive $Archive
        $state.Archive = $Archive
        $status.Text = 'Add-on verified. Review the files below, then choose Install add-on.'
        $details.Text = $state.Plan.Description.Replace("`n", "`r`n")
        $details.Visible = $true
        $manual.Visible = $false
        $primary.Text = 'Install add-on'
        $primary.Enabled = $true
    }
    $prepare = {
        $primary.Enabled = $false
        $details.Visible = $false
        $manual.Visible = $false
        try {
            Assert-QuickDriveGameClosed
            $archive = Find-QdRuntimeArchive
            if ($archive) { & $review $archive; return }
        } catch {
            & $notice 'Setup cannot continue yet. Follow the message below and choose Try again.' $_.Exception.Message
            return
        }

        & $notice 'The included add-on is missing or damaged. Extract the complete Quick Drive ZIP again, or select the matching add-on with Use a ZIP.' ''
        $manual.Visible = $true
    }
    $browse.Add_Click({
        $picker = New-Object Windows.Forms.OpenFileDialog
        try {
            $picker.Title = 'Select the Quick Drive add-on ZIP'
            $picker.Filter = 'ZIP archives (*.zip)|*.zip'
            $picker.FileName = $script:QuickDriveZipName
            if ($picker.ShowDialog($dialog) -ne 'OK') { return }
            & $review $picker.FileName
        } catch {
            & $notice 'This ZIP could not be used. Follow the message below, or choose the original add-on ZIP.' $_.Exception.Message
            $manual.Visible = $true
        } finally { $picker.Dispose() }
    })
    $manual.Add_LinkClicked({
        try { Start-Process $script:QuickDriveZipUri -ErrorAction Stop }
        catch { & $notice 'Could not open your browser. Extract the complete Quick Drive ZIP again, or select an add-on ZIP you already have.' $_.Exception.Message }
    })
    $primary.Add_Click({
        if (!$state.Plan) { & $prepare; return }
        $primary.Enabled = $false
        $browse.Enabled = $false
        $close.Enabled = $false
        $status.Text = 'Installing the add-on...'
        $dialog.Refresh()
        try {
            Install-QuickDrive -Archive $state.Archive -Approval $state.Plan.Id
            $state.Message = 'Setup complete. Pick a stage and car, then choose Start Session.'
            $dialog.DialogResult = 'OK'
        } catch {
            $installation = Get-QuickDriveInstallation
            if ($installation.CanSetup) {
                & $notice 'Could not install the add-on. Follow the message below and choose Try again.' $_.Exception.Message
                $browse.Enabled = $true
            } else {
                $status.Text = 'Setup cannot continue. Close this window and follow the instructions on the main screen.'
                $details.Text = $_.Exception.Message
                $details.Visible = $true
                $close.Text = 'Close'
            }
        } finally { $close.Enabled = $true }
    })
    $dialog.Add_Shown($prepare)
    try {
        [void]$dialog.ShowDialog($Owner)
        return $state.Message
    } finally {
        $dialog.Dispose()
    }
}
