function Confirm-QDStageRemoval {
    param($Owner,$Plan,[ValidateSet('uninstall','restore','recover')][string]$Mode='uninstall')
    $confirm=New-Object Windows.Forms.Form
    $confirm.Icon=$Owner.Icon
    $verb=if ($Mode -eq 'uninstall') {'Uninstall'} elseif ($Mode -eq 'recover') {'Recover'} else {'Restore'}
    $confirm.Text="$verb stage?"
    $confirm.ClientSize=New-Object Drawing.Size(680,490)
    $confirm.StartPosition='CenterParent'; $confirm.FormBorderStyle='FixedDialog'
    $confirm.MaximizeBox=$false; $confirm.Font=New-Object Drawing.Font('Segoe UI',10)
    $confirm.BackColor=[Drawing.Color]::White
    $summary=New-Object Windows.Forms.Label
    $summary.SetBounds(20,18,640,105)
    $summary.Text="Uninstall $($Plan.title)?`r`n`r`nRemoves $(Format-QDStageSize $Plan.bytes_removed) from the game and updates the ACR menu and launcher list. Your Contour projects and drafts are kept. Other tracks keep their menu entries."
    if ($Mode -ne 'uninstall') {
        $summary.Text="$verb $($Plan.title)?`r`n`r`nRestores the track files and its previous menu and launcher entries. Projects and drafts are kept. Close ACR first. Restore is blocked if later stage changes would be overwritten."
    }
    $confirm.Controls.Add($summary)
    $details=New-Object Windows.Forms.TextBox
    $details.AccessibleName='Exact stage removal plan'
    $details.SetBounds(20,132,640,290); $details.Multiline=$true; $details.ReadOnly=$true
    $details.ScrollBars='Both'; $details.WordWrap=$false
    $details.Text="Game mods folder: $($Plan.destination)`r`n`r`nRemove:`r`n$($Plan.remove -join "`r`n")`r`n`r`nInstall:`r`n$($Plan.install -join "`r`n")`r`n`r`nRecovery copy: $($Plan.recovery)`r`nPlan: $($Plan.id)"
    $confirm.Controls.Add($details)
    $keep=New-Object Windows.Forms.Button
    $keep.Text=if ($Mode -eq 'uninstall') {'Keep stage'} else {'Cancel'}
    $keep.SetBounds(386,438,130,34); $keep.DialogResult='Cancel'
    $confirm.Controls.Add($keep); $confirm.CancelButton=$keep; $confirm.AcceptButton=$keep
    $yes=New-Object Windows.Forms.Button
    $yes.Text=$verb; $yes.SetBounds(530,438,130,34); $yes.DialogResult='OK'
    $confirm.Controls.Add($yes)
    try {return ($confirm.ShowDialog($Owner) -eq 'OK')} finally {$confirm.Dispose()}
}

