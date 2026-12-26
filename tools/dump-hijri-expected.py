#!/usr/bin/env python3
"""Prints every day the Umm al-Qura table covers, as `gy gm gd hy hm hd`, one per line.

Used by tools/test-hijri.mjs to check qml/hijri.js against the source table rather than against
itself.
"""

import sys

try:
    from hijridate import Gregorian
    from hijridate.ummalqura import GREGORIAN_RANGE
except ImportError:
    try:
        from hijri_converter import Gregorian
        from hijri_converter.ummalqura import GREGORIAN_RANGE
    except ImportError:
        sys.exit("Install the table first: pip install hijridate")

from datetime import date, timedelta

start = date(*GREGORIAN_RANGE[0])
end = date(*GREGORIAN_RANGE[1])
day = start
out = sys.stdout
while day <= end:
    h = Gregorian(day.year, day.month, day.day).to_hijri()
    out.write(f"{day.year} {day.month} {day.day} {h.year} {h.month} {h.day}\n")
    day += timedelta(days=1)
