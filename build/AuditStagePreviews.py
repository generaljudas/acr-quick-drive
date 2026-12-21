"""Development-only stage preview experiment. Never distribute the local output."""
import argparse
import json
from pathlib import Path
import struct
import sys
import time

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
BUILD = '26756580'
CACHE = ROOT / '.local' / 'stage-previews' / BUILD


def variant_paths(variants, textures):
    # Fixed 30-byte records on this build. The general table heuristic splits
    # one Welsh elevation row and combines two Swedish lobby rows.
    raw = textures.pk.export_bytes(textures.pk.exports[0])
    count, = struct.unpack_from('<I', raw, textures.count_off)
    records = raw[textures.count_off + 4:]
    if len(records) != 30 * count:
        raise ValueError('Unexpected texture table layout')
    lookup = {}
    for key, n, header, path, p, obj, o, tail in struct.iter_unpack('<IIHIIIII', records):
        name, asset = textures.names[key], textures.names[path]
        if (n or p or o or tail or header != 0x300 or name in lookup
                or not asset.startswith('/Game/Data/UITextures/')
                or asset.split('/')[-1] != textures.names[obj]):
            raise ValueError(f'Unexpected texture record {name}')
        lookup[name] = 'acr/Content/' + asset[6:] + '.uasset'

    marker = b'\x00\x05' + struct.pack('<II', variants.names.index('TracksTextures'), 0)
    for variant, row in variants.rows:
        handles = row.split(marker)[1:]
        if len(handles) != 4:
            raise ValueError(f'Unexpected texture references for {variant}')
        photo, lobby, route, profile = [
            lookup[variants.names[struct.unpack_from('<I', part)[0]]] for part in handles
        ]
        if '/TracksImages/' not in photo or '/Tracks/Tracks/' not in route:
            raise ValueError(f'Unexpected preview references for {variant}')
        yield variant, (photo, route, profile)


def read_texture(data, package):
    # Single inline mip on the supported build. Only decode the audited
    # formats and dimensions, never arbitrary image paths from descriptors.
    w, h, depth = struct.unpack_from('<III', data, len(data) - 28)
    fmt = package.names[1]
    if depth != 1 or not 0 < w <= 3600 or not 0 < h <= 1800:
        raise ValueError(f'Unexpected texture dimensions {w}x{h}')
    if fmt == 'PF_B8G8R8A8':
        size, decoder = w * h * 4, ('raw', 'BGRA')
    else:
        size = ((w + 3) // 4) * ((h + 3) // 4) * 16
        decoder = ('bcn', {'PF_BC7': (7, 'BC7'), 'PF_DXT5': (3, 'DXT5')}[fmt])
    start = len(data) - 28 - size
    if not package.header_size < start < package.header_size + 256:
        raise ValueError(f'Unsupported texture layout for {package.name}')
    return Image.frombytes('RGBA', (w, h), data[start:-28], *decoder)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stage-lab', type=Path, required=True)
    args = parser.parse_args()
    sys.path.insert(0, str(args.stage_lab.resolve() / 'tools'))
    from host import StageFiles, load_reader, prepare_decoder
    load_reader()
    prepare_decoder()
    from stagegen.build.tables import Table, T_VARIANTS
    from stagegen.extract.zen import Package

    started = time.monotonic()
    game = StageFiles()
    if game.build != BUILD:
        raise ValueError(f'Expected build {BUILD}, found {game.build}')
    variants = Table(Package(game.read(T_VARIANTS)))
    textures = Table(Package(game.read(T_VARIANTS.replace('DT_TracksVariants', 'DT_TracksTextures'))))
    stages = dict(variant_paths(variants, textures))
    catalog = json.loads((ROOT / 'app' / 'StockStageLengths.json').read_text())
    if stages.keys() != catalog.keys() or len(stages) != 60:
        raise ValueError('Catalog mismatch')
    for i, name in enumerate(('photo', 'route', 'profile')):
        paths = {row[i] for row in stages.values()}
        if not paths.issubset(game.index):
            raise ValueError(f'Missing {name} assets')
        print(f'{len(paths)} distinct {name} references', flush=True)

    CACHE.mkdir(parents=True, exist_ok=True)
    for key, (photo, route, _) in stages.items():
        for path, suffix, bounds in [(photo, 'photo', (900, 360)), (route, 'route', (600, 600))]:
            data = game.read(path)
            image = read_texture(data, Package(data))
            image.thumbnail(bounds, Image.Resampling.LANCZOS)
            if not image.getbbox():
                raise ValueError(f'Empty {suffix} for {key}')
            image.save(CACHE / f'{key}.{suffix}.png')
        print(key, flush=True)
    print(f'{len(stages)} pairs in {time.monotonic() - started:.1f}s')


if __name__ == '__main__':
    main()
