function Get-QDDarkMode {
    try {
        $path = Join-Path (Get-QuickDriveDataPath) 'theme.txt'
        return [IO.File]::Exists($path) -and [IO.File]::ReadAllText($path).Trim() -ceq 'dark'
    } catch { return $false }
}

function Save-QDDarkMode([bool]$Dark) {
    try {
        $folder = Get-QuickDriveDataPath
        [void][IO.Directory]::CreateDirectory($folder)
        $choice = if ($Dark) { 'dark' } else { 'light' }
        [IO.File]::WriteAllText((Join-Path $folder 'theme.txt'), $choice)
    } catch {
        # Keep the current appearance even if this profile is read-only.
        Write-Warning 'Quick Drive could not save the theme for next time.'
    }
}

function Draw-QDSelection($Box, $EventArgs) {
    $selected = ($EventArgs.State -band [Windows.Forms.DrawItemState]::Selected) -and $Box.Enabled
    $fill = if ($selected) { [Drawing.ColorTranslator]::FromHtml('#205883') } else { $Box.BackColor }
    $ink = if ($Box.Enabled) { $Box.ForeColor } else { [Drawing.ColorTranslator]::FromHtml('#A6B1BD') }
    $brush = [Drawing.SolidBrush]::new($fill)
    try { $EventArgs.Graphics.FillRectangle($brush, $EventArgs.Bounds) }
    finally { $brush.Dispose() }
    if ($EventArgs.Index -ge 0) {
        [Windows.Forms.TextRenderer]::DrawText($EventArgs.Graphics, [string]$Box.Items[$EventArgs.Index],
            $Box.Font, $EventArgs.Bounds, $ink, 'Left,VerticalCenter,SingleLine,EndEllipsis,NoPrefix')
    }
    $EventArgs.DrawFocusRectangle()
}

function Draw-QDHeader($List, $EventArgs) {
    $bounds = $EventArgs.Bounds
    $brush = [Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#364657'))
    try { $EventArgs.Graphics.FillRectangle($brush, $bounds) }
    finally { $brush.Dispose() }
    $bounds.Inflate(-3, 0)
    [Windows.Forms.TextRenderer]::DrawText($EventArgs.Graphics, $EventArgs.Header.Text,
        $List.Font, $bounds, $List.ForeColor, 'Left,VerticalCenter,SingleLine,EndEllipsis,NoPrefix')
}

function Draw-QDStageCell($List, $EventArgs) {
    if (!$EventArgs.Item.Selected) { $EventArgs.DrawDefault=$true; return }
    $bounds=$EventArgs.Bounds
    $brush=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#205883'))
    try { $EventArgs.Graphics.FillRectangle($brush,$bounds) }
    finally { $brush.Dispose() }
    $bounds.Inflate(-3,0)
    [Windows.Forms.TextRenderer]::DrawText($EventArgs.Graphics,$EventArgs.SubItem.Text,
        $List.Font,$bounds,$List.ForeColor,'Left,VerticalCenter,SingleLine,EndEllipsis,NoPrefix')
}

function Draw-QDDisabledButton($Button, $EventArgs) {
    # WinForms paints disabled flat button text almost black regardless of ForeColor.
    if (!$Button.Enabled -and $Button.FlatStyle -eq 'Flat') {
        $bounds = $Button.ClientRectangle
        $bounds.Inflate(-2,-2)
        [Windows.Forms.TextRenderer]::DrawText($EventArgs.Graphics, $Button.Text, $Button.Font,
            $bounds, [Drawing.ColorTranslator]::FromHtml('#A6B1BD'), $Button.BackColor,
            'HorizontalCenter,VerticalCenter,SingleLine,NoPrefix')
    }
}

function Set-QDTheme($Window, [bool]$Dark) {
    # Child dialogs inherit the active choice, even when it could not be saved.
    $firstUse = $null -eq $Window.Tag
    $Window.Tag = $Dark
    if ([Windows.Forms.SystemInformation]::HighContrast) { return }

    $background = [Drawing.ColorTranslator]::FromHtml('#171B21')
    $foreground = [Drawing.ColorTranslator]::FromHtml('#E2E8EF')
    $surface = [Drawing.ColorTranslator]::FromHtml('#2B3440')
    $link = [Drawing.ColorTranslator]::FromHtml('#8DCCFF')
    $empty = [Drawing.Color]::Empty
    $Window.BackColor = if ($Dark) { $background } else { [Drawing.Color]::White }
    $Window.ForeColor = if ($Dark) { $foreground } else { [Drawing.SystemColors]::ControlText }
    foreach ($item in $Window.Controls) {
        if ($item -is [Windows.Forms.LinkLabel]) {
            $item.LinkColor = if ($Dark) { $link } else { $empty }
            $item.ActiveLinkColor = if ($Dark) { $foreground } else { $empty }
            $item.VisitedLinkColor = if ($Dark) { $link } else { $empty }
            $item.DisabledLinkColor = if ($Dark) { [Drawing.Color]::DarkGray } else { $empty }
        } elseif ($item -is [Windows.Forms.ComboBox] -or $item -is [Windows.Forms.TextBox] -or
                  $item -is [Windows.Forms.ListView]) {
            $item.BackColor = if ($Dark) { $surface } else { $empty }
            $item.ForeColor = if ($Dark) { $foreground } else { $empty }
            if ($item -is [Windows.Forms.ListView]) {
                if ($firstUse) {
                    $item.Add_DrawColumnHeader(${function:Draw-QDHeader})
                    $item.Add_DrawItem({ param($sender,$e) $e.DrawDefault = !$e.Item.Selected })
                    $item.Add_DrawSubItem(${function:Draw-QDStageCell})
                }
                $item.OwnerDraw = $Dark
            } elseif ($item -is [Windows.Forms.ComboBox]) {
                $item.DarkMode = $Dark
            }
        } elseif ($item -is [Windows.Forms.Button]) {
            if ($firstUse) { $item.Add_Paint(${function:Draw-QDDisabledButton}) }
            $item.FlatStyle = if ($Dark) { 'Flat' } else { 'Standard' }
            $item.BackColor = if (!$Dark) { $empty }
                elseif ($item -eq $Window.AcceptButton) { [Drawing.ColorTranslator]::FromHtml('#205883') }
                else { $surface }
            $item.FlatAppearance.BorderColor = if ($Dark) { [Drawing.ColorTranslator]::FromHtml('#6385A3') } else { $empty }
            $item.UseVisualStyleBackColor = !$Dark
        } elseif ($item.AccessibleName -eq 'Session status') {
            $item.ForeColor = if ($Dark) { [Drawing.ColorTranslator]::FromHtml('#B3C1D0') } else { [Drawing.Color]::FromArgb(65,71,78) }
        }
    }
    if ('QuickDriveTheme' -as [type]) { [QuickDriveTheme]::SetTitleBar($Window, $Dark) }
}
