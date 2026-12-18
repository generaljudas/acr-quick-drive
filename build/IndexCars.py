"""Audit stock car specs and image ranges for the supported build."""
import argparse
import json
from pathlib import Path
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from IndexPreviews import entry, ROOT, BUILD


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stage-lab', required=True, type=Path)
    args = parser.parse_args()
    sys.path.insert(0, str(args.stage_lab.resolve() / 'tools'))
    from host import StageFiles, load_reader, prepare_decoder
    load_reader()
    prepare_decoder()
    from stagegen.build.tables import Table
    from stagegen.extract.zen import Package
    game = StageFiles()
    if game.build != BUILD:
        raise ValueError('Unexpected Steam build')

    def package(name):
        return Package(game.read('acr/Content/Data/Database/Main/CarSelection/DT_'+name+'.uasset'))

    cars = Table(package('Cars'))
    groups = Table(package('CarsClasses'))
    classes = {k: groups.names[struct.unpack_from('<I', row, 20)[0]] for k, row in groups.rows}
    angles = package('SteeringAngles')
    textures = package('CarsTextures')

    def fixed(pkg, stride):
        data = pkg.export_bytes(pkg.exports[0])
        count, = struct.unpack_from('<I', data, 10)
        assert len(data) == 14 + count * stride
        for pos in range(14, len(data), stride):
            yield pkg.names[struct.unpack_from('<I', data, pos)[0]], struct.unpack_from('<I', data, pos+10)[0]

    steering = dict(fixed(angles, 41))
    images = {k: textures.names[i].replace('/Game/', 'acr/Content/')+'.uasset'
              for k, i in fixed(textures, 30)}
    rows = {}
    for key, row in cars.rows:
        def mark(name):
            return row.index(b'\x00\x05'+struct.pack('<II', cars.names.index(name), 0))

        def ref(name):
            return cars.names[struct.unpack_from('<I', row, mark(name)+10)[0]]

        first, last, year, cc, hp, torque, weight = struct.unpack_from('<6if', row, mark('EngineTypes')-28)
        power_rpm, torque_rpm = struct.unpack_from('<ii', row, mark('CarsTextures')-8)
        difficulty, = struct.unpack_from('<I', row, mark('CarsClasses')+18)
        cls = ref('CarsClasses')
        assert 1900 < year < 2100 and 0 < hp < 1500 and 0 < difficulty <= 10
        assert ref('Liveries') == key and 0 < steering[ref('SteeringAngle')] <= 2000
        rows[key] = dict(year=year, first=first, last=last, cc=cc, hp=hp, torque=torque, kg=int(weight),
                         powerRpm=power_rpm, torqueRpm=torque_rpm, engine=ref('EngineTypes'),
                         position=ref('EnginePositions'), induction=ref('Inductions'), drive=ref('WheelDrives'),
                         gears=ref('GearsTypes'), steering=steering[ref('SteeringAngle')],
                         group=classes[cls], category=cls, difficulty=difficulty,
                         image=entry(game, key+'.car', images[ref('CarsTextures')], Package))
    assert len(rows) == 20
    lines = [rows[key].pop('image') for key in sorted(rows)]
    (ROOT / 'preview/cars.txt').write_text('\n'.join(lines)+'\n', encoding='ascii', newline='\n')
    (ROOT / 'app/CarSpecs.json').write_text(json.dumps(rows, indent=2, sort_keys=True)+'\n',
                                            encoding='ascii', newline='\n')


if __name__ == '__main__':
    main()
