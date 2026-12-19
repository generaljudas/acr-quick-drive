"""Prepare the private menu interpreter at package time. No runtime downloads."""
import hashlib
import io
import json
from pathlib import Path
from urllib.request import urlopen
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
DEST = HERE.parent / "app/menu-runtime"
FILES = json.loads((HERE / "menu-runtime.json").read_text())
SOURCE = ("https://raw.githubusercontent.com/generaljudas/contour-track-painter/"
          "c33ab577f1717d331ee380a2dc86c6e23a8af4c3/app/engine/remixer/")
PYTHON = "https://www.python.org/ftp/python/3.12.10/python-3.12.10-embed-amd64.zip"
KRAKEN = ("https://files.pythonhosted.org/packages/8c/91/f9ae2e64a91fb6fc1a53258f2bf30923839c854e30b3e007f5891452233d/"
          "kraken_decompressor-0.2.1-cp312-cp312-win_amd64.whl")
SDIST = "https://files.pythonhosted.org/packages/d9/48/c409d46a4d9e96abea4d30482f7f841496667f5da86ac6550a157886a202/"


def download(url, digest):
    with urlopen(url, timeout=60) as response:
        data = response.read()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"Unexpected download from {url}")
    return data


def prepare():
    archives = {}
    for name, digest in FILES.items():
        path = DEST / name
        if path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest() == digest:
            continue
        if name.endswith(".tar.gz"):
            data = download(SDIST + name, digest)
        elif name.startswith(("stagegen/", "LICENSES/")) or name == "LICENSE":
            data = download(SOURCE + name, digest)
        else:
            url, pin = ((KRAKEN, "98c568aeb6ef7e59e14ea0759557590b5ee7a5520629aaf07201325af01c257b")
                        if name.startswith("kraken_") else
                        (PYTHON, "4acbed6dd1c744b0376e3b1cf57ce906f9dc9e95e68824584c8099a63025a3c3"))
            if url not in archives:
                archives[url] = ZipFile(io.BytesIO(download(url, pin)))
            data = archives[url].read(name)
        if hashlib.sha256(data).hexdigest() != digest:
            raise ValueError(f"Unexpected menu dependency {name}")
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)


if __name__ == "__main__":
    prepare()
