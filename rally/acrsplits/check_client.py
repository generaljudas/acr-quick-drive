"""Offline checks against a patched ACR Splits checkout. No account, game or uploads."""
import io
import json
import re
import struct
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
EVENT = json.loads((HERE / 'event.json').read_text(encoding='utf-8'))
CATALOG = json.loads((HERE / 'catalog-additions.json').read_text(encoding='utf-8'))
if len(sys.argv) != 2:
    raise SystemExit('Usage: python check_client.py PATH_TO_PATCHED_ACR_SPLITS')
SOURCE = Path(sys.argv.pop()).resolve()
sys.path.insert(0, str(SOURCE))
from records import app
from records.inspect_save import inspect


def string(s):
    return struct.pack('<i', len(s) + 1) + s.encode('ascii') + b'\0'


def report(stage=None, car='SubaruImprezaS3'):
    payload = b''
    if stage:
        payload = string('DefaultFreePractice') + struct.pack('<i', 1) + string(stage)
        payload += struct.pack('<ii', 1, 1) + string(car) + struct.pack('<i', 4)
        for gate in range(4):
            payload += struct.pack('<iff', gate, gate * 100, 100 if gate else 0)
        payload += struct.pack('<f8sq', 5, bytes(8), 639334080000000000)
    return inspect(b'GVASPlayerSaveGameData\0' + struct.pack('<i', len(payload)) + payload)


class ClientTest(unittest.TestCase):
    def test_catalog_and_links(self):
        self.assertEqual([x['id'] for x in CATALOG], [x['id'] for x in EVENT['stages']])
        src = (SOURCE/'records/app.py').read_text(encoding='utf-8')
        cs = (SOURCE/'records/desktop/Program.cs').read_text(encoding='utf-8')
        selectors = [re.search(r're.fullmatch\(r"([^"]*Wrcg[^"]*)", stage\)', src)[1],
                     re.search(r'Regex.IsMatch\(stage, @"([^"]*Wrcg[^"]*)"', cs)[1]]
        for row in CATALOG:
            self.assertEqual(app.stage_catalog()[row['id'].casefold()]['name'], row['name'])
            for pattern in selectors:
                self.assertTrue(re.fullmatch(pattern, row['id']))
                self.assertFalse(re.fullmatch(pattern, row['id'].replace('Forward', 'Reverse')))
                self.assertFalse(re.fullmatch(pattern, 'ContourLidarffffffffffffFullForward'))

    def attempt(self, stage, *, observe=True, stale=False, wrong_car=False):
        with tempfile.TemporaryDirectory() as tmp, redirect_stdout(io.StringIO()):
            root = Path(tmp)
            app.write_json(root/'stages.json', app.read_json(SOURCE/'records/stages.json'))
            with patch.object(app, 'ROOT', root), patch.object(app, 'request_json', side_effect=AssertionError('Offline only')):
                engine = app.Engine(root, monitor=False)
                engine.report = report(stage if stale else None)
                (root/'save-reports').mkdir()
                engine.report_path = root/'save-reports/baseline.json'
                app.write_json(engine.report_path, engine.report)
                for clock in ([0] if observe else []) + [250, 300000]:
                    engine.tick(dict(clock_ms=clock, car='SubaruImprezaS3', track_label='Fixture',
                                     player='Fixture'), clock/1000)
                engine.recorder.close('fixture')
                engine.report = report(stage, 'Peugeot206' if wrong_car else 'SubaruImprezaS3')
                engine.reconcile()
                engine.reconcile()
                return engine.items

    def test_fresh_results_and_penalties(self):
        for s in EVENT['stages']:
            with self.subTest(stage=s['id']):
                items = self.attempt(s['id'])
                self.assertEqual(len(items), 1)
                row = items[0]
                self.assertEqual(row['stage_game_id'], s['id'])
                self.assertEqual(row['stage'], s['name'])
                self.assertEqual((row['raw_time_ms'], row['penalty_ms'], row['official_time_ms']),
                                 (300000, 5000, 305000))
                self.assertTrue(row['can_publish'])
                self.assertFalse(row['publication_status'])

    def test_rejections(self):
        stage = EVENT['stages'][0]['id']
        self.assertFalse(self.attempt(stage, observe=False)[0]['can_publish'])
        self.assertFalse(self.attempt(stage, stale=True))
        self.assertFalse(self.attempt(stage, wrong_car=True))
        self.assertFalse(self.attempt(stage.replace('Forward', 'Reverse')))
        self.assertFalse(self.attempt('ContourLidarffffffffffffFullForward'))


if __name__ == '__main__':
    unittest.main(verbosity=2)
