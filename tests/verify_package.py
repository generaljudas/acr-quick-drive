"""Check a public Quick Drive Windows release against its source checkout."""
import argparse
import hashlib
import io
from pathlib import Path
import struct
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
PREFIX = "ACR-Quick-Drive/"
RUNTIME = "runtime/ue4ss/UE4SS_v3.0.1-1208-g6f8dc3cc.zip"
RUNTIME_SHA256 = "899b6dbe84539c0b19d5ef08eb3a6e99e2195ebc0706baf24fe5799e3a6888f8"
LICENSE_SHA256 = "99e1d8f8b7cb68e8b2313380ae3b0c8115e39dfbc443fcf21fd67ab74ce1d57e"


def verify(path):
    sidecar = Path(str(path) + ".sha256")
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    if sidecar.read_text(encoding="ascii").split() != [digest, path.name]:
        raise ValueError("The ZIP does not match its SHA-256 sidecar.")

    files = {"README.md", "CONTRIBUTING.md", "THIRD-PARTY.md", "app/StockStageLengths.json",
             "mod/CreatorRallySession/Scripts/main.lua"}
    for pattern in ("app/*.ps1", "docs/*.md"):
        files.update(p.relative_to(ROOT).as_posix() for p in ROOT.glob(pattern))
    if (ROOT / "LICENSE").is_file():
        files.add("LICENSE")
    expected = {PREFIX + name for name in files | {"Quick Drive.exe", RUNTIME}}
    with ZipFile(path) as package:
        names = package.namelist()
        if len(names) != len(expected) or set(names) != expected:
            raise ValueError("Unexpected, missing or duplicated ZIP entries: "
                             + str(sorted(set(names) ^ expected)))
        for name in sorted(files):
            if package.read(PREFIX + name) != (ROOT / name).read_bytes().replace(b"\r\n", b"\n"):
                raise ValueError(f"Packaged file differs from checkout: {name}")
        exe = package.read(PREFIX + "Quick Drive.exe")
        pe = struct.unpack_from("<I", exe, 0x3C)[0]
        if (exe[:2] != b"MZ" or exe[pe:pe + 4] != b"PE\0\0"
                or struct.unpack_from("<H", exe, pe + 4)[0] != 0x8664
                or struct.unpack_from("<H", exe, pe + 24 + 68)[0] != 2):
            raise ValueError("Expected a Windows x64 GUI executable.")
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
