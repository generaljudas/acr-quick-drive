# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline Quick Drive menu worker for the Windows 26756580 data layout."""
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import sys
import uuid

from kraken_decompressor import decompress
from stagegen.build import container_header as header
from stagegen.build.cityhash import name_hash
from stagegen.build.iostore_write import ChunkIn, container_header_chunk_id, write_container
from stagegen.build.tables import Table, T_LEVELS, T_TRACKS, T_VARIANTS, T_LOCATIONS
from stagegen.extract.iostore import Container
from stagegen.extract.zen import Package

BACKGROUND = T_LOCATIONS.replace("Locations.", "LocationsBackgrounds.")
TABLES = (T_LEVELS, T_TRACKS, T_VARIANTS, T_LOCATIONS, BACKGROUND)
STOCK = "e417c435e7621b30550c728cb7b03b2a4c16c6e8ace4037339c8f585e0000a69"
BLOCKS = dict(zip(TABLES, (
    "7314d64e95ba6867c2d948cccf688fe977fa30240e0db4da4d76d4c570cd9504",
    "d1cdd97fe3f56e67c8c833d2cf78ff83f8a76eecf5761303e1a88133fafdd7a5",
    "0b69cf4d01c9d521f7dcf5020dec06894afcdf9ba66fc59eb8047af91968dcf0",
    "1439ca61b24101dc6b6063c9d29dfdd3945c78c20aa581b700e2bf0e7d66b11f",
    "47e77e948e538cade872867220011d7e70b62a13a37764a44dfed3103d4d6a14",
)))
EMPTY_PAK = "75e7144577253917f6da7312ef5e585b12fb728226a22b0938323751a6b555cd"
CHILE = "56aef97199966dba85d93ca7dcbba78f39e0ee7d3eaabc7933c0176511c77d05"
FOLDER = "AcrLauncher Merged Tables"
EXTENSIONS = (".pak", ".utoc", ".ucas")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


class Mod(Container):
    """Read indexed mods without loading any native compression library for them."""

    def __init__(self, path):
        require(144 <= path.stat().st_size <= 64 << 20, f"Unsupported index size in {path.name}")
        with path.open("rb") as stream:
            h = stream.read(144)
        size, entries, blocks, stride, methods, _, block_size, _, parts = struct.unpack_from("<9I", h, 20)
        require(h[16] == 8 and h[80] in (8, 9) and size == 144 and parts == 1 and stride == 12
                and entries <= 300000 and blocks <= 500000 and methods <= 16
                and 4096 <= block_size <= 1 << 20, f"Unsupported mod index {path.name}")
        super().__init__(str(path))

    def _read_dir(self, data):
        # Bound directory walks, including cyclic sibling or file lists.
        pos = 0

        def unpack(fmt):
            nonlocal pos
            values = struct.unpack_from(fmt, data, pos)
            pos += struct.calcsize(fmt)
            return values

        def string():
            nonlocal pos
            n, = unpack("<i")
            length = n if n >= 0 else -2*n
            require(0 <= length <= 2048 and pos + length <= len(data), "Invalid index name")
            pos += length
            return data[pos-length:pos].decode("latin1" if n >= 0 else "utf-16-le").rstrip("\0")

        def array(read):
            n, = unpack("<I")
            require(n <= 300000, "Mod index too large")
            return [read() for _ in range(n)]

        root = string().removeprefix("../../../").lstrip("/")
        dirs = array(lambda: unpack("<4I"))
        files = array(lambda: unpack("<3I"))
        names = array(string)
        none = 0xffffffff
        todo = [(0, root)]
        seen, used = set(), set()
        while todo:
            i, parent = todo.pop()
            require(i not in seen and len(parent) <= 1024, "Invalid mod directory")
            seen.add(i)
            name, child, sibling, file = dirs[i]
            path = parent if name == none else parent + names[name] + "/"
            while file != none:
                require(file not in used, "Invalid mod file list")
                used.add(file)
                key, file, index = files[file]
                require(index < len(self.offlen), "Invalid mod file")
                self.files[path + names[key]] = index
            if child != none:
                todo.append((child, path))
            if sibling != none:
                todo.append((sibling, parent))