function Show-QDStagesWindow {
    param($Owner,$Installation)
    $dialog=New-Object Windows.Forms.Form
    $dialog.Icon=$Owner.Icon
    $dialog.Text='Installed stages | Quick Drive'
    $dialog.ClientSize=New-Object Drawing.Size(720,470)
    $dialog.StartPosition='CenterParent'
    $dialog.FormBorderStyle='FixedDialog'; $dialog.MaximizeBox=$false
    $dialog.Font=New-Object Drawing.Font('Segoe UI',10)
    $dialog.BackColor=[Drawing.Color]::White
    $intro=New-Object Windows.Forms.Label
    $intro.Text='View installed custom tracks. The optional Contour service can remove and restore tracks it manages.'
    $intro.SetBounds(20,18,680,42); $dialog.Controls.Add($intro)
    $list=New-Object Windows.Forms.ListView
    $list.AccessibleName='Installed custom stages'
    $list.SetBounds(20,64,680,238); $list.View='Details'
    $list.FullRowSelect=$true; $list.MultiSelect=$false; $list.HideSelection=$false
    [void]$list.Columns.Add('Stage',360); [void]$list.Columns.Add('Installed size',110)
    [void]$list.Columns.Add('Removal',185); $dialog.Controls.Add($list)
    $detail=New-Object Windows.Forms.Label
    $detail.AccessibleName='Stage management status'
    $detail.SetBounds(20,314,680,64); $dialog.Controls.Add($detail)
    $addWorkspace=New-Object Windows.Forms.LinkLabel
    $addWorkspace.Text='Add Contour workspace...'; $addWorkspace.SetBounds(20,382,300,24)
    $dialog.Controls.Add($addWorkspace)
    $uninstall=New-Object Windows.Forms.Button
    $uninstall.Text='Uninstall...'; $uninstall.SetBounds(20,416,135,34)
    $uninstall.Enabled=$false; $dialog.Controls.Add($uninstall)
    $refreshButton=New-Object Windows.Forms.Button
    $refreshButton.Text='Refresh'; $refreshButton.SetBounds(169,416,100,34); $dialog.Controls.Add($refreshButton)
    $recover=New-Object Windows.Forms.Button
    $recover.Text='Recovery copies...'; $recover.SetBounds(283,416,263,34)
    $dialog.Controls.Add($recover)
    $close=New-Object Windows.Forms.Button
    $close.Text='Close'; $close.SetBounds(600,416,100,34); $close.DialogResult='Cancel'
    $dialog.Controls.Add($close); $dialog.CancelButton=$close
    $state=@{Busy=$false;Pending=@();ServiceMissing=$false}
    $selection={
        $uninstall.Enabled=$false
        if ($list.SelectedItems.Count -and !$state.Busy) {
            $row=$list.SelectedItems[0].Tag
            $uninstall.Enabled=$row.CanUninstall -and !$state.Pending.Count
            $detail.Text=if ($row.CanUninstall) {
                'Uninstall removes this track from ACR and the launcher. You can build and install it again from its saved Contour project.'
            } else {$row.Reason}
        }
    }
    $busy={param([bool]$Value)
        $state.Busy=$Value
        $list.Enabled=!$Value; $refreshButton.Enabled=!$Value; $close.Enabled=!$Value
        $recover.Enabled=!$Value -and !$state.ServiceMissing
        $addWorkspace.Enabled=$recover.Enabled
        $dialog.UseWaitCursor=$Value
        $uninstall.Enabled=(!$Value -and $list.SelectedItems.Count -and
            $list.SelectedItems[0].Tag.CanUninstall -and !$state.Pending.Count)
    }
    $refresh={
        & $busy $true
        try {
            $detail.Text='Checking installed stages...'; $dialog.Refresh()
            $result=Get-QuickDriveInstalledStages -GameRoot $Installation.GameDirectory -Build $Installation.Build -Bridge $Installation.Bridge
            $list.Items.Clear()
            foreach ($row in $result.Stages) {
                $item=New-Object Windows.Forms.ListViewItem([string]$row.Name)
                [void]$item.SubItems.Add($(if ($row.Bytes) {Format-QDStageSize $row.Bytes} else {'Unknown'}))
                [void]$item.SubItems.Add($(if ($row.CanUninstall) {'Available'} else {'Protected'}))
                $item.Tag=$row; [void]$list.Items.Add($item)
            }
            $state.Pending=@($result.Pending)
            $state.ServiceMissing=$result.ServiceMissing
            $recover.Text=if ($state.Pending.Count) {'Recovery copies (interrupted)...'} else {'Recovery copies...'}
            $detail.Text=if ($state.Pending.Count) {'An interrupted change needs recovery before another uninstall.'}
                elseif ($result.ServiceError) {$result.ServiceError}
                elseif (!$list.Items.Count) {'No custom stages found. Stock tracks are part of ACR and cannot be uninstalled here.'}
                else {'Select a stage to review removal. Stock tracks are protected.'}
        } catch {$detail.Text=$_.Exception.Message}
        finally {& $busy $false}
    }
    $list.Add_SelectedIndexChanged($selection)
    $refreshButton.Add_Click($refresh)
    $uninstall.Add_Click({
        if (!$list.SelectedItems.Count -or $state.Busy) {return}
        $row=$list.SelectedItems[0].Tag
        if (!$row.CanUninstall) {return}
        & $busy $true
        try {
            $detail.Text='Preparing removal and a recovery copy...'; $dialog.Refresh()
            $plan=Invoke-QDStageService -Action plan -Stage $row.Id -GameRoot $Installation.GameDirectory
            if (Confirm-QDStageRemoval -Owner $dialog -Plan $plan) {
                $detail.Text='Uninstalling stage...'; $dialog.Refresh()
                $result=Invoke-QDStageService -Action apply -PlanId $plan.id -Approval $plan.id -GameRoot $Installation.GameDirectory
                & $refresh
                $detail.Text="$($result.title) uninstalled. Your projects and drafts are kept."
            } else {
                [void](Invoke-QDStageService -Action discard -PlanId $plan.id -GameRoot $Installation.GameDirectory)
                $detail.Text='Uninstall cancelled. The stage is still installed.'
            }
        } catch {$detail.Text=$_.Exception.Message}
        finally {& $busy $false}
    })
    $recover.Add_Click({
        if ($state.Busy) {return}
        try {
            Show-QDRecoveryWindow -Owner $dialog -Installation $Installation
            & $refresh
        } catch {$detail.Text=$_.Exception.Message}
    })
    $addWorkspace.Add_LinkClicked({
        if ($state.Busy) {return}
        $choose=New-Object Windows.Forms.FolderBrowserDialog
        $choose.Description='Select the Contour workspace containing builds and engine-state folders.'
        $choose.ShowNewFolderButton=$false
        try {
            if ($choose.ShowDialog($dialog) -ne 'OK') {return}
            & $busy $true
            $result=Invoke-QDStageService -Action register-workspace -Workspace $choose.SelectedPath -GameRoot $Installation.GameDirectory
            & $refresh
            $detail.Text="Found $(@($result.registered).Count) verified installed Contour tracks. $(@($result.skipped).Count) older or invalid records were skipped."
        } catch {$detail.Text=$_.Exception.Message}
        finally {$choose.Dispose(); & $busy $false}
    })
    $dialog.Add_FormClosing({param($sender,$eventArgs) if ($state.Busy) {$eventArgs.Cancel=$true}})
    try {& $refresh; [void]$dialog.ShowDialog($Owner)} finally {$dialog.Dispose()}
}
