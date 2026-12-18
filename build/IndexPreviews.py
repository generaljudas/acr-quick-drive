"""Generate build-specific read ranges and checksums. Do not ship game pixels."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from AuditStagePreviews import variant_paths, ROOT, BUILD


def entry(game, key, path, Package):
    c, index = game.index[path]
    assert Path(c.ucas).name == "pakchunk1-Windows.ucas" and c.block_size == 65536
    data = game.read(path)
    package = Package(data)
    fmt = package.names[1]
    # First inline mip follows the pixel format string and mip metadata.
    pos = data.index(fmt.encode() + b'\0', package.header_size)
    w, h = struct.unpack_from('<II', data, pos - 16)
    start = pos + len(fmt) + 13
    assert fmt in ('PF_BC7', 'PF_DXT5', 'PF_B8G8R8A8') and 0 < w <= 3600 and 0 < h <= 1800
    size = w*h*4 if fmt == 'PF_B8G8R8A8' else ((w+3)//4)*((h+3)//4)*16
    assert struct.unpack_from('<III', data, start+size) == (w, h, 1), (key, w, h, start, fmt)
    offset = c.offlen[index][0] + start
    blocks = c.blocks[offset//65536:(offset+size+65535)//65536]
    digest = hashlib.sha256()
    lengths = []
    with open(c.ucas, 'rb') as f:
        f.seek(blocks[0].offset)
        for b in blocks:
            assert f.tell() == b.offset and c.methods[b.method] in ('None', 'Oodle')
            digest.update(f.read(b.csize))
            lengths.append(f'{b.csize}:{b.usize}:{b.method}')
            f.seek((-b.csize) % 16, 1)
    return ' '.join(map(str, [key, fmt, w, h, blocks[0].offset, offset % 65536, digest.hexdigest(), *lengths]))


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
    game = StageFiles()
    if game.build != BUILD:
        raise ValueError('Unexpected Steam build')
    variants = Table(Package(game.read(T_VARIANTS)))
    textures = Table(Package(game.read(T_VARIANTS.replace('DT_TracksVariants', 'DT_TracksTextures'))))
    stages = dict(variant_paths(variants, textures))
    assert stages.keys() == json.loads((ROOT / 'app/StockStageLengths.json').read_text()).keys()
    rows = []
    for key, (photo, route, _) in sorted(stages.items()):
        rows.append(entry(game, key+'.photo', photo, Package))
        rows.append(entry(game, key+'.route', route, Package))
    (ROOT / 'preview/stock.txt').write_text('\n'.join(rows)+'\n', encoding='ascii', newline='\n')


if __name__ == '__main__':
    main()