def table_bytes(container, path, stock=False):
    offset, length = container.offlen[container.files[path]]
    size = container.block_size
    require(0 < length <= 2 << 20, "Invalid table length")
    pieces = []
    with open(container.ucas, "rb") as stream:
        for i in range(offset // size, (offset + length - 1) // size + 1):
            block = container.blocks[i]
            require(0 < block.csize <= size and (stock or (not block.method and block.csize == block.usize)),
                    f"Unsupported compression in {path}")
            stream.seek(block.offset)
            data = stream.read(block.csize)
            require(len(data) == block.csize, "Truncated table")
            if stock:
                # Only a single exact block from the pinned Steam index may reach Kraken.
                require(digest(data) == BLOCKS[path], "Steam table changed. Check the game build.")
                data = decompress(data, block.usize)
            pieces.append(data)
    result = b"".join(pieces)[offset % size:offset % size + length]
    require(len(result) == length, "Missing table data")
    return result


class MenuTable(Table):
    @staticmethod
    def _covered(data, k):
        # Worldlaps omits the trailing weather property in some rows.
        return 22 if data[k:k+2] == b"\0+" else Table._covered(data, k)

    def _row_offsets(self, data, start, count):
        require(0 < count < 4096, "Unsupported menu row count")
        if len(data) == start + count * 30:
            return list(range(start, len(data), 30))
        return super()._row_offsets(data, start, count)

    def handle(self, table, key):
        return b"\0\5" + self.fname(table) + self.fname(key)

    def add(self, key, row):
        require(key.casefold() not in {k.casefold() for k, _ in self.rows}, f"Conflicting menu row {key}")
        self.rows.append([key, bytearray(row)])

    def transfer(self, source, key, row, fixed=False):
        # Stock references share an identical name prefix. Rebase actual FNames
        # only. Arbitrary numbers (including floats) can look like name indexes.
        out = bytearray(row)
        out[:8] = self.fname(key)
        if fixed:
            require(len(row) == 30, "Unknown asset reference")
            for pos in (10, 18):
                idx, number = struct.unpack_from("<II", row, pos)
                out[pos:pos+8] = struct.pack("<II", self.idx(source.names[idx]), number)
        else:
            pos = 8
            while pos <= len(row)-18:
                if row[pos:pos+2] != b"\0\5":
                    pos += 1
                    continue
                a, x, b, y = struct.unpack_from("<4I", row, pos+2)
                if not x and not y and max(a, b) < len(source.names) and source.names[a] != "None":
                    out[pos:pos+18] = self.handle(source.names[a], source.names[b])
                    pos += 18
                else:
                    pos += 1
        self.add(key, out)


def level_path(table, row):
    path, n, world, m = struct.unpack_from("<4I", row, 10)
    require(not n and not m and table.names[path].endswith("/" + table.names[world]), "Invalid level path")
    return table.names[path]


def merge_provider(dest, src, worlds, original):
    levels, tracks, variants, locations, backgrounds = dest
    lv, tr, va, loc, bg = src
    groups = {}
    for key, row in tr.rows:
        if key in original:
            continue
        level, = tr.handles(row, "Levels")
        path = level_path(lv, lv.row(level))
        if path not in worlds:
            continue
        location, = tr.handles(row, "TracksLocations")
        ids = tr.handles(row, "TracksVariants")
        require(ids and key in loc.handles(loc.row(location), "Tracks"), f"Unlinked track {key}")
        groups.setdefault(location, {})[key] = ids
        levels.transfer(lv, level, lv.row(level), fixed=True)
        tracks.transfer(tr, key, row)
        for variant in ids:
            data = va.row(variant)
            require(va.handles(data, "Tracks") == [key], f"Unlinked variant {variant}")
            variants.transfer(va, variant, data)

    for key, active in groups.items():
        if key in dict(locations.rows):
            row = locations.row(key)
            for track in active:
                locations.append_handle(row, "Tracks", track, locations.handles(row, "Tracks")[-1])
            continue
        row = loc.row(key).copy()
        loc.keep_handles(row, "Tracks", set(active))
        default, = loc.handles(row, "TracksVariants")
        if not any(default in ids for ids in active.values()):
            row = row.replace(loc.handle("TracksVariants", default),
                              loc.handle("TracksVariants", next(iter(active.values()))[0]))
        locations.transfer(loc, key, row)
        for name in loc.handles(row, "TracksLocationsBackgrounds"):
            if name not in dict(backgrounds.rows):
                require(bg is not None, f"Missing background {name}")
                backgrounds.transfer(bg, name, bg.row(name), fixed=True)


def plain(text):
    return struct.pack("<IBii", 0, 255, 1, len(text)+1) + text.encode("ascii") + b"\0"


def add_chile(dest):
    """The two Sando worlds are separate forward drives, each with one start."""
    levels, tracks, variants, locations, _ = dest
    region = "SandoChile"
    directions = (
        ("SandoChlBio", "Forward", 8.75, 478.4, 478.4, 6.7, (2.92, 2.92, 2.91)),
        ("SandoChlBioRev", "Reverse", 8.65, 469.9, 363.7, 6.6, (2.88, 2.89, 2.88)),
    )
    # These offsets are specific to the hash-checked stock rows above.
    for world, direction, length, high, start, width, sectors in directions:
        label = plain("Sando Chile - Bio Bio " + direction)
        variant = world + "Full"
        level = levels.row("WelesS4HafrenSouth").copy()
        level[:8] = levels.fname(world)
        level[10:26] = levels.fname("/Game/Levels/" + world) + levels.fname(world)
        levels.add(world, level)
        track = tracks.row("WalesS4HafrenSouth")
        single = struct.pack("<ii", 0, 1)
        tracks.add(world, tracks.fname(world) + track[8:10] + label + track[57:111]
                   + tracks.handle("Levels", world) + tracks.handle("TracksLocations", region)
                   + single + tracks.handle("TracksVariants", variant)
                   + single + tracks.handle("RaceEventTypes", "FreePractice") + track[199:])
        row = variants.row("WelesS4HafrenSouthFullForward").copy()
        row[:8] = variants.fname(variant)
        row[116:134] = variants.handle("Tracks", world)
        struct.pack_into("<fddiff", row, 200, length, 360.8, high, 1, start, width)
        row[322:326] = bytes(4)
        for pos, distance in zip((406, 448, 490), sectors):
            struct.pack_into("<f", row, pos, distance)
        row[352:392] = bytes(4)  # no Hafren data layers
        row[14:116] = label * 2
        variants.add(variant, row)
    base = locations.row("Wales")
    locations.add(region, locations.fname(region) + base[8:10] + plain("Chile") + plain("Sando Chile")
                  + base[91:127] + locations.handle("Countries", "Other") + base[145:171]
                  + b"".join(locations.handle("Tracks", d[0]) for d in directions)
                  + locations.handle("TracksVariants", "SandoChlBioFull") + base[225:])


def plain_path(path):
    if os.path.lexists(path):
        require(not path.lstat().st_file_attributes & 0x400, f"Linked path: {path}")


def scan(root, staging=None):
    mods = root / "acr/Content/Paks/~mods"
    disabled = root / "ACR-Disabled-Mods"
    plain_path(disabled)
    require(not os.path.lexists(disabled / FOLDER), "The merged menu is disabled. Enable it first.")
    require(not os.path.lexists(root / "AcrLauncher-work"), "ACR Launcher has an unfinished operation.")
    stack, indexes, snapshot = [mods], [], {}
    while stack:
        folder = stack.pop()
        for path in folder.iterdir():
            plain_path(path)
            if path == mods / FOLDER or path == staging:
                continue
            require(not path.name.startswith(".QuickDriveMenu-"), "Check the interrupted Quick Drive merge first.")
            if path.is_dir():
                stack.append(path)
            elif path.suffix.lower() in EXTENSIONS:
                stat = path.stat()
                snapshot[str(path)] = (stat.st_size, stat.st_mtime_ns)
                if path.suffix.lower() == ".utoc":
                    indexes.append(path)
    return sorted(indexes), snapshot


def rank_of(path):
    rank = re.search(r"_(\d{1,9})_P$", Path(path).stem, re.I)
    return int(rank[1]) if rank else 0


def collect(indexes):
    providers, worlds = {}, set()
    chile, template = False, None
    for path in indexes:
        package = path.with_suffix(".pak")
        require(package.is_file() and path.with_suffix(".ucas").is_file(), f"Incomplete mod {path.stem}")
        mod = Mod(path)
        if not template and package.stat().st_size == 347:
            data = package.read_bytes()
            if digest(data) == EMPTY_PAK:
                template = data
        maps = {"/Game/" + f[12:-5] for f in mod.files
                if f.startswith("acr/Content/") and f.endswith(".umap") and "_Generated_" not in f}
        worlds.update(maps)
        if {"/Game/Levels/SandoChlBio", "/Game/Levels/SandoChlBioRev"} <= maps:
            chile |= digest(path.read_bytes()) == CHILE
        if not set(TABLES[:4]).intersection(mod.files):
            continue
        require(set(TABLES[:4]).issubset(mod.files), f"Incomplete menu in {path.stem}")
        rank = rank_of(path)
        name = path.name.lower()
        # The direct installer writes cumulative menus. Launcher ZIPs each
        # contribute one independent priority-1 menu, even at the same rank.
        independent = re.fullmatch(r"pakchunk99-contourmenulidar[0-9a-f]{12}_1_p\.utoc", name)
        group = (name if independent else
                 "contour" if name.startswith("pakchunk99-contourmenu") else
                 "worldlaps" if name.startswith("worldlaps_") else name)
        if group in providers:
            previous = providers[group][0]
            require(rank != previous, f"Ambiguous menu priority for {group}")
            if rank < previous:
                continue
        providers[group] = (rank, path)
    return providers, worlds, chile, template


def build(root, indexes):
    providers, worlds, chile, template = collect(indexes)
    if not chile and len(providers) < 2:
        return None
    require(template, "Missing a supported empty companion .pak in the installed mods.")
    path = root / "acr/Content/Paks/pakchunk1-Windows.utoc"
    require(digest(path.read_bytes()) == STOCK, "Quick Drive requires the original 26756580 Steam index.")
    stock = Container(str(path))
    tables = [MenuTable(Package(table_bytes(stock, f, True))) for f in TABLES]
    original = set(dict(tables[1].rows))
    prefix = [tab.names.copy() for tab in tables]
    for _, path in sorted(providers.values()):
        mod = Mod(path)
        source = []
        for f, names in zip(TABLES, prefix):
            if f == BACKGROUND and f not in mod.files:
                source.append(None)
                continue
            table = MenuTable(Package(table_bytes(mod, f)))
            require(table.names[:len(names)] == names, f"Incompatible name map in {path.name}")
            source.append(table)
        merge_provider(tables, source, worlds, original)
    if chile:
        add_chile(tables)
    rank = max([999] + [n for n, _ in providers.values()]) + 1
    require(rank <= 999999999, "No higher menu priority available")
    stem = f"AcrLauncherTables_{rank}_P"
    chunks, entries = [], {}
    for f, table in zip(TABLES, tables):
        data = table.build()
        chunk = stock.chunk_ids[stock.files[f]]
        pid, = struct.unpack_from("<Q", chunk)
        imports = [header.package_id(n) for n in Package(data).imported_package_names()]
        entries[pid] = header.StoreEntry(imports)
        chunks.append(ChunkIn(chunk, data, f))
    cid = name_hash(stem)
    chunks.append(ChunkIn(container_header_chunk_id(cid), header.build(header.ContainerHeader(cid, entries))))
    return stem, cid, chunks, template, tables


def output_hashes(folder):
    plain_path(folder)
    if not folder.exists():
        return None
    paths = list(folder.iterdir())
    if not paths:
        return {}
    for path in paths:
        plain_path(path)
        require(path.is_file() and 0 < path.stat().st_size <= 64 << 20
                and re.fullmatch(r"(zz_)?AcrLauncherTables_[1-9][0-9]{0,8}_P", path.stem, re.I),
                f"Unexpected contents in {FOLDER}. No changes made.")
    require(len(paths) == 3 and len({p.stem for p in paths}) == 1
            and {p.suffix for p in paths} == set(EXTENSIONS), "Incomplete merged menu")
    return {p.name: digest(p.read_bytes()) for p in paths}


def routes(tables):
    levels, tracks, variants, locations = tables[:4]
    result = {}
    for key, row in variants.rows:
        track, = variants.handles(row, "Tracks")
        entry = tracks.row(track)
        level, = tracks.handles(entry, "Levels")
        location, = tracks.handles(entry, "TracksLocations")
        require(key in tracks.handles(entry, "TracksVariants")
                and track in locations.handles(locations.row(location), "Tracks"),
                f"Broken menu link for {key}")
        result[key] = track, level_path(levels, levels.row(level))
    return result


def matches_existing(folder, plan):
    # A launcher uninstall may leave a perfectly usable shared menu behind.
    # Compare the actual variant-to-map links. Never adopt or rewrite it.
    mod = Mod(next(folder.glob("*.utoc")))
    if rank_of(mod.utoc) < rank_of(plan[0] + ".utoc"):
        return False
    existing = [MenuTable(Package(table_bytes(mod, f))) for f in TABLES[:4]]
    return routes(existing) == routes(plan[4])


def publish(root, snapshot, folder, old, receipt, plan, signature):
    token = uuid.uuid4().hex
    stage = folder.with_name(".QuickDriveMenu-" + token)
    backup = stage.with_suffix(".previous")
    pending = receipt.with_suffix("." + token)
    receipt.parent.mkdir(parents=True, exist_ok=True)
    stage.mkdir()
    try:
        if plan:
            stem, cid, chunks, template, tables = plan
            write_container(str(stage / stem), cid, chunks, template)
            check = Mod(stage / (stem + ".utoc"))
            for chunk, table in zip(chunks, tables):
                data = table_bytes(check, chunk.path)
                require(data == chunk.data and MenuTable(Package(data)).rows == table.rows,
                        f"Could not validate {chunk.path}")
        fresh = output_hashes(stage)
        with pending.open("x", encoding="utf8") as stream:
            json.dump({"files": fresh, "signature": signature}, stream)
        require(output_hashes(folder) == old and scan(root, stage)[1] == snapshot,
                "Mods changed during merge. Retry when installations finish.")
        if old is not None:
            folder.rename(backup)
        installed = False
        try:
            if plan:
                stage.rename(folder)
                installed = True
            pending.replace(receipt)
        except Exception:
            if installed:
                folder.rename(stage)
            if old is not None:
                backup.rename(folder)
            raise
        if old is not None:
            require(output_hashes(backup) == old, f"Previous menu changed. Check {backup}")
            for filename in old:
                (backup / filename).unlink()
            backup.rmdir()
    finally:
        pending.unlink(missing_ok=True)
        if stage.exists():
            plain_path(stage)
            if plan:
                for ext in EXTENSIONS:
                    (stage / (plan[0] + ext)).unlink(missing_ok=True)
            stage.rmdir()


def run(root, state, apply):
    mods = root / "acr/Content/Paks/~mods"
    folder = mods / FOLDER
    plain_path(state)
    receipt = state / ("menu-" + digest(str(mods.resolve()).lower().encode()) + ".json")
    plain_path(receipt)
    indexes, snapshot = scan(root)
    plan = build(root, indexes)
    old = output_hashes(folder)
    saved = json.loads(receipt.read_text(encoding="utf8")) if receipt.exists() else {}
    if old and old != saved.get("files"):
        if plan and matches_existing(folder, plan):
            return "Current|Existing shared menu covers the installed stages. Left it unchanged."
        raise ValueError("Existing menu belongs to another installation or has changed. "
                         "It was left intact. Move that menu outside ~mods before switching builders.")
    if not plan and not old:
        return "Current|No merged menu required."
    if plan:
        routes(plan[4])
    signature = digest(plan[0].encode() + b"".join(c.data for c in plan[2])) if plan else None
    if old and signature == saved.get("signature"):
        return "Current|Quick Drive menu is up to date."
    if not apply:
        return ("Needed|" + str(folder / plan[0]) + " (.pak, .utoc, .ucas)" if plan else
                "Needed|Remove obsolete Quick Drive menu in " + str(folder))
    publish(root, snapshot, folder, old, receipt, plan, signature)
    if plan:
        return f"Merged|Quick Drive menu ready with {len(plan[4][2].rows)} variants."
    return "Merged|Removed the obsolete Quick Drive menu."


if __name__ == "__main__":
    try:
        root, state, action = sys.argv[1:]
        require(action in ("Check", "Merge"), "Invalid operation")
        print(run(Path(root), Path(state), action == "Merge"))
    except Exception as error:
        print(f"Error|{error or type(error).__name__}")
        sys.exit(1)
