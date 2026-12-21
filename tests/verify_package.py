"""Check a public Quick Drive Windows release against its source checkout."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import struct
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
PREFIX = "ACR-Quick-Drive/"
RUNTIME = "runtime/ue4ss/UE4SS_v3.0.1-1208-g6f8dc3cc.zip"
RUNTIME_SHA256 = "899b6dbe84539c0b19d5ef08eb3a6e99e2195ebc0706baf24fe5799e3a6888f8"
LICENSE_SHA256 = "99e1d8f8b7cb68e8b2313380ae3b0c8115e39dfbc443fcf21fd67ab74ce1d57e"


def verify_icon(executable, icon):
    reserved, kind, count = struct.unpack_from("<HHH", icon)
    if (reserved, kind, count) != (0, 1, 9):
        raise ValueError("Expected a nine-size Windows icon.")
    sizes = []
    for index in range(count):
        width, height, colors, unused, planes, bits, length, offset = struct.unpack_from(
            "<BBBBHHII", icon, 6 + 16 * index)
        frame = icon[offset:offset + length]
        if (width != height or planes != 1 or bits != 32
                or len(frame) != length
                or frame not in executable):
            raise ValueError("The launcher is missing an original icon frame.")
        if (width or 256) == 256:
            if not frame.startswith(b"\x89PNG\r\n\x1a\n"):
                raise ValueError("Expected a PNG frame for the 256-pixel icon.")
        elif struct.unpack_from("<IiiHH", frame) != (40, width, height * 2, 1, 32):
            raise ValueError("Expected a compatible 32-bit bitmap icon frame.")
        sizes.append(width or 256)
    if sizes != [16, 20, 24, 32, 40, 48, 64, 128, 256]:
        raise ValueError("Unexpected launcher icon sizes.")


def verify(path):
    sidecar = Path(str(path) + ".sha256")
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    if sidecar.read_text(encoding="ascii").split() != [digest, path.name]:
        raise ValueError("The ZIP does not match its SHA-256 sidecar.")

    files = {"preview/NOTICES.txt", "LICENSE", "README.md", "CONTRIBUTING.md", "THIRD-PARTY.md", "app/QuickDrive.ico", "app/StockStageLengths.json", "app/CarSpecs.json",
             "app/QuickDrive.png", "app/MenuMerge.runtimeconfig.json",
             "docs/images/quick-drive.png", "mod/CreatorRallySession/Scripts/main.lua"}
    files.update(p.relative_to(ROOT).as_posix() for p in ROOT.glob("docs/*.md"))
    files.update(f"app/showcases/{name}.{suffix}" for name in ("CastleCreek","ElHabal","Panuco")
                 for suffix in ("photo.jpg","route.png"))
    files.add("app/StandaloneMenu.py")
    pins = json.loads((ROOT / "build/menu-runtime.json").read_text())
    managed = files | {"app/preview.exe", "app/MenuMerge.exe", "Quick Drive.exe", "AppUpdater.exe", RUNTIME}
    managed.update("app/menu-runtime/" + name for name in pins)
    with ZipFile(path) as package:
        service = "providers/contour/"
        raw = package.read(PREFIX + service + "SERVICE-MANIFEST.json")
        if hashlib.sha256(raw).hexdigest() != (ROOT / "build/stage-manager.sha256").read_text().strip():
            raise ValueError("Unexpected Stage Manager inventory")
        manager = json.loads(raw)
        if not manager["provider"]["permanent_uninstall"]:
            raise ValueError("Stage Manager lacks permanent removal")
        managed.add(service + "SERVICE-MANIFEST.json")
        managed.update(service + name for name in manager["files"])
        expected = {PREFIX + name for name in managed | {"PACKAGE-MANIFEST.json"}}
        names = package.namelist()
        if len(names) != len(expected) or set(names) != expected:
            raise ValueError("Unexpected, missing or duplicated ZIP entries: "
                             + str(sorted(set(names) ^ expected)))
        manifest = json.loads(package.read(PREFIX + "PACKAGE-MANIFEST.json"))
        if (manifest["desktop_update"] != 1
                or path.name != f'ACR-Quick-Drive-v{manifest["version"]}-windows.zip'
                or set(manifest["files"]) != managed
                or any(hashlib.sha256(package.read(PREFIX + name)).hexdigest() != sha
                       for name, sha in manifest["files"].items())):
            raise ValueError("The desktop update inventory differs from the package.")
        for name, pin in manager["files"].items():
            if manifest["files"][service + name] != pin:
                raise ValueError(f"Incorrect Stage Manager component {name}")
        for name, pin in pins.items():
            if manifest["files"]["app/menu-runtime/" + name] != pin:
                raise ValueError(f"Incorrect menu component {name}")
        for name in sorted(files):
            source = (ROOT / name).read_bytes()
            if not name.endswith((".ico", ".png", ".jpg")):
                source = source.replace(b"\r\n", b"\n")
            if package.read(PREFIX + name) != source:
                raise ValueError(f"Packaged file differs from checkout: {name}")
        helper = package.read(PREFIX + "app/preview.exe")
        menu = package.read(PREFIX + "app/MenuMerge.exe")
        if not menu.startswith(b"MZ") or menu != (ROOT / "app/MenuMerge.exe").read_bytes():
            raise ValueError("Shared menu builder mismatch")
        if not helper.startswith(b"MZ") or helper != (ROOT / "app/preview.exe").read_bytes():
            raise ValueError("Preview decoder mismatch")
        exe = package.read(PREFIX + "Quick Drive.exe")
        pe = struct.unpack_from("<I", exe, 0x3C)[0]
        if (exe[:2] != b"MZ" or exe[pe:pe + 4] != b"PE\0\0"
                or struct.unpack_from("<H", exe, pe + 4)[0] != 0x8664
                or struct.unpack_from("<H", exe, pe + 24 + 68)[0] != 2):
            raise ValueError("Expected a Windows x64 GUI executable.")
        for script in (ROOT / "app").glob("*.ps1"):
            if script.read_bytes() not in exe:
                raise ValueError(f"Launcher resource differs from checkout: {script.name}")
        verify_icon(exe, package.read(PREFIX + "app/QuickDrive.ico"))
        runtime = package.read(PREFIX + RUNTIME)
        if hashlib.sha256(runtime).hexdigest() != RUNTIME_SHA256:
            raise ValueError("Bundled UE4SS ZIP differs from the release pin.")
        with ZipFile(io.BytesIO(runtime)) as upstream:
            license_text = upstream.read("ue4ss/LICENSE")
            if hashlib.sha256(license_text).hexdigest() != LICENSE_SHA256 or upstream.testzip():
                raise ValueError("UE4SS license or archive failed verification.")
    print(f"Verified {len(expected)} release files and the original UE4SS archive. SHA-256 {digest}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip", type=Path, help="release ZIP with adjacent .sha256 file")
    verify(parser.parse_args().zip)
