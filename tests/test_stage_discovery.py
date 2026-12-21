"""Tiny synthetic uncompressed IoStore indexes. No game data or game writes."""
from pathlib import Path
import struct
import subprocess
import tempfile


def ints(*values):
    return struct.pack("<" + "i"*len(values), *values)


def string(value):
    return ints(len(value)+1) + value.encode("ascii") + b"\0"


def archive(base, members):
    base.parent.mkdir(parents=True, exist_ok=True)
    names, dirs, files, offsets = [], [[-1]*4], [], bytearray()
    payload = bytearray()

    def name(s):
        names.append(s)
        return len(names)-1

    for path, data in members.items():
        parts = path.split("/")
        parent = 0
        for part in parts[:-1]:
            child = dirs[parent][1]
            while child != -1 and names[dirs[child][0]] != part:
                child = dirs[child][2]
            if child == -1:
                child = len(dirs)
                dirs.append([name(part), -1, dirs[parent][1], -1])
                dirs[parent][1] = child
            parent = child
        files.append([name(parts[-1]), dirs[parent][3], len(files)])
        dirs[parent][3] = len(files)-1
        offsets.extend(len(payload).to_bytes(5, "big") + len(data).to_bytes(5, "big"))
        payload.extend(data)

    directory = (string("../../../acr/Content/") + ints(len(dirs)) +
                 b"".join(ints(*d) for d in dirs) + ints(len(files)) +
                 b"".join(ints(*f) for f in files) + ints(len(names)) +
                 b"".join(map(string, names)))
    blocks = bytearray()
    for i in range(0, len(payload), 256):
        size = len(payload[i:i+256]).to_bytes(3, "little")
        blocks.extend(i.to_bytes(5, "little") + size*2 + b"\0")
    header = (b"-==--==--==--==-" + ints(8, 144, len(files), len(blocks)//12, 12,
              0, 32, 256, len(directory), 1) + bytes(24) + ints(8) + bytes(60))
    base.with_suffix(".utoc").write_bytes(header + bytes(12*len(files)) + offsets + blocks + directory)
    base.with_suffix(".ucas").write_bytes(payload)
    base.with_suffix(".pak").write_bytes(b"fixture")


