function Confirm-QDStageRemoval {
    param($Owner,$Plan,[ValidateSet('uninstall','restore','recover','cleanup')][string]$Mode='uninstall')
    $confirm=New-Object Windows.Forms.Form
    $confirm.Icon=$Owner.Icon
    $verb=if ($Mode -eq 'uninstall') {'Uninstall'} elseif ($Mode -eq 'cleanup') {'Finish uninstall'} elseif ($Mode -eq 'recover') {'Recover'} else {'Restore'}
    $confirm.Text="$verb stage?"
    $confirm.ClientSize=New-Object Drawing.Size(680,490)
    $confirm.StartPosition='CenterParent'; $confirm.FormBorderStyle='FixedDialog'
    $confirm.MaximizeBox=$false; $confirm.Font=New-Object Drawing.Font('Segoe UI',10)
    $summary=New-Object Windows.Forms.Label
    $summary.SetBounds(20,18,640,105)
    $summary.Text="Uninstall $($Plan.title)?`r`n`r`nPermanently removes $(Format-QDStageSize $Plan.bytes_removed) and updates the stage menu. No backup will be created. Your Contour projects and drafts are kept."
    if ($Mode -eq 'cleanup') {
        $summary.Text="Finish uninstalling $($Plan.title)?`r`n`r`nThe stage has already been removed from the menu. Delete any remaining temporary files. Your projects and drafts are kept."
    } elseif ($Mode -ne 'uninstall') {
        $summary.Text="$verb $($Plan.title)?`r`n`r`nRestores the track files and its previous menu and launcher entries. Projects and drafts are kept. Close ACR first. Restore is blocked if later stage changes would be overwritten."
    }
    $confirm.Controls.Add($summary)
    $details=New-Object Windows.Forms.TextBox
    $details.AccessibleName='Exact stage removal plan'
    $details.SetBounds(20,132,640,290); $details.Multiline=$true; $details.ReadOnly=$true
    $details.ScrollBars='Both'; $details.WordWrap=$false
    $details.Text="Game mods folder: $($Plan.destination)`r`n`r`nRemove:`r`n$($Plan.remove -join "`r`n")`r`n`r`nInstall:`r`n$($Plan.install -join "`r`n")`r`nPlan: $($Plan.id)"
    if ($Plan.recovery) { $details.Text+="`r`nRecovery copy: $($Plan.recovery)" }
    $confirm.Controls.Add($details)
    $keep=New-Object Windows.Forms.Button
    $keep.Text=if ($Mode -eq 'uninstall') {'Keep stage'} else {'Cancel'}
    $keep.SetBounds(386,438,130,34); $keep.DialogResult='Cancel'
    $confirm.Controls.Add($keep); $confirm.CancelButton=$keep; $confirm.AcceptButton=$keep
    $yes=New-Object Windows.Forms.Button
    $yes.Text=$verb; $yes.SetBounds(530,438,130,34); $yes.DialogResult='OK'
    $confirm.Controls.Add($yes)
    Set-QDTheme $confirm $Owner.Tag
    try {return ($confirm.ShowDialog($Owner) -eq 'OK')} finally {$confirm.Dispose()}
}

