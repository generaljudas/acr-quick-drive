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
REV = "f292f8973f472ad9272bd56329ef258457d56587"
SERVICE = f"https://raw.githubusercontent.com/{REPO}/{REV}/app/stage_management.py"
SERVICE_SHA = "37484b28af80a849c0dc71450d1dd0eef8fae0700271e8e84709f57f5ef7129d"
MODULES = {"application", "assets", "bootstrap", "imported_track", "loading_photo",
           "loading_screens", "new_stage_menu", "painter", "project", "stage_management_menu"}
PROVIDER = dict(format="acr-stage-manager-provider/1", id="contour-lidar", version="1.0.0-preview.8",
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
    script = checked_input(folder, SERVICE, SERVICE_SHA)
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
            if name:
                write(name, package.read(info))
    write("stage_management.py", script.read_bytes())
    write("provider.json", encoded(PROVIDER))
    manifest = encoded(dict(format="acr-stage-manager-package/1", provider=PROVIDER, files=files))
    (DEST / "SERVICE-MANIFEST.json").write_bytes(manifest)
    print("Prepared Stage Manager", PROVIDER["version"], len(files), hashlib.sha256(manifest).hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inputs", type=Path, help="Reuse verified Contour ZIP and stage_management.py downloads")
    args = parser.parse_args()
    with TemporaryDirectory() as scratch:
        prepare(args.inputs or Path(scratch))