def menu(routes):
    result = {}
    for table, width in (("Levels", 1), ("Tracks", 11), ("TracksVariants", 22), ("TracksLocations", 10)):
        folder = "Common" if table == "Levels" else "TrackSelection"
        path = f"Data/Database/Main/{folder}/DT_{table}"
        names = ["/Game/"+path]

        def key(value):
            if value not in names:
                names.append(value)
            return ints(names.index(value), 0)

        def handle(kind, target):
            return b"\0\5" + key(kind) + key(target)

        def row(value):
            return key(value) + bytes([0, width*2+1])

        rows = []
        for world, variant in routes:
            track = "Track_"+world
            if table == "Levels":
                rows.append(row(world) + key("/Game/Levels/"+world) + key(world) + ints(0))
            elif table == "Tracks":
                rows.append(row(track) + handle("Levels", world) + handle("TracksLocations", "Hills")
                            + handle("TracksVariants", variant))
            elif table == "TracksVariants":
                header = key(variant) + b"\x80\x2d" + ints(1 << 21) if world == "HillRev" else row(variant)
                label = ints(0) + b"\xff" + ints(1) + string("Drive "+world)
                if world.startswith("ContourLidar"):
                    header = key(variant) + b"\x80\x2d" + ints(1 << 21)
                    source = "Pánuco – Copala (Forward)\0".encode("utf-16-le")
                    label = (ints(0) + b"\0" + string("Stagegen") + string("STAGEGEN_"+world)
                             + ints(-len(source)//2) + source)
                rows.append(header + label
                            + handle("Tracks", track) + handle("TireCompoundsSets", "Gravel")
                            + struct.pack("<f", 8.75))
        if table == "TracksLocations":
            rows = [row("Hills") + b"".join(handle("Tracks", "Track_"+w) for w, _ in routes)]
        data = b"\0\3" + ints(-6, 0, len(rows)) + b"".join(rows)
        pool = (ints(len(names)) + bytes(12+8*len(names)) +
                b"".join(struct.pack(">H", len(n)) for n in names) + "".join(names).encode())
        end = 60+len(pool)
        result[path+".uasset"] = (ints(0, end+72) + bytes(24) + ints(end, end+72) +
                                  bytes(20) + pool + ints(0, 0, len(data)) + bytes(60) + data)
    return result


def check(root):
    mods = root/"acr/Content/Paks/~mods"
    roads = [("Mountain", "Climb"), ("Hill", "HillFull"), ("HillRev", "HillRevFull")]
    archive(mods/"Stages/First/Maps", {"Levels/Mountain.umap": b"map"})
    archive(mods/"Menu_999_P", menu([roads[0], ("Missing", "Absent")]))
    archive(mods/"Stages/Second/More", {"Levels/Hill.umap": b"map", "Levels/HillRev.umap": b"map"})
    archive(mods/"Broken", {"Levels/Oops.umap": b"map"})
    (mods/"Broken.utoc").write_bytes(b"broken")
    archive(mods/"Incomplete", {"Levels/Interrupted.umap": b"map"})
    (mods/"Incomplete.ucas").write_bytes(b"")
    archive(root/"merged_1000_P", menu(roads))
    world = "ContourLidar123456789abc"
    archive(root/"pakchunk99-ContourLidarWorld123456789abc_9_P", {"Levels/"+world+".umap": b"map"})
    archive(root/"mixed_1001_P", menu(roads+[(world, world+"FullForward")]))
    script = r"""
$ErrorActionPreference='Stop'
. ./app/Catalog.ps1
. ./app/Stages.ps1
. ./app/Session.ps1
function Invoke-QDStageService { [pscustomobject]@{pending=@(); stages=@()} }
$params=@{GameRoot=$pwdTest;Build='26756580';DataPath=$pwdTest}
function Read-Fixture { Get-QuickDriveCatalog @params -SavePath "$pwdTest/none" }
$first=Read-Fixture
if ($first.Stages.Count -ne 61 -or $first.Stages.Id -cnotcontains 'Climb' -or
    $first.Unregistered.Count -ne 2) {throw 'Expected only the installed menu variant'}
$protected=(Get-QuickDriveInstalledStages @params).Stages
if ($protected.Count -ne 3 -or $protected.CanUninstall -contains $true -or
    @($protected | Where-Object Name -like '*needs menu*').Count -ne 2) {throw 'Unregistered maps must be protected'}
$mods=Join-Path $pwdTest 'acr/Content/Paks/~mods'
$merged=Join-Path $mods 'Merged Tables'
[void][IO.Directory]::CreateDirectory($merged)
Copy-Item "$pwdTest/merged_1000_P.*" -Destination $merged
$next=Read-Fixture
if ($next.Stages.Count -ne 63 -or $next.Unregistered.Count) {throw 'Merged menu not applied'}
foreach ($id in 'HillFull','HillRevFull') {
    $s=Resolve-QDSelection $next '26756580' $id 'CitroenXsaraWRC' 'hotlap'
    if ($s.world -cne ($id -replace 'Full$','') -or $s.stage_name -cne "Drive $($s.world)") {throw 'Incorrect mapping'}
}
if (($next.Stages | Where-Object Id -eq HillFull).LengthKm -ne 8.75) {throw 'Length mismatch'}
$group = New-Item -ItemType Directory -Path "$mods/Contour test"
Copy-Item "$pwdTest/mixed_1001_P.*" -Destination $merged
if ((Read-Fixture).Stages.Count -ne 63) {throw 'Menu alone advertised a missing map'}
Copy-Item "$pwdTest/pakchunk99-ContourLidarWorld*" -Destination $group.FullName
$all=Read-Fixture
$found=@($all.Stages | Where-Object Id -eq ContourLidar123456789abcFullForward)
$label='P'+[char]225+'nuco '+[char]8211+' Copala (Forward)'
if ($all.Stages.Count -ne 64 -or $found.Count -ne 1 -or $found[0].Name -cne $label -or
    $found[0].World -cne 'ContourLidar123456789abc') {throw 'Missing launcher import or localized label'}
if ((Get-QuickDriveInstalledStages @params).Stages.CanUninstall -contains $true) {throw 'Launcher owns imports'}
Move-Item -LiteralPath $group.FullName -Destination "$pwdTest/Disabled"
if ((Read-Fixture).Stages.Count -ne 63) {throw 'Disabled launcher stage remained visible'}
Remove-Item "$merged/mixed_1001_P.*"
Copy-Item "$mods/Stages/First/Maps.utoc" -Destination $mods
if ((Read-Fixture).Stages.Count -ne 62) {throw 'Duplicate providers must be excluded'}
[IO.File]::WriteAllBytes("$merged/merged_1000_P.ucas",[byte[]]@(1))
if ((Read-Fixture).Stages.Count -ne 60) {throw 'Truncated data exposed stale menu rows'}
"""
    command = "$pwdTest='" + str(root).replace("'", "''") + "'\n" + script
    subprocess.run(["powershell.exe", "-NoProfile", "-ExecutionPolicy", "RemoteSigned",
                    "-Command", command], cwd=Path(__file__).resolve().parents[1], check=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="QDDiscovery-") as folder:
        check(Path(folder))
    print("Automatic stage discovery passed.")
