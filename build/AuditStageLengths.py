"""Regenerate the stock distance table and audit legacy custom descriptors.

Development only: run with a prepared Stage Lab checkout and its decoder.
The game installation and the existing descriptors are read-only.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import sys


BUILD = '26756580'


def variant_length(table, row):
    # The serialized float immediately follows the tyre-compound row handle.
    # Earlier handles can vary in number and FTexts can vary in length.
    tire_index = table.names.index('TireCompoundsSets')
    marker = b'\x00\x05' + struct.pack('<ii', tire_index, 0)
    offset = row.find(marker)
    if offset < 0 or row.find(marker, offset + len(marker)) >= 0:
        raise ValueError('Expected one tyre-compound handle')
    compound, number, km = struct.unpack_from('<iif', row, offset + len(marker))
    if not 0 <= compound < len(table.names) or number != 0 or not 0 < km <= 1000:
        raise ValueError('Unexpected variant distance')
    return round(km, 3)


def read_lengths(stage_lab, catalogs):
    sys.path.insert(0, str(stage_lab / 'tools'))
    from host import StageFiles, load_reader, prepare_decoder

    load_reader()
    prepare_decoder()
    from stagegen.build.tables import Table, T_VARIANTS
    from stagegen.extract.iostore import Container
    from stagegen.extract.zen import Package

    game = StageFiles()
    if game.build != BUILD:
        raise ValueError(f'Expected Steam build {BUILD}, found {game.build}')
    table = Table(Package(game.read(T_VARIANTS)))
    stock = {key: variant_length(table, row) for key, row in table.rows}
    if (len(stock) != 60 or stock['WelesS4HafrenSouthFullForward'] != 4.8
            or stock['SwedenS1VargasenFullForward'] != 18.8):
        raise ValueError('Stock stage distance audit failed')

    custom = {}
    tables = {}
    for path in catalogs:
        descriptor = json.loads(path.read_text(encoding='utf-8-sig'))
        provider = descriptor.get('provider', '')
        if (descriptor.get('schema') != 1 or descriptor.get('build') != BUILD
                or Path(provider).name != provider or not provider.endswith('.utoc')):
            continue
        toc = game.paks / '~mods' / provider
        if not toc.is_file() or not toc.with_suffix('.ucas').is_file():
            continue
        digest = hashlib.sha256(toc.read_bytes()).hexdigest()
        if digest != descriptor.get('sha256', '').lower():
            continue
        if digest not in tables:
            archive = Container(str(toc))
            tables[digest] = Table(Package(archive.read(T_VARIANTS)))
        table = tables[digest]
        for entry in descriptor['stages']:
            key = entry['id']
            row = table.row(key)
            custom.setdefault(digest, {})[key] = variant_length(table, row)
    return stock, custom


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stage-lab', type=Path, required=True)
    parser.add_argument('--catalogs', type=Path, help='Local descriptor directory')
    parser.add_argument('--stock-output', type=Path)
    parser.add_argument('--custom-output', type=Path)
    args = parser.parse_args()
    if not (args.stock_output or args.custom_output):
        parser.error('Specify at least one output file')
    catalogs = sorted(args.catalogs.glob('*.json')) if args.catalogs else []
    stock, custom = read_lengths(args.stage_lab.resolve(), catalogs)
    for output, data in ((args.stock_output, stock), (args.custom_output, custom)):
        if output:
            temp = output.with_suffix('.tmp')
            temp.write_text(json.dumps(data, indent=2, sort_keys=True) + '\n', encoding='utf-8')
            temp.replace(output)
    print(f'Read {len(stock)} stock and {sum(map(len, custom.values()))} custom stage distances.')


if __name__ == '__main__':
    main()
