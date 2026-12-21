"""Prepare comparison data from the public Contour roads. No game files or telemetry."""
import csv
import hashlib
import json
import math
import sys
from bisect import bisect_left
from pathlib import Path
from zipfile import ZipFile

event = json.loads(Path(__file__).with_name('event.json').read_text(encoding='utf-8'))
if len(sys.argv) != 3:
    raise SystemExit('Usage: python routes.py Contour-Road-Data.zip NEW_DIRECTORY\n' + event['road_data']['url'])
archive, dest = map(Path, sys.argv[1:])
if hashlib.sha256(archive.read_bytes()).hexdigest() != event['road_data']['sha256']:
    raise SystemExit('Wrong road archive. Use ' + event['road_data']['url'])
dest.mkdir(parents=True, exist_ok=False)
with ZipFile(archive) as z:
    (dest/'README.md').write_bytes(z.read('README.md'))
    for stage in event['stages']:
        road = json.loads(z.read(stage['reference_file']))
        stations, points = road['station'], road['centre']
        gates = stage['gates_from_road_origin_m']
        if (len(stations) != len(points) or len(gates) != 4 or stations[0] > gates[0] or
                stations[-1] < gates[-1] or any(a >= b for a,b in zip(stations,stations[1:])) or
                any(a >= b for a,b in zip(gates,gates[1:])) or
                not math.isclose(gates[-1] - gates[0], stage['timed_distance_m'], abs_tol=0.001)):
            raise ValueError('Invalid station data for ' + stage['id'])
        # Keep the original direction and local axes, including start/finish offsets.
        with (dest/(stage['id']+'.csv')).open('x', encoding='utf-8', newline='') as out:
            writer = csv.writer(out)
            writer.writerow(['station_m','from_start_m','local_x_m','local_y_m','local_z_m','gate'])
            for distance in sorted(set(stations + gates)):
                i = bisect_left(stations, distance)
                if stations[i] == distance:
                    point = points[i]
                else:
                    t = (distance-stations[i-1]) / (stations[i]-stations[i-1])
                    point = [a+(b-a)*t for a,b in zip(points[i-1],points[i])]
                label = ['start','split_1','split_2','finish'][gates.index(distance)] if distance in gates else ''
                writer.writerow([round(n,6) for n in [distance,distance-gates[0],*point]]+[label])
        print(stage['id'], len(points), 'source points, 4 gates,', road['frame'])
