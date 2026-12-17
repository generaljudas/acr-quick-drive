# Discover ACR's per-car livery folders. Never edit liveries or player saves.
function Get-QDLiveryRoot {
    Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games/acr/Liveries'
}

function Get-QDLiveries([string]$Car, [string]$Root=(Get-QDLiveryRoot)) {
    if ($Car -cnotmatch '\A[A-Za-z][A-Za-z0-9_]{0,119}\z') { return }
    [pscustomobject]@{Key=''; Label='Game setting'; Photo=$null}
    [pscustomobject]@{Key='factory'; Label='Factory livery'; Photo=$null}
    $folder = Join-Path $Root $Car
    foreach ($dir in @(Get-ChildItem -LiteralPath $folder -Directory -ErrorAction SilentlyContinue | Sort-Object Name)) {
        if ($dir.Name -match '^_|[\p{C}]' -or [Text.Encoding]::UTF8.GetByteCount($dir.Name) -gt 96 -or
            ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
        try {
            $json = Get-Item -LiteralPath (Join-Path $dir.FullName 'livery.json') -ErrorAction Stop
            if ($json.PSIsContainer -or $json.Length -gt 1MB -or ($json.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
            $definition = [IO.File]::ReadAllText($json.FullName) | ConvertFrom-Json -ErrorAction Stop
            if ($definition -isnot [pscustomobject]) { continue }
            $photo = ''
            foreach ($name in 'preview.png','preview.jpg') {
                $item = Get-Item -LiteralPath (Join-Path $dir.FullName $name) -ErrorAction SilentlyContinue
                if ($item -and !$item.PSIsContainer -and $item.Length -le 6MB -and
                    !($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $photo=$item.FullName; break }
            }
            [pscustomobject]@{Key=('user:'+$dir.Name); Label=$dir.Name; Photo=$photo}
        } catch { Write-Verbose 'Skipped unreadable livery.' }
    }
}

function Get-QDLiveryToken([string]$Car,[string]$Key) {
    if (!$Key) { return '' }
    if ($Key -ceq 'factory') { return 'factory' }
    $match = @(Get-QDLiveries $Car | Where-Object { $_.Key -ceq $Key })
    if ($match.Count -ne 1) { throw 'The selected livery is no longer available for this car. Choose another livery.' }
    return 'user-' + [BitConverter]::ToString([Text.Encoding]::UTF8.GetBytes($match[0].Label)).Replace('-','').ToLowerInvariant()
}

function Get-QDCarLines($Specs) {
    $drive = @{Four='AWD';Rear='RWD';Front='FWD'}[$Specs.drive]
    $gears = $Specs.gears -replace 'Sequential6_7','Sequential6/7' -replace 'Manual(\d)','$1-speed manual' -replace 'Sequential([\d/]+)','$1-speed sequential' -replace '_Lever',' lever' -replace '_SinglePaddle',' paddle'
    $engine = $Specs.engine -replace 'Inline','Inline-' -replace 'Boxer','Boxer-'
    $induction = @{Natural='naturally aspirated';Turbo='turbo';'Volumetric&Turbo'='twincharged'}[$Specs.induction]
    $position = $Specs.position -replace 'Middle','Mid'
    'Power|{0} hp at {1:N0} rpm' -f $Specs.hp,$Specs.powerRpm
    'Torque|{0} Nm at {1:N0} rpm' -f $Specs.torque,$Specs.torqueRpm
    'Drive|{0}   /   {1}' -f $drive,$gears
    'Engine|{0} {1}, {2}' -f $position,$engine,$induction
    'Capacity|{0:N0} cc' -f $Specs.cc
    'Weight|{0:N0} kg   /   {1:N0} hp/t' -f $Specs.kg,($Specs.hp*1000/$Specs.kg)
    'Steering|{0}{1}   /   Difficulty {2}/10' -f $Specs.steering,[char]176,$Specs.difficulty
}
