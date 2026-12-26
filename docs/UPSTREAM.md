# What this repository changes, and what it did not write

Kheet Island is a fork of **[Alnyz/dynamic-island](https://github.com/Alnyz/dynamic-island)**, MIT,
by Alnyz. The island itself, its QML, its C++ sources, its themes, its tests and its settings window
are their work. We ported it, and this file lists every change so a reader can tell the two apart.

Forked from commit `c99d20e9ae28b5b3bf8225d5fb93775c493ae28c` (2026-12-24), the tip of `main` at the
time.

The MIT licence text is unchanged and their copyright line is kept, first, in `LICENSE`.

## What we changed

### Installing and running

| File | What it does now |
| --- | --- |
| `install.sh` | Rewritten. Downloads a prebuilt release from GitHub instead of building on the user's machine, so no compiler, no `base-devel`, no root. Checks the release checksum, checks with `ldd` that every library the binary links is present and names the exact pacman package when one is not, then installs to `~/.local`. `--uninstall` removes everything it installed; `--keep-settings` keeps the user's own data. Upstream's version installed packages with `sudo`. |
| launcher (written by `install.sh` to `~/.local/bin/kheet-island`) | New. `start`, `stop`, `toggle`, `restart`, `status`, `settings`, `run`, `version`. Ignores zombies, so a killed process that has not been reaped cannot make `toggle` think the island is still running. |
| `data/dynamic-island.desktop.in` | Arabic name, our icon, `Exec` through the launcher. |
| `data/dynamic-island.svg` | New icon. |
| `.github/workflows/release.yml` | New. Builds in an `archlinux:latest` container on a tag, runs the tests, and attaches `kheet-island-x86_64.tar.gz` and its checksum to the release. |

### Arabic and right to left

| File | What it does now |
| --- | --- |
| `qml/Tr.qml` | New singleton. Owns the language setting (`general/language` in the island's own config), the Hijri switch and the digits switch, and looks Arabic up for every label. Changing the language re-evaluates the labels at once. |
| `qml/i18n-ar.js` | New. The Arabic dictionary: 306 strings, keyed by the English they replace. A missing key falls back to English. |
| 24 QML files | 307 visible strings wrapped in `Tr.t("…")`. |
| `qml/Main.qml`, `qml/SettingsWindow.qml` | `LayoutMirroring` follows the language, so the layout itself flips. |
| `qml/HomePanel.qml`, `qml/ClipboardTab.qml` | The three places that placed things with plain `x` arithmetic, rewritten to measure both ends so they work either way: the clock between the tabs and the buttons, the `⋯` menu under the tabs, and the clipboard's list and preview columns. |
| `qml/SettingsWindow.qml` | General page: language, Hijri date, Arabic digits. |
| `src/main.cpp` | Reads the language before the QML loads, so the first frame already has the right locale and direction, and hands the config path to `Tr`. |

### The Hijri date

| File | What it does now |
| --- | --- |
| `qml/hijri.js` | New. Umm al-Qura conversion from the published month table (1343–1500 AH), with the arithmetic calendar only outside it. |
| `tools/gen-hijri-table.py` | New. Generates `qml/hijri.js` from the table shipped by `hijridate`/`hijri-converter`, the same data ICU carries. |
| `tools/test-hijri.mjs`, `tools/dump-hijri-expected.py` | New. Compares the converter against the source table for all 55,991 days it covers, both directions, plus month lengths and the edges. |
| `qml/MonthCalendar.qml` | Month name from the locale instead of a hardcoded English array; the Hijri month(s) the Gregorian month covers; Arabic weekday letters in a right-to-left layout. |
| `qml/HomePanel.qml` | The Hijri date beside the Gregorian one on the panel's date line. |

### The Overview tab

A new tab, written here: three cards on this machine's own numbers, the next prayer with the Hijri
date, and the weather or what is playing.

| File | What it does |
| --- | --- |
| `qml/OverviewTab.qml` | New. The tab itself: one card across the top for the machine (a ring for the CPU, its history as a sparkline, and rows for memory, the GPU and the disk), then the prayer and the weather side by side under it. Loaded behind a `Loader` that is only active while the tab is open, so its timer and its reads of `/proc` stop with it. |
| `qml/Card.qml` | New. The card the tab is built from: one radius scale, a two-layer shadow drawn as rounded rectangles rather than a shader (this APU has no room for a blur per card), the header row that mirrors with the language, and a `minHeight` so a card can be given a height and place its content inside it. |
| `qml/Motion.qml` | New singleton. Four durations and four curves in one place, so the ring's sweep, the state layer and the panel all move at the same speed. |
| `qml/HomePanel.qml` | A `نظرة` tab after `الرئيسية`, and the `Loader` that builds it. |
| `qml/Tr.qml`, `qml/i18n-ar.js` | `Tr.fill(pattern, value)`, and the tab's 21 new strings. |
| `tests/tst_overview.qml` | New. Seven checks: the three cards exist, the numbers format in both languages, the Hijri date and the countdown are right, the weather card shows the weather when nothing is playing, and the tab's timer is off while the tab is hidden. |

The design was read from [caelestia](https://github.com/caelestia-kde/caelestia) (GPL-3.0-or-later)
and written again here. No code was copied and no file was translated: [CAELESTIA.md](CAELESTIA.md)
records which of their files were read, what was taken from the reading and what was not.

### Two things that cost us a night

Both are in the port on purpose, with the reason written next to the code:

- **The card surface is a dark base with the accent as a tint.** `cardSurface()` in `qml/logic.js`
  keeps the island's base colour and mixes at most a fifth of the wanted colour into it, so a bright
  accent or cover colour cannot make the card lighter than the island under it and read as a wash
  on a bright wallpaper. Used by `ownColors()` for solid cards and alternate surfaces.

  The trap, because whoever reads this next will walk into it: **on glass the card is already a
  tint.** A glass card is a thin layer of its colour (alpha 0.09) over the island's own base, which
  is exactly the "dark base, colour as a tint" the rule asks for. Running the guard on it as well
  tints it twice, and a glass card set to red comes out dark red instead of a red wash. So the
  guard applies to solid cards only and the glass path is left as upstream wrote it. Upstream's
  `test_own_colours` caught this when we got it wrong; the test was right and the code was not.
- **Media icons are asked for by their `-symbolic` name.** `qml/GlyphIcon.qml` maps the media and
  audio names to the symbolic variant when it falls back to the icon theme, because a theme draws
  the plain name as a solid disc. The island's own bundled icons were already outlines.

- **Bidi is not the application's layout direction, and a Row is not a fix by itself.** Two
  things measured on Qt 6.12 while a line in the Overview tab was reported as reading backwards,
  and both are worth knowing before anyone "fixes" a line that is already right:
  1. `QGuiApplication::setLayoutDirection(Qt::RightToLeft)`, which `src/main.cpp` sets for Arabic,
     does not change the paragraph direction of a `Text` string like `17 رجب 1448` or
     `1 ساعة 35 دقيقة`. The same page rendered with the application direction set to RTL and to LTR
     came out byte-identical (same md5). What decides the order is the string's own first strong
     character, so an Arabic-first string is laid out right to left either way.
  2. A single `Text` and a `Row` of the same parts with `layoutDirection: Qt.RightToLeft` lay these
     two lines out identically. Splitting a string into parts is still worth doing when a unit or a
     number would otherwise be reordered inside one run (that is why the memory value in
     `qml/OverviewTab.qml` is a row of its own texts), but it changes nothing for a date or a
     duration that is already all-Arabic.
  The way to settle a report like this is to measure: render at 3x, take the ink columns, and use
  the width of a group to name the token (a four-digit year is about twice as wide as a two-digit
  day). Reading a 400px thumbnail is how the line gets reported as backwards when it is not.

## What we did not touch

The island's behaviour, its C++ backends, its themes, its shaders and its own test suite are
upstream's, apart from the four lines in `src/main.cpp` and the layout fixes listed above. When
upstream changes something, it should merge cleanly into the files we did not edit.

## Keeping up with upstream

```sh
git remote add upstream https://github.com/Alnyz/dynamic-island.git
git fetch upstream && git merge upstream/main
```

The files we rewrote (`install.sh`, `qml/Tr.qml`, `qml/i18n-ar.js`, `qml/hijri.js`) are ours to
resolve; the rest is theirs.
