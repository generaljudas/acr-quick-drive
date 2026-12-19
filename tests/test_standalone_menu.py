"""Exercise the packaged worker with synthetic rows and temporary files only."""
import json
from pathlib import Path
import struct
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "app"))
import StandaloneMenu as menu


def empty():
    table = menu.MenuTable.__new__(menu.MenuTable)
    table.names = ["None"]
    table.rows = []
    return table


def synthetic_chile():
    tables = [empty() for _ in range(5)]
    for table, name, size in zip(tables, ("WelesS4HafrenSouth", "WalesS4HafrenSouth",
                                         "WelesS4HafrenSouthFullForward", "Wales"), (30, 225, 566, 277)):
        row = bytearray(size)
        if name == "Wales":
            struct.pack_into("<I", row, 167, 2)
        table.add(name, row)
    menu.add_chile(tables)
    for table in tables[:4]:
        table.rows.pop(0)
    return tables


class MenuTests(unittest.TestCase):
    def test_launcher_menus_are_independent_and_editor_menus_cumulative(self):
        with tempfile.TemporaryDirectory() as temp:
            indexes = []
            for suffix in ("123456789abc_1", "23456789abcd_1", "3456789abcde_81", "456789abcdef_82"):
                path = Path(temp) / ("pakchunk99-ContourMenuLidar"+suffix+"_P.utoc")
                chunks = [menu.ChunkIn(i.to_bytes(12, "little"), b"row", name)
                          for i, name in enumerate(menu.TABLES)]
                menu.write_container(str(path.with_suffix("")), 123, chunks, b"test")
                indexes.append(path)
            providers, _, _, _ = menu.collect(indexes)
            self.assertEqual(set(providers.values()), {(1, indexes[0]), (1, indexes[1]), (82, indexes[3])})
            with self.assertRaisesRegex(ValueError, "Ambiguous"):
                menu.collect(indexes+[indexes[3]])

    def test_chile(self):
        tables = synthetic_chile()
        self.assertEqual(menu.routes(tables), {
            world + "Full": (world, "/Game/Levels/" + world)
            for world in ("SandoChlBio", "SandoChlBioRev")})
        for key, row in tables[1].rows:
            self.assertEqual(tables[1].handles(row, "RaceEventTypes"), ["FreePractice"])
        self.assertIn(b"Reverse", tables[2].row("SandoChlBioRevFull"))
        tables[3].rows.clear()
        with self.assertRaises(KeyError):
            menu.routes(tables)

    def test_rebase_and_partial_install(self):
        src = synthetic_chile()
        dest = [empty() for _ in range(5)]
        for t in dest:
            t.idx("AnotherProvider")
        menu.merge_provider(dest, src, {"/Game/Levels/SandoChlBioRev"}, set())
        self.assertEqual(menu.routes(dest), {"SandoChlBioRevFull": ("SandoChlBioRev", "/Game/Levels/SandoChlBioRev")})
        loc = dest[3]
        self.assertEqual(loc.handles(loc.row("SandoChile"), "TracksVariants"), ["SandoChlBioRevFull"])

    def test_container_round_trip(self):
        with tempfile.TemporaryDirectory() as temp:
            prefix = Path(temp) / "Tables_1000_P"
            chunk = menu.ChunkIn(bytes(12), b"row" * 30000, menu.T_LEVELS)
            menu.write_container(str(prefix), 123, [chunk], b"test")
            mod = menu.Mod(prefix.with_suffix(".utoc"))
            self.assertEqual(menu.table_bytes(mod, menu.T_LEVELS), chunk.data)
            with self.assertRaisesRegex(ValueError, "Steam table changed"):
                menu.table_bytes(mod, menu.T_LEVELS, stock=True)

    def test_safe_publication(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            mods = root / "acr/Content/Paks/~mods"
            mods.mkdir(parents=True)
            folder = mods / menu.FOLDER
            receipt = root / "state"
            stem = "AcrLauncherTables_1000_P"
            plan = stem, 42, [menu.ChunkIn(bytes(12), b"data", menu.T_TRACKS)], b"pak", []
            menu.publish(root, {}, folder, None, receipt, plan, "one")
            before = menu.output_hashes(folder)
            self.assertEqual(before, json.loads(receipt.read_text())["files"])
            blocked = root / "occupied"
            blocked.mkdir()
            with self.assertRaises(OSError):
                menu.publish(root, {}, folder, before, blocked, None, None)
            self.assertEqual(menu.output_hashes(folder), before)
            self.assertEqual(list(mods.iterdir()), [folder])
            with self.assertRaisesRegex(ValueError, "another installation"):
                menu.run(root, root / "missing-receipt", True)
            self.assertEqual(menu.output_hashes(folder), before)
            (folder / "keep.txt").write_text("mine")
            with self.assertRaisesRegex(ValueError, "Unexpected contents"):
                menu.output_hashes(folder)
            (root / "ACR-Disabled-Mods" / menu.FOLDER).mkdir(parents=True)
            with self.assertRaisesRegex(ValueError, "disabled"):
                menu.scan(root)


if __name__ == "__main__":
    unittest.main()
