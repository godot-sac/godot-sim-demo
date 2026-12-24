"""Writes tests/sun_moon.json: sun and moon positions from PyEphem (MIT, `pip install ephem`; development only) as the
reference for demo/sun_moon.gd. Usage: python tools/sun_moon_golden.py"""
import json
import math
from datetime import datetime, timedelta, timezone
from pathlib import Path

import ephem

PLACES = [(41.02, 29.05), (69.65, 18.96), (-33.86, 151.21), (0.0, 0.0)]


def seen(body, observer):
    """With refraction above the horizon only: PyEphem's formula gives degrees of it far below."""
    observer.pressure, observer.temp = 0, 10
    b = body(observer)
    if b.alt > 0:
        observer.pressure = 1010
        b = body(observer)
    return b


rows = []
for k, (lat, lon) in enumerate(PLACES):
    for i in range(60):
        t = datetime(2024, 1, 1, tzinfo=timezone.utc) + timedelta(days=61.3 * i + k, hours=7.7 * i)
        o = ephem.Observer()
        o.lat, o.lon, o.elevation = math.radians(lat), math.radians(lon), 0
        o.date = t.replace(tzinfo=None)
        sun, moon = seen(ephem.Sun, o), seen(ephem.Moon, o)
        rows.append([int(t.timestamp()), lat, lon] + [round(v, 4) for v in (
            math.degrees(sun.az), math.degrees(sun.alt), math.degrees(moon.az), math.degrees(moon.alt),
            moon.phase / 100)])
out = Path(__file__).resolve().parent.parent / "tests" / "sun_moon.json"
out.write_text("[\n" + ",\n".join(json.dumps(r) for r in rows) + "\n]\n", encoding="utf-8", newline="\n")
print(f"{out.name}: {len(rows)} rows")
