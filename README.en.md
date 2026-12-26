# Kheet Island — a Dynamic Island for KDE Plasma 6

A standalone app, not a widget: a small black pill at the top of the screen that shows what is
playing, replaces Plasma's volume box and notification popups, and opens into a panel with a
calendar (Gregorian and Hijri), weather, a timer and a few tools. It is a real Qt 6 application:
it has its own settings window, its own desktop entries, and a command that starts and stops it.

This repository is a fork of **[Alnyz/dynamic-island](https://github.com/Alnyz/dynamic-island)**.
The island is their work and most of the code is theirs; [docs/UPSTREAM.md](docs/UPSTREAM.md) lists
every change we made. MIT, their copyright kept, ours added.

The interface is Arabic by default and reads right to left. [README.md](README.md) is the Arabic
one; this is the same thing in English.

---

## Install with one command

```sh
curl -fsSL https://raw.githubusercontent.com/kheetdev/kheet-island/main/install.sh | bash
```

It downloads a prebuilt release, installs it into `~/.local`, adds two menu entries and starts it.
**No root, and nothing is written outside your home.** No compiler and no `base-devel` on your
machine: the build happens on Arch in GitHub Actions, so the binary is made for the same distro and
the same Qt you are running.

Before installing anything, the script checks with `ldd` that every library the binary links is
present, and if one is not it names the pacman package that provides it and stops.

### Start and stop

```sh
kheet-island toggle      # starts it if it is stopped, stops it if it is running
kheet-island start
kheet-island stop
kheet-island status
kheet-island restart
```

Two entries in the application menu: **الجزيرة** (start) and **الجزيرة: تشغيل أو إيقاف** (toggle).

### Update and remove

```sh
# update: the same command as the install
curl -fsSL https://raw.githubusercontent.com/kheetdev/kheet-island/main/install.sh | bash

# remove everything
curl -fsSL https://raw.githubusercontent.com/kheetdev/kheet-island/main/install.sh | bash -s -- --uninstall

# remove, but keep your settings, tasks and themes
curl -fsSL https://raw.githubusercontent.com/kheetdev/kheet-island/main/install.sh | bash -s -- --uninstall --keep-settings
```

Removing stops the island, hands the volume box and notification popups back to Plasma, and deletes
the binary, the command, both menu entries, the icon, the settings and the data. It prints every
path it removed.

---

## Arabic, right to left, and the Hijri date

The interface is Arabic by default and laid out right to left: the layout itself flips (anchors,
rows, the calendar's columns, the buttons swapping ends), not just the text.

- **Language:** Settings → General → Language: العربية / English / Follow Plasma. Changing it takes
  effect immediately, without a restart.
- **Hijri date:** from the **Umm al-Qura** calendar that Saudi Arabia uses, not the arithmetic
  (tabular) calendar that drifts a day or two. The Hijri month appears under the Gregorian month in
  the calendar card, and the Hijri date sits beside the Gregorian one on the panel. The table covers
  1343–1500 AH (1924–2077 CE); outside it the app falls back to the arithmetic calendar and says so.
  See [docs/HIJRI.md](docs/HIJRI.md).
- **Digits:** a switch for Arabic-Indic digits (٠١٢٣) in the Hijri date. The clock keeps the digits
  Plasma uses.

## What we changed

In short, and in full in [docs/UPSTREAM.md](docs/UPSTREAM.md):

- A root-free install from a prebuilt release, with a library check before anything is written.
- One `kheet-island` command to start, stop and toggle, plus a menu entry that toggles.
- An uninstall that leaves nothing behind.
- Arabic and a right-to-left layout, with the dictionary in `qml/i18n-ar.js`.
- The Hijri date on the Umm al-Qura table (`qml/hijri.js`, generated from the table and checked
  against all 55,991 days it covers).
- An **Overview** tab: three cards for this machine's own numbers (a ring for the CPU with its
  history beside it, then memory, GPU and disk), the next prayer with the Hijri date, and the
  weather or what is playing. Nothing in it runs while the tab is closed.
- The card surface stays a dark base with the accent only as a tint (`cardSurface()` in
  `qml/logic.js`), so it cannot come out lighter than the island on a bright wallpaper and read as
  a wash.
- Media icons are asked for by their `-symbolic` names, or they draw as solid discs
  (`qml/GlyphIcon.qml`).

## Settings

Click the island, then the gear. Themes, style, colours and sizes, behaviour, alerts, the idle
screen, calendar, weather, prayer times, quick buttons and links, and General (language, Hijri,
digits, start at login).

## Requirements

- KDE Plasma 6 on Wayland (KWin). Not X11.
- Qt 6.8 or newer, LayerShellQt and the KF6 frameworks — all of them come with Plasma 6 on Arch.
- x86_64 only, for now.

## Building it yourself

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$HOME/.local"
cmake --build build
./install.sh --build --no-start      # install what was just built, or:
cmake --install build
```

Tests:

```sh
cd build && ctest                      # C++ and QML tests
node tools/test-hijri.mjs              # the Hijri converter, 55,991 days
./tools/test-install.sh                # install, toggle and uninstall in a throwaway home
node tools/check-i18n.mjs              # every string in the interface has a translation
```

## Licence

MIT. The upstream copyright is kept exactly as it is in [LICENSE](LICENSE):

```
Copyright (c) 2026 Alnyz
Copyright (c) 2026 Kheet (https://github.com/kheetdev)
```

The fonts are Inter and Noto Sans Arabic, both under the SIL Open Font License 1.1; the licence
files are in `data/fonts/`. The application code is MIT.

This is a derivative work. Most of the code is Alnyz's; what we added is listed in
[docs/UPSTREAM.md](docs/UPSTREAM.md). We did not write it from scratch.
