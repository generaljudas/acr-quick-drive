# No installed game writes: synthetic catalogs, service manifests and mocked calls.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../app/Catalog.ps1')
. (Join-Path $PSScriptRoot '../app/Stages.ps1')
function Assert-StageTest([bool]$Condition,[string]$Message) {if (!$Condition) {throw $Message}}
function Assert-StageThrows([scriptblock]$Call,[string]$Message) {
    $threw=$false; try {& $Call | Out-Null} catch {$threw=$true}
    Assert-StageTest $threw $Message
}
$fixture=Join-Path ([IO.Path]::GetTempPath()) ('QuickDriveStages-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($fixture)
try {
    try {
        Get-QDStageProvider -Root $fixture -DataPath $fixture | Out-Null
        throw 'A clean launcher found an unexpected service.'
    } catch [IO.FileNotFoundException] {
        Assert-StageTest ($_.Exception.Message -like '*Stage Manager is missing*') 'Missing-service guidance was unclear.'
    }
    $provider=Join-Path $fixture 'providers/contour'
    [void][IO.Directory]::CreateDirectory((Join-Path $provider 'runtime/python'))
    [IO.File]::WriteAllText((Join-Path $provider 'stage_management.py'),'# fixture')
    [IO.File]::WriteAllText((Join-Path $provider 'runtime/python/python.exe'),'not executable')
    $files=@{}
    foreach ($rel in @('stage_management.py','runtime/python/python.exe')) {$files[$rel]=(Get-FileHash (Join-Path $provider $rel)).Hash.ToLowerInvariant()}
    $manifest=@{format='acr-stage-manager-package/1';provider=@{id='contour-lidar';protocol='contour-stage-management/1';python='runtime/python/python.exe';script='stage_management.py'};files=$files}
    $manifestPath=Join-Path $provider 'SERVICE-MANIFEST.json'
    [IO.File]::WriteAllText($manifestPath,($manifest|ConvertTo-Json -Depth 5))
    $valid=Get-QDStageProvider -Root $fixture
    Assert-StageTest ($valid.Root -eq $provider) 'Bundled service not resolved.'
    [IO.File]::WriteAllText((Join-Path $provider 'stage_management.py'),'changed')
    Assert-StageThrows {Get-QDStageProvider -Root $fixture} 'Changed service executed after first validation.'
    [IO.File]::WriteAllText((Join-Path $provider 'stage_management.py'),'# fixture')
    $manifest.files['../outside.py']='0'*64
    [IO.File]::WriteAllText($manifestPath,($manifest|ConvertTo-Json -Depth 5))
    Assert-StageThrows {Get-QDStageProvider -Root $fixture} 'Escaping service path accepted.'
    $manifest.files.Remove('../outside.py')
    [IO.File]::WriteAllText($manifestPath,($manifest|ConvertTo-Json -Depth 5))
    $mods=Join-Path $fixture 'acr/Content/Paks/~mods'
    $group=Join-Path $mods 'Stages/Other author'
    [void][IO.Directory]::CreateDirectory($group)
    $user=Join-Path $fixture 'user'
    [void][IO.Directory]::CreateDirectory((Join-Path $user 'catalogs'))
    [IO.File]::WriteAllText((Join-Path $group 'fixture.utoc'),'menu')
    [IO.File]::WriteAllText((Join-Path $group 'fixture.ucas'),'data')
    $descriptor=@{schema=1;build='26756580';provider='fixture.utoc';sha256=(Get-FileHash (Join-Path $group 'fixture.utoc')).Hash;
        stages=@(@{id='UnmanagedFullForward';world='Unmanaged';name='Original mod';region='Test'},
            @{id='ContourLidar111111111111FullForward';world='ContourLidar111111111111';name='One';region='Test'})}
    [IO.File]::WriteAllText((Join-Path $user 'catalogs/fixture.json'),($descriptor|ConvertTo-Json -Depth 6))
    function Invoke-QDStageService {
        @{stages=@(@{id='lidar-111111111111';world='ContourLidar111111111111';name='One';bytes=500;can_uninstall=$true;reason='';build='26756580';destination=$mods},
            @{id='lidar-222222222222';world='ContourLidar222222222222';name='Different game';bytes=500;can_uninstall=$true;reason='';build='other';destination=$mods});pending=@()}
    }
    $result=Get-QuickDriveInstalledStages -GameRoot $fixture -Build '26756580' -DataPath $user
    Assert-StageTest ($result.Stages.Count -eq 2) 'Stock, duplicate or wrong-game stage shown.'
    Assert-StageTest (($result.Stages|Where-Object World -eq 'ContourLidar111111111111').CanUninstall) 'Managed stage removal unavailable.'
    Assert-StageTest (!(($result.Stages|Where-Object World -eq 'Unmanaged').CanUninstall)) 'Unmanaged track is removable.'
    function Invoke-QDStageService {throw 'Fixture service unavailable'}
    $result=Get-QuickDriveInstalledStages -GameRoot $fixture -Build '26756580' -DataPath $user
    Assert-StageTest (@($result.Stages|Where-Object CanUninstall).Count -eq 0) 'Unavailable service leaves an active removal.'
    Assert-StageTest ($result.ServiceError -eq 'Fixture service unavailable') 'Service failure hidden.'
    function Invoke-QDStageService {throw [IO.FileNotFoundException]::new('Optional service is absent')}
    $result=Get-QuickDriveInstalledStages -GameRoot $fixture -Build '26756580' -DataPath $user
    Assert-StageTest ($result.ServiceMissing -and $result.Stages.Count -eq 2) 'Optional service loss hid installed stages.'
    . (Join-Path $PSScriptRoot '../app/Stages.ps1')
    try {
        Invoke-QDStageService -Action plan -Stage 'lidar-111111111111' -Provider $valid
        throw 'Legacy provider was allowed to create a backup.'
    } catch {
        Assert-StageTest ($_.Exception.Message -like '*preview.8*') 'Missing legacy service upgrade guidance.'
    }
    Assert-StageThrows {Invoke-QDStageService -Action plan -Stage 'stock' -Provider $valid} 'Stock identity accepted.'
    Assert-StageThrows {Invoke-QDStageService -Action apply -PlanId ('a'*24) -Approval ('b'*24) -Provider $valid} 'Mismatched approval accepted.'
    # Exercise the modal window with a slow catalog, a failed refresh and a close during retry.
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [Windows.Forms.Application]::EnableVisualStyles()
    Copy-Item (Join-Path $PSScriptRoot '../app/StagesWindow.ps1') $fixture
    [IO.File]::WriteAllText((Join-Path $fixture 'Catalog.ps1'), '')
    [IO.File]::WriteAllText((Join-Path $fixture 'Game.ps1'), '')
    [IO.File]::WriteAllText((Join-Path $fixture 'MenuMerge.ps1'), @'
function Invoke-QDMenuMerge($GameRoot,$Build) {
    if ($Build -ne '26756580') {throw 'Missing build'}
    Start-Sleep -Milliseconds 300
    [pscustomobject]@{Detail='Fixture menu merged.'}
}
'@)
    [IO.File]::WriteAllText((Join-Path $fixture 'Stages.ps1'), @'
function Get-QuickDriveInstalledStages($GameRoot,$Build,$Bridge) {
    if (Test-Path (Join-Path $GameRoot 'fail')) { throw 'Fixture scan failed' }
    while (!(Test-Path (Join-Path $GameRoot 'release'))) { Start-Sleep -Milliseconds 40 }
    $extra=@(foreach ($n in 3..18) {
        [pscustomobject]@{Name="Stage $n";Id=('lidar-{0:x12}' -f $n);Bytes=300;CanUninstall=$true}
    })
    [pscustomobject]@{Stages=@([pscustomobject]@{Name='Fixture stage';Id='lidar-111111111111';Bytes=100;CanUninstall=$true},
        [pscustomobject]@{Name='Second';Id='lidar-222222222222';Bytes=200;CanUninstall=$true},
        [pscustomobject]@{Name='Protected';Id='three';Bytes=100;CanUninstall=$false;Reason='Protected'})+$extra
        Pending=@();ServiceMissing=$false;ServiceError=''}
}
'@)
    . (Join-Path $fixture 'StagesWindow.ps1')
    $owner=New-Object Windows.Forms.Form
    $probe=New-Object Windows.Forms.Timer
    $probe.Interval=50
    . (Join-Path $PSScriptRoot '../app/Theme.ps1')
    $applyTheme=${function:Set-QDTheme}
    function Set-QDTheme($Window,$Dark) {
        & $applyTheme $Window $Dark
        $Window.StartPosition='Manual'; $Window.Location=New-Object Drawing.Point(-2000,-2000)
        $Window.ShowInTaskbar=$false
        $check.Window=$Window
    }
    function Invoke-QDStageService($Action,$Stage,$PlanId,$Approval,$GameRoot) {
        $window=$check.Window
        $rows=$window.Controls | Where-Object {$_ -is [Windows.Forms.ListView]}
        $status=$window.Controls | Where-Object AccessibleName -eq 'Stage management status'
        $button=$window.Controls | Where-Object Text -eq 'Uninstall...'
        $check.Actions+=$Action
        if ($button.Enabled -or $rows.TabStop -or $status.Text -match 'recovery copy') {
            $check.Error='Stage controls not locked or preparing backup.'
        }
        if ($owner.Tag -and ![Windows.Forms.SystemInformation]::HighContrast) {
            $bitmap=New-Object Drawing.Bitmap($rows.Width,$rows.Height)
            try {
                $rows.DrawToBitmap($bitmap,$rows.ClientRectangle)
                if (!$rows.Enabled -or $bitmap.GetPixel(24,148).GetBrightness() -gt 0.4 -or
                    $bitmap.GetPixel(270,$rows.Items[0].Bounds.Top+6).GetBrightness() -gt 0.5) {
                    $check.Error="Bright populated list during $Action."
                }
            } finally { $bitmap.Dispose() }
        }
        if ($Action -eq 'plan') {
            $check.Plan=if ($Stage -eq 'lidar-111111111111') {'a'*24} elseif ($Stage -eq 'lidar-222222222222') {'b'*24} elseif ($Stage -eq 'three') {throw 'Protected stage planned'} else {$Stage.Substring(6)*2}
            $check.Planned+=$Stage
            if ($check.StopSecond -and $check.Planned.Count -eq 2) {
                ($window.Controls | Where-Object Text -eq 'Stop queue').PerformClick()
            }
            $title=if ($check.Planned.Count -eq 1) {'Fixture stage'} elseif ($check.Planned.Count -eq 2) {'Second'} else {"Stage $($check.Planned.Count)"}
            return @{id=$check.Plan;permanent=$true;title=$title;stage=$Stage;preserves_projects=$true
                destination=(Join-Path $GameRoot 'acr/Content/Paks/~mods')
                remove=@("pakchunk99-ContourPaintLidar$($Stage.Substring(6))_82_P.utoc")
                install=@("pakchunk99-ContourMenuLidar$($Stage.Substring(6))_316_P.pak")} }
        if ($Action -eq 'discard' -and $check.StopSecond -and $PlanId -eq ('b'*24)) {return}
        if ($Action -ne 'apply' -or $PlanId -ne $check.Plan -or $Approval -ne $PlanId) {
            $check.Error='Incorrect uninstall approval.'
        }
        return @{title='Fixture stage'}
    }
    function Confirm-QDStageRemoval($Owner,$Plan,$Batch) {
        $check.Prompts++
        if ($Batch.Count) {
            if ($check.Actions.Count -or $Batch.Count -ne $check.Size -or $Batch[0].Name -ne 'Fixture stage' -or $Batch[1].Name -ne 'Second') {throw 'Incorrect batch review'}
            return $true
        }
        return $Plan.permanent
    }
    Assert-StageThrows {
        Assert-QDBatchPlan @{Id='lidar-111111111111';Name='First'} @{
            stage='lidar-111111111111';title='First';permanent=$true;preserves_projects=$true
            destination=(Join-Path $fixture 'acr/Content/Paks/~mods')
            remove=@('pakchunk99-ContourPaintLidar222222222222_82_P.utoc')
        } $fixture
    } 'Unselected stage removal permitted.'
    $probe.Add_Tick({
        $window=$check.Window
        if (!$window -or !$window.Visible) {return}
        try {
            if ([DateTime]::UtcNow -gt $deadline) {throw "Timeout during $($check.Phase)."}
            $bar=$window.Controls | Where-Object AccessibleName -eq 'Loading installed stages'
            $rows=$window.Controls | Where-Object {$_ -is [Windows.Forms.ListView]}
            $status=$window.Controls | Where-Object AccessibleName -eq 'Stage management status'
            $reload=$window.Controls | Where-Object Text -eq 'Refresh'
            $merge=$window.Controls | Where-Object Text -eq 'Merge menu'
            $dismiss=$window.CancelButton
            switch ($check.Phase) {
                'loading' {
                    if (!$bar.Visible -or $status.Text -ne 'Loading installed stages...') {return}
                    Assert-StageTest (!$status.Bounds.IntersectsWith($bar.Bounds)) 'Loading label covers the animation.'
                    Assert-StageTest (!$reload.Enabled -and $dismiss.Enabled -and !$rows.TabStop) 'Missing control lock.'
                    if ($owner.Tag -and ![Windows.Forms.SystemInformation]::HighContrast) {
                        Assert-StageTest ($bar.AccessibleRole -eq 'ProgressBar') 'Missing dark progress semantics.'
                        $segment=$bar.Controls[0]
                        if ($check.Ticks -eq 0) {
                            $check.StartLeft=$segment.Left
                            foreach ($control in $rows,$bar) {
                                $image=New-Object Drawing.Bitmap($control.Width,$control.Height)
                                try {
                                    $control.DrawToBitmap($image,$control.ClientRectangle)
                                    $color=$image.GetPixel($control.Width-5,$control.Height-5)
                                    Assert-StageTest ($color.ToArgb() -eq $control.BackColor.ToArgb() -and $color.GetBrightness() -lt 0.4) 'Bright surface during dark loading.'
                                } finally {$image.Dispose()}
                            }
                        } elseif ($check.Ticks -ge 3) {
                            Assert-StageTest ($segment.Left -ne $check.StartLeft) 'Dark progress indicator did not move.'
                        }
                    } else {
                        Assert-StageTest ($bar.Style -eq 'Marquee') 'Missing native marquee.'
                    }
                    if (++$check.Ticks -ge 4) {
                        [IO.File]::WriteAllText((Join-Path $fixture 'release'),'')
                        $check.Phase='loaded'
                    }
                }
                'loaded' {
                    if (!$reload.Enabled) {return}
                    Assert-StageTest (!$bar.Visible -and $rows.Items[0].Text -ceq 'Fixture stage') 'Scan result was not displayed.'
                    $rows.Items[0].Selected=$true
                    $button=$window.Controls | Where-Object Text -eq 'Uninstall...'
                    Assert-StageTest $rows.MultiSelect 'Multiple selection unavailable.'
                    $rows.Items[2].Selected=$true
                    Assert-StageTest (!$button.Enabled) 'Mixed selection permitted removal.'
                    $rows.Items[2].Selected=$false
                    if ($owner.Tag) {
                        $rows.Items[1].Selected=$true
                        Assert-StageTest ($button.Enabled -and $status.Text -like '2 stages selected*') 'Batch selection missing.'
                    }
                    if ($check.Size -eq 18) {
                        foreach ($n in 3..18) {$rows.Items[$n].Selected=$true}
                    }
                    $check.Phase='uninstalled'
                    $button.PerformClick()
                    Assert-StageTest ($check.Prompts -eq 1) 'Expected exactly one confirmation.'
                    $expected=if ($check.StopSecond) {'plan,apply,plan,discard'} elseif ($owner.Tag) {(@('plan,apply') * $check.Size) -join ','} else {'plan,apply'}
                    Assert-StageTest (($check.Actions -join ',') -eq $expected) "Uninstall failed: $($status.Text)"
                }
                'uninstalled' {
                    if (!$reload.Enabled) {return}
                    $expected=if ($check.StopSecond) {'Stopped. 1 of 2 stages uninstalled.*'} elseif ($owner.Tag) {"$($check.Size) stages uninstalled.*"} else {'Fixture stage uninstalled.*'}
                    Assert-StageTest ($status.Text -like $expected) 'Uninstall result missing.'
                    $check.Phase='merging'
                    $merge.PerformClick()
                    Assert-StageTest ($bar.Visible -and !$merge.Enabled -and !$reload.Enabled -and !$dismiss.Enabled) 'Merge controls not locked.'
                    $window.Close()
                    Assert-StageTest $window.Visible 'Closing interrupted a menu change.'
                }
                'merging' {
                    if (!$reload.Enabled) {return}
                    Assert-StageTest ($status.Text -like 'Fixture menu merged.*' -and $merge.Enabled) 'Merge did not refresh the view.'
                    [IO.File]::WriteAllText((Join-Path $fixture 'fail'),'')
                    $check.Phase='failed'
                    $reload.PerformClick()
                }
                'failed' {
                    if (!$reload.Enabled) {return}
                    Assert-StageTest (!$bar.Visible -and $status.Text -like '*Fixture scan failed*') 'Scan failure hidden.'
                    [IO.File]::Delete((Join-Path $fixture 'fail'))
                    [IO.File]::Delete((Join-Path $fixture 'release'))
                    $check.Phase='closing'
                    $reload.PerformClick()
                }
                'closing' {
                    Assert-StageTest ($bar.Visible -and !$rows.TabStop -and !$reload.Enabled -and $dismiss.Enabled) 'Retry did not show a cancellable scan.'
                    $check.Phase='closed'
                    $dismiss.PerformClick()
                }
            }
        } catch {
            $check.Error=$_.Exception.Message
            $probe.Stop()
            $window.Close()
        }
    })
    try {
        $probe.Start()
        foreach ($scenario in 'single','batch','stop') {
            $owner.Tag=$scenario -ne 'single'
            $check=@{Phase='loading';Actions=@();Planned=@();Prompts=0;StopSecond=($scenario -eq 'stop');Ticks=0;Error='';Window=$null;StartLeft=0}
            $check.Size=if ($scenario -eq 'batch') {18} else {2}
            $deadline=[DateTime]::UtcNow.AddSeconds(15)
            Show-QDStagesWindow $owner ([pscustomobject]@{GameDirectory=$fixture;Build='26756580';Bridge=''})
            Assert-StageTest (!$check.Error -and $check.Phase -eq 'closed') "Installed stages window failed: $($check.Error)"
        }
    } finally {$probe.Dispose(); $owner.Dispose()}
    Write-Output 'Installed stages showed progress, serviced UI events, loaded rows, retried a failed scan and closed during loading.'
    Write-Output 'Stage manager checks passed: package integrity, scope, catalog merging, protected tracks, failed service and exact approval.'
} finally {
    $resolved=[IO.Path]::GetFullPath($fixture)
    if ([IO.Path]::GetDirectoryName($resolved) -eq [IO.Path]::GetTempPath().TrimEnd('\','/') -and
        [IO.Path]::GetFileName($resolved) -match '^QuickDriveStages-[0-9a-f]{32}$') {Remove-Item -LiteralPath $resolved -Recurse -Force}
}
