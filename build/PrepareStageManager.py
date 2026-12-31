"""Assemble the offline Stage Manager from pinned public Contour inputs."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
from urllib.request import Request, urlopen
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / ".work" / "StageManager"
REPO = "generaljudas/contour-track-painter"
BASE = "Contour-0.3.10-windows"
ARCHIVE = f"https://github.com/{REPO}/releases/download/v0.3.10/{BASE}.zip"
ARCHIVE_SHA = "9122e381dc216c84273c19c5e4fd01f3cc5d74bd2b9e37fc64e6901167bf0f87"
REV = "487e815eebd00f70a24496bd8573a58b00869cc2"
SERVICE_FILES = {
    "stage_management.py": "e225705b8196ed393fd0b53ab525fa5003c99bad6213af9d0d16c9ffb37b11cc",
    "loading_screens.py": "f97365a050967f39d6c7e554201b2145829a690919950d7d0c82aadb01074894",
    "new_stage_menu.py": "c1d9eb4926fe2cfd23449bf9a2ca1cd225dd59de946f4ed87b209559bbed85c6",
}
MODULES = {"application", "assets", "bootstrap", "imported_track", "loading_photo",
           "loading_screens", "new_stage_menu", "painter", "project", "stage_management_menu"}
PROVIDER = dict(format="acr-stage-manager-provider/1", id="contour-lidar", version="1.0.0-preview.9",
                permanent_uninstall=True, protocol="contour-stage-management/1",
                python="runtime/python/python.exe", script="stage_management.py")


def checked_input(folder, url, expected):
    path = folder / url.rsplit("/", 1)[1]
    if not path.exists():
        with urlopen(Request(url, headers={"User-Agent": "Quick-Drive-build"}), timeout=180) as response:
            with path.open("xb") as target:
                shutil.copyfileobj(response, target)
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    if digest.hexdigest() != expected:
        raise ValueError("Unexpected Contour input: " + path.name)
    return path


def member(name):
    # Keep the updater's temporary paths short on Windows. The embedded
    # interpreter already includes its own directory on its isolated path.
    prefix = "runtime/python/Lib/site-packages/"
    if name.startswith(prefix):
        rest = name[len(prefix):]
        package = rest.split("/", 1)[0]
        if package in ("numpy", "numpy.libs", "scipy", "scipy.libs", "PIL") or (
                package.startswith(("numpy-", "scipy-", "pillow-")) and package.endswith(".dist-info")):
            return "runtime/python/" + rest
    elif (name in {"LICENSE", "docs/licensing.md"} or name.startswith(("runtime/", "engine/"))
          or (name.endswith(".py") and name[:-3] in MODULES)):
        return name


def encoded(data):
    return (json.dumps(data, sort_keys=True, indent=2) + "\n").encode()


def prepare(folder):
    archive = checked_input(folder, ARCHIVE, ARCHIVE_SHA)
    sources = folder / REV
    sources.mkdir(exist_ok=True)
    scripts = {
        name: checked_input(sources, f"https://raw.githubusercontent.com/{REPO}/{REV}/app/{name}", digest)
        for name, digest in SERVICE_FILES.items()
    }
    files = {}

    def write(name, raw):
        path = DEST / name
        if name in files or DEST.resolve() not in path.resolve().parents:
            raise ValueError("Invalid service path: " + name)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(raw)
        files[name] = hashlib.sha256(raw).hexdigest()

    with ZipFile(archive) as package:
        for info in package.infolist():
            if info.is_dir() or not info.filename.startswith(BASE + "/"):
                continue
            name = member(info.filename[len(BASE) + 1:])
            if name and name not in scripts:
                write(name, package.read(info))
    for name, script in scripts.items():
        write(name, script.read_bytes())
    write("provider.json", encoded(PROVIDER))
    manifest = encoded(dict(format="acr-stage-manager-package/1", provider=PROVIDER, files=files))
    (DEST / "SERVICE-MANIFEST.json").write_bytes(manifest)
    print("Prepared Stage Manager", PROVIDER["version"], len(files), hashlib.sha256(manifest).hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inputs", type=Path, help="Reuse verified Contour ZIP and source downloads")
    args = parser.parse_args()
    with TemporaryDirectory() as scratch:
        prepare(args.inputs or Path(scratch))