function New-QDInstalledStagesScan($Installation, [bool]$MergeMenu=$false) {
    $settings = [System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
    $settings.ExecutionPolicy = Get-ExecutionPolicy
    $worker = [PowerShell]::Create($settings)
    try {
        [void]$worker.AddScript({
            param($AppDirectory, $GameDirectory, $Build, $Bridge, $MergeMenu)
            $ErrorActionPreference = 'Stop'
            foreach ($moduleName in 'Catalog.ps1','Stages.ps1') {
                if ('QuickDriveScripts' -as [type]) { . ([QuickDriveScripts]::Load($moduleName)) }
                else { . (Join-Path $AppDirectory $moduleName) }
            }
            if ($MergeMenu) {
                foreach ($moduleName in 'Game.ps1','MenuMerge.ps1') {
                    if ('QuickDriveScripts' -as [type]) { . ([QuickDriveScripts]::Load($moduleName)) }
                    else { . (Join-Path $AppDirectory $moduleName) }
                }
                $merge=Invoke-QDMenuMerge -GameRoot $GameDirectory -Build $Build
            }
            $result=Get-QuickDriveInstalledStages -GameRoot $GameDirectory -Build $Build -Bridge $Bridge
            if ($MergeMenu) { $result | Add-Member -NotePropertyName MenuNotice -NotePropertyValue $merge.Detail }
            $result
        }).AddArgument($PSScriptRoot).AddArgument($Installation.GameDirectory).AddArgument($Installation.Build).AddArgument($Installation.Bridge).AddArgument($MergeMenu)
        return [pscustomobject]@{Worker=$worker; Read=$worker.BeginInvoke()}
    } catch { $worker.Dispose(); throw }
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
    $intro=New-Object Windows.Forms.Label
    $intro.Text='The menu updates automatically when you return to the picker. Close ACR, Contour and ACR Launcher first. Use Merge menu to retry.'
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
    $darkLoading=$Owner.Tag -and ![Windows.Forms.SystemInformation]::HighContrast
    if ($darkLoading) {
        # The themed Windows marquee always uses the system's light track.
        $progress=New-Object Windows.Forms.Panel
        $progress.AccessibleRole='ProgressBar'
        $progress.BackColor=[Drawing.ColorTranslator]::FromHtml('#364657')
        $segment=New-Object Windows.Forms.Panel
        $segment.BackColor=[Drawing.ColorTranslator]::FromHtml('#8DCCFF')
        $segment.SetBounds(0,0,60,12)
        $progress.Controls.Add($segment)
    } else {
        $progress=New-Object Windows.Forms.ProgressBar
        $progress.Style='Marquee'; $progress.MarqueeAnimationSpeed=30
    }
    $progress.AccessibleName='Loading installed stages'
    $progress.SetBounds(20,352,300,12)
    $dialog.Controls.Add($progress); $progress.BringToFront()
    $addWorkspace=New-Object Windows.Forms.LinkLabel
    $addWorkspace.Text='Add Contour workspace...'; $addWorkspace.SetBounds(20,382,300,24)
    $dialog.Controls.Add($addWorkspace)
    $uninstall=New-Object Windows.Forms.Button
    $uninstall.Text='Uninstall...'; $uninstall.SetBounds(20,416,135,34)
    $uninstall.Enabled=$false; $dialog.Controls.Add($uninstall)
    $refreshButton=New-Object Windows.Forms.Button
    $refreshButton.Text='Refresh'; $refreshButton.SetBounds(169,416,100,34); $dialog.Controls.Add($refreshButton)
    $recover=New-Object Windows.Forms.Button
    $recover.Text='Previous backups...'; $recover.Visible=$false; $recover.SetBounds(283,416,155,34)
    $dialog.Controls.Add($recover)
    $mergeButton=New-Object Windows.Forms.Button
    $mergeButton.Text='Merge menu'; $mergeButton.SetBounds(452,416,134,34)
    $dialog.Controls.Add($mergeButton)
    $close=New-Object Windows.Forms.Button
    $close.Text='Close'; $close.SetBounds(600,416,100,34); $close.DialogResult='Cancel'
    $dialog.Controls.Add($close); $dialog.CancelButton=$close
    $timer=New-Object Windows.Forms.Timer
    $timer.Interval=if ($darkLoading) {32} else {100}
    $state=@{Busy=$false;Pending=@();ServiceMissing=$false;Scan=$null;Stop=$null;Notice='';Merging=$false}
    $selection={
        $uninstall.Enabled=$false
        if ($list.SelectedItems.Count -and !$state.Busy) {
            $row=$list.SelectedItems[0].Tag
            $uninstall.Enabled=$row.CanUninstall -and !$state.Pending.Count
            $detail.Text=if ($row.CanUninstall) {
                'Uninstall permanently removes this stage without a backup. You can rebuild it from your saved Contour project.'
            } else {$row.Reason}
        }
    }
    $busy={param([bool]$Value)
        $Value=$Value -or $null -ne $state.Scan
        $state.Busy=$Value
        # A disabled native list paints its body with the light system color.
        # Keep dark rows readable. Busy guards lock actions, including during DoEvents.
        $list.Enabled=!$Value -or $darkLoading
        $list.TabStop=!$Value
        $refreshButton.Enabled=!$Value
        $close.Enabled=!$Value -or ($null -ne $state.Scan -and !$state.Merging)
        $mergeButton.Enabled=!$Value -and !$state.Pending.Count -and $Installation.Build -ceq '26756580'
        $recover.Enabled=!$Value -and !$state.ServiceMissing
        if ($darkLoading) {
            $addWorkspace.Links[0].Enabled=$recover.Enabled
            $addWorkspace.TabStop=$recover.Enabled
        } else { $addWorkspace.Enabled=$recover.Enabled }
        $dialog.UseWaitCursor=$Value -and !$state.Scan
        $uninstall.Enabled=(!$Value -and $list.SelectedItems.Count -and
            $list.SelectedItems[0].Tag.CanUninstall -and !$state.Pending.Count)
    }
    $refresh={param([string]$Notice,[bool]$MergeMenu=$false)
        if ($state.Scan) { return }
        $state.Notice=$Notice
        $state.Merging=$MergeMenu
        $detail.Text=if ($MergeMenu) {'Merging the shared menu and refreshing stages...'} else {'Loading installed stages...'}
        $detail.Height=$progress.Top-$detail.Top
        if ($darkLoading) { $segment.Left=0 }
        $progress.Visible=$true
        if (!$MergeMenu) { $list.Items.Clear() }
        & $busy $true
        try {
            $state.Scan=New-QDInstalledStagesScan $Installation $MergeMenu
            & $busy $true
            $timer.Start()
        } catch {
            $state.Merging=$false
            $detail.Text=$_.Exception.GetBaseException().Message
            $progress.Visible=$false
            $detail.Height=$addWorkspace.Top-$detail.Top-4
            & $busy $false
        }
    }
    $timer.Add_Tick({
        if ($darkLoading) {
            $segment.Left+=4
            if ($segment.Left -ge $progress.ClientSize.Width) { $segment.Left=-$segment.Width }
        }
        if (!$state.Scan.Read.IsCompleted -or ($state.Stop -and !$state.Stop.IsCompleted)) { return }
        $timer.Stop()
        try {
            if ($state.Stop) {
                $state.Scan.Worker.EndStop($state.Stop)
                return
            }
            $result=$state.Scan.Worker.EndInvoke($state.Scan.Read)[0]
            $list.Items.Clear()
            foreach ($row in $result.Stages) {
                $item=New-Object Windows.Forms.ListViewItem([string]$row.Name)
                [void]$item.SubItems.Add($(if ($row.Bytes) {Format-QDStageSize $row.Bytes} else {'Unknown'}))
                [void]$item.SubItems.Add($(if ($row.CanUninstall) {'Available'} else {'Protected'}))
                $item.Tag=$row; [void]$list.Items.Add($item)
            }
            $state.Pending=@($result.Pending)
            $state.ServiceMissing=$result.ServiceMissing
            $recover.Text=if ($state.Pending.Count) {'Recover change...'} else {'Previous backups...'}
            $recover.Visible=$state.Pending.Count -gt 0 -or $result.HasBackups
            $detail.Text=if ($state.Pending.Count) {'An interrupted change needs recovery before another uninstall.'}
                elseif ($state.Merging) {$result.MenuNotice + ' Close this window to refresh the stage picker.'}
                elseif ($result.ServiceError) {$result.ServiceError}
                elseif ($state.Notice) {$state.Notice}
                elseif (!$list.Items.Count) {'No custom stages found. Stock tracks are part of ACR and cannot be uninstalled here.'}
                else {'Select a stage to review removal. Stock tracks are protected.'}
        } catch {$detail.Text=$_.Exception.GetBaseException().Message}
        finally {
            $state.Scan.Worker.Dispose()
            $state.Scan=$null
            $state.Merging=$false
            $progress.Visible=$false
            $detail.Height=$addWorkspace.Top-$detail.Top-4
            & $busy $false
            if ($state.Stop) { $dialog.Close() }
        }
    })
    $list.Add_SelectedIndexChanged($selection)
    $refreshButton.Add_Click({ & $refresh })
    $mergeButton.Add_Click({
        if (!$state.Busy -and !$state.Pending.Count) { & $refresh '' $true }
    })
    $uninstall.Add_Click({
        if (!$list.SelectedItems.Count -or $state.Busy) {return}
        $row=$list.SelectedItems[0].Tag
        $applying=$false
        if (!$row.CanUninstall) {return}
        & $busy $true
        try {
            $detail.Text='Checking stage files and preparing the menu...'; $dialog.Refresh()
            $plan=Invoke-QDStageService -Action plan -Stage $row.Id -GameRoot $Installation.GameDirectory
            if (Confirm-QDStageRemoval -Owner $dialog -Plan $plan) {
                $applying=$true
                $detail.Text='Uninstalling stage...'; $dialog.Refresh()
                $result=Invoke-QDStageService -Action apply -PlanId $plan.id -Approval $plan.id -GameRoot $Installation.GameDirectory
                & $refresh "$($result.title) uninstalled. Your projects and drafts are kept."
            } else {
                [void](Invoke-QDStageService -Action discard -PlanId $plan.id -GameRoot $Installation.GameDirectory)
                $detail.Text='Uninstall cancelled. The stage is still installed.'
            }
        } catch {
            if ($applying) { & $refresh $_.Exception.Message }
            else { $detail.Text=$_.Exception.Message }
        } finally {& $busy $false}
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
            & $refresh "Found $(@($result.registered).Count) verified installed Contour tracks. $(@($result.skipped).Count) older or invalid records were skipped."
        } catch {$detail.Text=$_.Exception.Message}
        finally {$choose.Dispose(); & $busy $false}
    })
    $dialog.Add_FormClosing({
        param($sender,$eventArgs)
        if (!$state.Busy) { return }
        $eventArgs.Cancel=$true
        if ($state.Scan -and !$state.Merging -and !$state.Stop) {
            $detail.Text='Closing installed stages...'
            $close.Enabled=$false
            $state.Stop=$state.Scan.Worker.BeginStop($null,$null)
        }
    })
    $dialog.Add_Shown({
        if ($darkLoading) { $list.Columns[2].Width=-2 }
        & $refresh
    })
    Set-QDTheme $dialog $Owner.Tag
    try { [void]$dialog.ShowDialog($Owner) } finally {
        $timer.Dispose()
        if ($state.Scan) { $state.Scan.Worker.Dispose() }
        $dialog.Dispose()
    }
}
