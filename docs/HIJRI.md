# The Hijri date, on the Umm al-Qura table

The island shows the Hijri date from the **Umm al-Qura** calendar, the one Saudi Arabia uses for
civil dates, not from the arithmetic (tabular) Islamic calendar that most libraries fall back to.
The difference matters: the tabular calendar drifts and is often a day, sometimes two, away from
the date people in the Gulf actually see on their calendars.

## Why it is a table and not a formula

A Hijri month begins when the new moon is sighted over Mecca, so month lengths cannot be computed
from arithmetic: they are announced, then published. The Umm al-Qura calendar publishes a table of
month starts for every month from 1343 AH to 1500 AH, which is what `qml/hijri.js` carries.

The table in this repository is generated from the same data ICU ships (`hijridate`, formerly
`hijri-converter`), so the island agrees with the rest of the system.

## Coverage

| | |
| --- | --- |
| Hijri | 1343-01-01 to 1500-12-29/30 |
| Gregorian | 1924-08-01 to 2077-11-16 |

Outside that range `toHijri()` answers from the arithmetic calendar and sets `exact: false`. Nothing
in the interface shows the difference today; the flag is there so it can.

A handful of months in the table's earliest years are 28 or 31 days long, and five years come out
at 353 or 356 days. Those are in the printed calendar as published (1401 AH is a known 353 day
year). They are kept as they are rather than corrected, because the point is to agree with the
published calendar, not with astronomy.

## Regenerating and checking

```sh
pip install hijridate
./tools/gen-hijri-table.py     # rewrites qml/hijri.js from the table
node tools/test-hijri.mjs      # compares every day, both directions
```

The test walks all 55,991 days the table covers, converts each one both ways, checks every month
length, and checks the edges: a date before the table, a date after it, impossible Hijri dates
(`month 13`, `day 31`), and the Arabic and Latin digit formats.
