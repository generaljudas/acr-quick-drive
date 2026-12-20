function Show-QDRecoveryWindow {
    param($Owner,$Installation)
    $form=New-Object Windows.Forms.Form
    $form.Icon=$Owner.Icon
    $form.Text='Recovery copies | Quick Drive'
    $form.ClientSize=New-Object Drawing.Size(780,510)
    $form.StartPosition='CenterParent'; $form.FormBorderStyle='FixedDialog'; $form.MaximizeBox=$false
    $form.Font=New-Object Drawing.Font('Segoe UI',10)
    $intro=New-Object Windows.Forms.Label
    $intro.Text='Finish an interrupted change or manage backups from earlier versions. Projects and drafts are kept.'
    $intro.SetBounds(20,18,740,42); $form.Controls.Add($intro)
    $list=New-Object Windows.Forms.ListView
    $list.AccessibleName='Saved stage recovery copies'; $list.SetBounds(20,64,740,238)
    $list.View='Details'; $list.FullRowSelect=$true; $list.MultiSelect=$false; $list.HideSelection=$false
    [void]$list.Columns.Add('Stage',270); [void]$list.Columns.Add('Created',150)
    [void]$list.Columns.Add('Size',90); [void]$list.Columns.Add('Status',205); $form.Controls.Add($list)
    $detail=New-Object Windows.Forms.Label
    $detail.AccessibleName='Recovery copy status'; $detail.SetBounds(20,314,740,130); $form.Controls.Add($detail)
    $restore=New-Object Windows.Forms.Button
    $restore.Text='Restore track...'; $restore.SetBounds(20,456,145,34); $form.Controls.Add($restore)
    $open=New-Object Windows.Forms.Button
    $open.Text='Open folder'; $open.SetBounds(179,456,115,34); $form.Controls.Add($open)
    $delete=New-Object Windows.Forms.Button
    $delete.Text='Delete copy...'; $delete.SetBounds(308,456,125,34); $form.Controls.Add($delete)
    $refreshButton=New-Object Windows.Forms.Button
    $refreshButton.Text='Refresh'; $refreshButton.SetBounds(447,456,100,34); $form.Controls.Add($refreshButton)
    $close=New-Object Windows.Forms.Button
    $close.Text='Close'; $close.SetBounds(660,456,100,34); $close.DialogResult='Cancel'
    $form.Controls.Add($close); $form.CancelButton=$close
    $state=@{Busy=$false}
    $enable={
        $has=$list.SelectedItems.Count -gt 0 -and !$state.Busy
        $restore.Enabled=$has -and $list.SelectedItems[0].Tag.can_restore
        $delete.Enabled=$has -and $list.SelectedItems[0].Tag.can_delete
        $open.Enabled=$has
        $refreshButton.Enabled=!$state.Busy; $close.Enabled=!$state.Busy
        $list.Enabled=!$state.Busy -or $list.OwnerDraw
        $list.TabStop=!$state.Busy
        $form.UseWaitCursor=$state.Busy
    }
    $selection={
        & $enable
        if ($list.SelectedItems.Count -and !$state.Busy) {
            $copy=$list.SelectedItems[0].Tag
            $restore.Text=if ($copy.state -eq 'cleanup') {'Finish uninstall...'} elseif ($copy.state -eq 'applying') {'Recover change...'} else {'Restore track...'}
            $help=if ($copy.can_restore -and $copy.state -eq 'complete') {'Ready to restore this track. The copy remains until you delete it.'} else {$copy.reason}
            $detail.Text="$help`r`n`r`nLocation: $($copy.path)"
        }
    }
    $refresh={
        $state.Busy=$true; & $enable
        try {
            $detail.Text='Checking saved recovery copies...'; $form.Refresh()
            $result=Invoke-QDStageService -Action copies -GameRoot $Installation.GameDirectory
            $list.Items.Clear()
            foreach ($copy in @($result.copies)) {
                $item=New-Object Windows.Forms.ListViewItem([string]$copy.name)
                $when=[DateTimeOffset]::FromUnixTimeSeconds([long]$copy.created_at).ToLocalTime().ToString('g')
                [void]$item.SubItems.Add($when); [void]$item.SubItems.Add((Format-QDStageSize $copy.bytes))
                $status=if ($copy.state -eq 'cleanup') {'Finish uninstall'}
                    elseif ($copy.state -eq 'applying') {'Interrupted - recover'}
                    elseif ($copy.state -eq 'complete' -and $copy.can_restore) {'Ready to restore'}
                    elseif ($copy.state -eq 'complete') {'Restore unavailable'}
                    elseif ($copy.state -in 'restored','rolled_back') {'Stage restored'}
                    elseif ($copy.state -eq 'prepared') {'Unused preview'} else {'Needs review'}
                [void]$item.SubItems.Add($status); $item.Tag=$copy; [void]$list.Items.Add($item)
            }
            $detail.Text=if ($list.Items.Count) {'Select a copy to restore its track, view its folder or delete the copy.'}
                else {'No previous backups or interrupted changes.'}
        } catch {$detail.Text=$_.Exception.Message}
        finally {$state.Busy=$false; & $enable}
    }
    $list.Add_SelectedIndexChanged($selection); $refreshButton.Add_Click($refresh)
    $restore.Add_Click({
        if (!$list.SelectedItems.Count -or $state.Busy) {return}
        $copy=$list.SelectedItems[0].Tag
        if (!$copy.can_restore) {return}
        $mode=if ($copy.state -eq 'cleanup') {'cleanup'} elseif ($copy.state -eq 'applying') {'recover'} else {'restore'}
        $plan=[pscustomobject]@{title=$copy.name;id=$copy.id;destination=$copy.destination;
            remove=$copy.remove;install=$copy.restore;recovery=$(if (!$copy.permanent) {$copy.path})}
        if (!(Confirm-QDStageRemoval -Owner $form -Plan $plan -Mode $mode)) {return}
        $state.Busy=$true; & $enable
        try {
            $action=if ($mode -eq 'cleanup') {'recover'} else {$mode}
            $detail.Text=if ($mode -eq 'cleanup') {'Finishing uninstall...'} else {'Restoring stage files and menu entries...'}
            $form.Refresh()
            [void](Invoke-QDStageService -Action $action -PlanId $copy.id -Approval $copy.id -GameRoot $Installation.GameDirectory)
            & $refresh
            $detail.Text=if ($mode -eq 'cleanup') {"$($copy.name) uninstalled."} else {"$($copy.name) restored."}
        } catch {$detail.Text=$_.Exception.Message}
        finally {$state.Busy=$false; & $enable}
    })
    $open.Add_Click({
        if (!$list.SelectedItems.Count -or $state.Busy) {return}
        try {Start-Process -FilePath explorer.exe -ArgumentList ('"'+$list.SelectedItems[0].Tag.path+'"') | Out-Null}
        catch {$detail.Text=$_.Exception.Message}
    })
    $delete.Add_Click({
        if (!$list.SelectedItems.Count -or $state.Busy) {return}
        $copy=$list.SelectedItems[0].Tag
        if (!$copy.can_delete) {return}
        $message="Delete the $(Format-QDStageSize $copy.bytes) recovery copy for $($copy.name)?`r`n`r`nThis does not change installed tracks, projects or drafts. You will no longer be able to restore from this copy. You can still rebuild from your saved Contour project."
        if ([Windows.Forms.MessageBox]::Show($form,$message,'Delete recovery copy?','YesNo','Question',
            [Windows.Forms.MessageBoxDefaultButton]::Button2) -ne 'Yes') {return}
        $state.Busy=$true; & $enable
        try {
            [void](Invoke-QDStageService -Action delete-copy -PlanId $copy.id -Approval $copy.id -GameRoot $Installation.GameDirectory)
            & $refresh; $detail.Text='Recovery copy deleted. Installed tracks, projects and drafts are unchanged.'
        } catch {$detail.Text=$_.Exception.Message}
        finally {$state.Busy=$false; & $enable}
    })
    $form.Add_FormClosing({param($sender,$eventArgs) if ($state.Busy) {$eventArgs.Cancel=$true}})
    Set-QDTheme $form $Owner.Tag
    try {& $refresh; [void]$form.ShowDialog($Owner)} finally {$form.Dispose()}
}
