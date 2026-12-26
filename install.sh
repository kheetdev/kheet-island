#!/usr/bin/env bash
#
# Kheet Island: installs, updates and removes the island for the current user.
#
#   curl -fsSL https://raw.githubusercontent.com/kheetdev/kheet-island/main/install.sh | bash
#
# Everything goes in ~/.local. Nothing here asks for root, and nothing is written outside
# the current user's home.
#
# Options (after `bash -s --` when the script arrives through a pipe):
#   --uninstall          remove everything this script installed
#   --keep-settings      with --uninstall: keep your settings, notes, tasks and themes
#   --version <tag>      install a particular release instead of the latest, e.g. v1.0.0
#   --prefix <dir>       install somewhere other than ~/.local
#   --no-start           install but do not start the island
#   --no-verify          skip the release checksum (not recommended)
#   --build              build from this checkout instead of downloading a release (developers)

set -euo pipefail

APP=kheet-island
UPSTREAM_NAME=dynamic-island
REPO=kheetdev/kheet-island
ASSET="${APP}-x86_64.tar.gz"

PREFIX="${KHEET_ISLAND_PREFIX:-$HOME/.local}"
LIBDIR="$PREFIX/lib/$APP"
BINDIR="$PREFIX/bin"
APPDIR="$PREFIX/share/applications"
ICONDIR="$PREFIX/share/icons/hicolor/scalable/apps"
DATADIR="$PREFIX/share/$UPSTREAM_NAME"
LAUNCHER="$BINDIR/$APP"
BIN="$LIBDIR/$UPSTREAM_NAME"
MANIFEST="$LIBDIR/installed-files.txt"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

VERSION=""
DO_UNINSTALL=0
KEEP_SETTINGS=0
DO_START=1
VERIFY=1
FROM_SOURCE=0
TMP=""

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
note() { printf '  %s\n' "$*"; }
warn() { printf '\033[33m  %s\033[0m\n' "$*" >&2; }
die() { printf '\n\033[31m%s\033[0m\n' "$*" >&2; exit 1; }
cleanup() { [ -z "$TMP" ] || rm -rf "$TMP"; }
trap cleanup EXIT

usage() {
    cat <<'USAGE'
Kheet Island: install, update or remove the island for the current user.

  curl -fsSL https://raw.githubusercontent.com/kheetdev/kheet-island/main/install.sh | bash

  --uninstall          remove everything this script installed
  --keep-settings      with --uninstall: keep your settings, notes, tasks and themes
  --version <tag>      install a particular release instead of the latest, e.g. v1.0.0
  --prefix <dir>       install somewhere other than ~/.local
  --no-start           install but do not start the island
  --no-verify          skip the release checksum (not recommended)
  --build              build from this checkout instead of downloading a release (developers)
USAGE
}

while [ $# -gt 0 ]; do
    case "$1" in
        --uninstall) DO_UNINSTALL=1 ;;
        --keep-settings) KEEP_SETTINGS=1 ;;
        --version) shift; VERSION="${1:-}"; [ -n "$VERSION" ] || die "--version needs a tag, for example --version v1.0.0" ;;
        --version=*) VERSION="${1#*=}" ;;
        --prefix) shift; PREFIX="${1:-}"; [ -n "$PREFIX" ] || die "--prefix needs a directory" ;;
        --prefix=*) PREFIX="${1#*=}" ;;
        --no-start) DO_START=0 ;;
        --no-verify) VERIFY=0 ;;
        --build) FROM_SOURCE=1 ;;
        -h|--help) usage; exit 0 ;;
        *) die "Unknown option: $1" ;;
    esac
    shift
done

# Paths that depend on --prefix.
LIBDIR="$PREFIX/lib/$APP"
APPDIR="$PREFIX/share/applications"
ICONDIR="$PREFIX/share/icons/hicolor/scalable/apps"
DATADIR="$PREFIX/share/$UPSTREAM_NAME"
LAUNCHER="$PREFIX/bin/$APP"
BIN="$LIBDIR/$UPSTREAM_NAME"
MANIFEST="$LIBDIR/installed-files.txt"

# A process that has been killed but not yet reaped still shows up in pgrep, and would make every
# check think the island is running. Only a process that is not a zombie counts.
island_running() {
    local pid
    for pid in $(pgrep -u "$(id -u)" -x "$UPSTREAM_NAME" 2>/dev/null); do
        grep -qs '^State:[[:space:]]*Z' "/proc/$pid/status" && continue
        return 0
    done
    return 1
}

# Stops the island and waits for it: it saves its settings on the way out, and two of them would
# both react to every notification.
stop_island() {
    island_running || return 0
    pkill -u "$(id -u)" -x "$UPSTREAM_NAME" >/dev/null 2>&1 || true
    for _ in $(seq 1 50); do
        island_running || return 0
        sleep 0.1
    done
    warn "The island did not stop. Quit it by hand and run this again."
    return 1
}

# --- removing ---------------------------------------------------------------------------------

remove_if_present() {
    local path="$1"
    if [ -e "$path" ] || [ -L "$path" ]; then
        rm -rf "$path"
        note "removed $path"
    fi
}

uninstall() {
    if [ ! -d "$LIBDIR" ] && [ ! -e "$LAUNCHER" ]; then
        say "Kheet Island is not installed in $PREFIX."
        echo "Nothing to remove."
        return 0
    fi

    say "Stopping the island"
    stop_island || die "Stopped here so nothing is left half-removed. Run --uninstall again once it has quit."

    # Plasma's own volume box and notification popups come back.
    if [ -x "$BIN" ]; then
        "$BIN" --restore-plasma >/dev/null 2>&1 || warn "Could not hand volume and notifications back to Plasma; do it in System Settings."
    fi

    say "Removing what was installed"
    remove_if_present "$PREFIX/bin/$APP"
    remove_if_present "$PREFIX/share/applications/$UPSTREAM_NAME.desktop"
    remove_if_present "$PREFIX/share/applications/$APP-toggle.desktop"
    remove_if_present "$ICONDIR/$UPSTREAM_NAME.svg"
    remove_if_present "$DATADIR/adzan.ogg"
    rmdir "$DATADIR" 2>/dev/null || true
    remove_if_present "$LIBDIR"

    # The island also writes an autostart entry of its own when "start at login" is on. It is named
    # after this app, so an older dynamic-island install keeps its own.
    remove_if_present "$CONFIG_HOME/autostart/$APP.desktop"
    remove_if_present "$CACHE_HOME/$UPSTREAM_NAME"

    if [ "$KEEP_SETTINGS" = 1 ]; then
        say "Your settings are still here"
        note "$CONFIG_HOME/$APP.conf"
        note "$DATA_HOME/$UPSTREAM_NAME/"
    else
        say "Removing your settings, notes, tasks and themes"
        remove_if_present "$CONFIG_HOME/$APP.conf"
        remove_if_present "$DATA_HOME/$UPSTREAM_NAME"
    fi

    say "Done. Kheet Island is gone from $PREFIX."
}

# --- checks that run before anything is downloaded --------------------------------------------

check_system() {
    [ "$(id -u)" = 0 ] && die "Run this as yourself, not as root: it installs into your home."
    case "$(uname -m)" in
        x86_64|amd64) ;;
        *) die "There is no build for $(uname -m) yet. Only x86_64 is published." ;;
    esac
    for tool in curl tar sha256sum pgrep mktemp setsid; do
        command -v "$tool" >/dev/null 2>&1 || die "$tool is missing. It is part of Arch's base packages; ask someone with sudo to install it."
    done
    if [ -n "${XDG_SESSION_TYPE:-}" ] && [ "${XDG_SESSION_TYPE}" != "wayland" ]; then
        warn "This session is ${XDG_SESSION_TYPE}, not Wayland. The island needs a Wayland session to draw."
    fi
    case "${XDG_CURRENT_DESKTOP:-KDE}" in
        *KDE*) ;;
        *) warn "This desktop is ${XDG_CURRENT_DESKTOP}, not KDE Plasma. The island is built for Plasma 6." ;;
    esac
}

# Soname -> Arch package, for the libraries the binary links. A downloaded binary that dies with
# "error while loading shared libraries" is worse than one clear line naming the package.
package_for() {
    case "$1" in
        libQt6Core.so.6|libQt6Gui.so.6|libQt6Widgets.so.6|libQt6DBus.so.6|libQt6Network.so.6) echo qt6-base ;;
        libQt6Qml.so.6|libQt6Quick.so.6) echo qt6-declarative ;;
        libQt6ShaderTools.so.6) echo qt6-shadertools ;;
        libKF6CalendarCore.so.6) echo kcalendarcore ;;
        libKF6ConfigCore.so.6|libKF6ConfigGui.so.6) echo kconfig ;;
        libKF6GuiAddons.so.6) echo kguiaddons ;;
        libKF6IdleTime.so.6) echo kidletime ;;
        libKF6GlobalAccel.so.6) echo kglobalaccel ;;
        libKF6WindowSystem.so.6) echo kwindowsystem ;;
        libLayerShellQtInterface.so.6) echo layer-shell-qt ;;
        libdbus-1.so.3) echo dbus ;;
        *) echo "" ;;
    esac
}

# The libraries and QML modules the island needs at run time. Fails before the launcher is written,
# so an install never leaves a command behind that cannot start.
check_runtime_deps() {
    local bin="$1" sonames pkg missing=() unknown=() qmlroot qmlpkg
    [ -x "$bin" ] || die "The downloaded release has no binary in it. The release asset is broken; report it."
    command -v ldd >/dev/null 2>&1 || return 0

    sonames=$(ldd "$bin" 2>/dev/null | awk '/not found/{print $1}' | sort -u)
    for soname in $sonames; do
        pkg=$(package_for "$soname")
        if [ -n "$pkg" ]; then
            case " ${missing[*]-} " in *" $pkg "*) ;; *) missing+=("$pkg") ;; esac
        else
            unknown+=("$soname")
        fi
    done

    if [ ${#missing[@]} -gt 0 ]; then
        say "Some libraries the island needs are missing"
        note "These come with Plasma, so this usually means a partial or old install."
        note "Ask someone with sudo to run:"
        printf '\n    sudo pacman -S --needed %s\n\n' "${missing[*]}"
        die "Nothing was installed."
    fi
    if [ ${#unknown[@]} -gt 0 ]; then
        say "The island links libraries this script does not recognise"
        printf '    %s\n' "${unknown[@]}"
        note "Install the packages that own them, then run this again."
        die "Nothing was installed."
    fi

    # QML modules are loaded after the binary starts, so a missing one shows as an empty island
    # rather than a linker error. Warn with the package name instead.
    qmlroot=$(qmake6 -query QT_INSTALL_QML 2>/dev/null || true)
    [ -n "$qmlroot" ] || qmlroot=/usr/lib/qt6/qml
    for pair in \
        "org/kde/kirigami:kirigami" \
        "org/kde/layershell:layer-shell-qt" \
        "org/kde/plasma/private/volume:plasma-pa" \
        "org/kde/plasma/private/mpris:plasma-workspace"
    do
        qmlpkg="${pair#*:}"
        if [ ! -d "$qmlroot/${pair%%:*}" ]; then
            warn "The QML module ${pair%%:*} is missing ($qmlpkg). Install it with: sudo pacman -S --needed $qmlpkg"
        fi
    done
}

# --- installing -------------------------------------------------------------------------------

download_release() {
    local base="$1"
    TMP=$(mktemp -d)
    say "Downloading Kheet Island"
    note "$base/$ASSET"
    curl -fL --progress-bar "$base/$ASSET" -o "$TMP/$ASSET" \
        || die "Could not download the release. Check the connection, or the tag with --version."

    if [ "$VERIFY" = 1 ]; then
        if curl -fsL "$base/$ASSET.sha256" -o "$TMP/$ASSET.sha256" 2>/dev/null; then
            ( cd "$TMP" && sha256sum -c "$ASSET.sha256" >/dev/null 2>&1 ) \
                || die "The download does not match its checksum. Nothing was installed."
            note "checksum ok"
        else
            warn "This release has no checksum file; continuing without one."
        fi
    fi
}

stage_release() {
    local src="$1"
    mkdir -p "$src/unpacked"
    tar -xzf "$src/$ASSET" -C "$src/unpacked" || die "The release archive could not be opened. Nothing was installed."

    local root="$src/unpacked"
    [ -d "$root/bin" ] || die "The release archive is not laid out as expected. Nothing was installed."
    check_runtime_deps "$root/bin/$UPSTREAM_NAME"

    say "Installing into $PREFIX"
    mkdir -p "$PREFIX/bin" "$APPDIR" "$ICONDIR" "$DATADIR"
    rm -rf "$LIBDIR"
    mkdir -p "$LIBDIR"
    install -m755 "$root/bin/$UPSTREAM_NAME" "$BIN"
    if [ -d "$root/share/$UPSTREAM_NAME" ]; then
        cp -r "$root/share/$UPSTREAM_NAME/." "$DATADIR/"
    fi
    if [ -f "$root/share/icons/hicolor/scalable/apps/$UPSTREAM_NAME.svg" ]; then
        install -m644 "$root/share/icons/hicolor/scalable/apps/$UPSTREAM_NAME.svg" "$ICONDIR/$UPSTREAM_NAME.svg"
    fi
    if [ -f "$root/VERSION" ]; then
        install -m644 "$root/VERSION" "$LIBDIR/VERSION"
    fi
    [ -n "${VERSION_LABEL:-}" ] || VERSION_LABEL=$(cat "$LIBDIR/VERSION" 2>/dev/null || echo "unknown")
}

build_from_source() {
    local here
    here=$(cd "${1:-.}" && pwd)
    [ -f "$here/CMakeLists.txt" ] || die "--build needs to run from the project's own folder."
    for tool in cmake ninja g++ pkg-config; do
        command -v "$tool" >/dev/null 2>&1 || die "$tool is missing. --build is for developers; the normal install downloads a ready binary."
    done
    say "Building from $here"
    cmake -S "$here" -B "$here/build/install" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX="$PREFIX" \
        || die "Configure failed. See the error above; it names the missing package."
    cmake --build "$here/build/install" || die "The build failed."

    TMP=$(mktemp -d)
    mkdir -p "$TMP/unpacked/bin" "$TMP/unpacked/share/$UPSTREAM_NAME"
    cp "$here/build/install/$UPSTREAM_NAME" "$TMP/unpacked/bin/"
    cp "$here/data/adzan.ogg" "$TMP/unpacked/share/$UPSTREAM_NAME/" 2>/dev/null || true
    mkdir -p "$TMP/unpacked/share/icons/hicolor/scalable/apps"
    cp "$here/data/$UPSTREAM_NAME.svg" "$TMP/unpacked/share/icons/hicolor/scalable/apps/" 2>/dev/null || true
    echo "built from source" > "$TMP/unpacked/VERSION"
    check_runtime_deps "$TMP/unpacked/bin/$UPSTREAM_NAME"
    stage_release "$TMP"
}

write_launcher() {
    local tmp="$LAUNCHER.tmp.$$"
    cat > "$tmp" <<LAUNCHER_EOF
#!/usr/bin/env bash
# Kheet Island launcher. Installed by install.sh; regenerate it with a reinstall.
#   kheet-island start|stop|toggle|restart|status|settings|run|version
set -uo pipefail
BIN="$BIN"
NAME="$UPSTREAM_NAME"
PREFIX="$PREFIX"

# A killed process that has not been reaped yet still shows in pgrep; it is not running.
running() {
    local pid
    for pid in \$(pgrep -u "\$(id -u)" -x "\$NAME" 2>/dev/null); do
        grep -qs '^State:[[:space:]]*Z' "/proc/\$pid/status" && continue
        return 0
    done
    return 1
}

start() {
    if running; then
        echo "Kheet Island is already running."
        return 0
    fi
    [ -x "\$BIN" ] || { echo "Kheet Island is not installed properly: \$BIN is missing." >&2; exit 1; }
    setsid -f "\$BIN" >/dev/null 2>&1 </dev/null
    for _ in \$(seq 1 40); do
        running && { echo "Kheet Island started."; return 0; }
        sleep 0.1
    done
    echo "Kheet Island did not start. Run 'kheet-island run' to see why." >&2
    return 1
}

stop() {
    if ! running; then
        echo "Kheet Island is not running."
        return 0
    fi
    pkill -u "\$(id -u)" -x "\$NAME" >/dev/null 2>&1
    for _ in \$(seq 1 50); do
        running || { echo "Kheet Island stopped."; return 0; }
        sleep 0.1
    done
    echo "Kheet Island is still running." >&2
    return 1
}

case "\${1:-toggle}" in
    start) start ;;
    stop) stop ;;
    toggle) if running; then stop; else start; fi ;;
    restart) stop && start ;;
    status) if running; then echo "running"; else echo "stopped"; exit 1; fi ;;
    settings) start >/dev/null; echo "Settings: click the island, then the gear." ;;
    run) exec "\$BIN" "\${@:2}" ;;
    version) cat "\$PREFIX/lib/$APP/VERSION" 2>/dev/null || echo "unknown" ;;
    -h|--help|help) sed -n '2,6p' "\$0" | sed 's/^# \{0,1\}//' ;;
    *) echo "Usage: kheet-island [start|stop|toggle|restart|status|settings|run|version]" >&2; exit 2 ;;
esac
LAUNCHER_EOF
    install -m755 "$tmp" "$LAUNCHER"
    rm -f "$tmp"
}

write_desktop_entries() {
    cat > "$APPDIR/$UPSTREAM_NAME.desktop" <<DESKTOP_EOF
[Desktop Entry]
Type=Application
Name=الجزيرة
Name[en]=Kheet Island
GenericName=Dynamic Island
GenericName[ar]=الجزيرة الديناميكية
Comment=موسيقى وتنبيهات وأدوات في شريط أعلى الشاشة
Comment[en]=Music, alerts and quick tools in a notch at the top of the screen
Exec=$LAUNCHER start
Icon=$UPSTREAM_NAME
Terminal=false
Categories=Utility;
Keywords=island;notch;now playing;volume;notifications;
Keywords[ar]=جزيرة;موسيقى;تنبيهات;
X-KDE-autostart-after=panel
X-KDE-DBUS-Restricted-Interfaces=org.kde.kwin.ColorPicker
DESKTOP_EOF
    chmod 644 "$APPDIR/$UPSTREAM_NAME.desktop"

    cat > "$APPDIR/$APP-toggle.desktop" <<TOGGLE_EOF
[Desktop Entry]
Type=Application
Name=الجزيرة: تشغيل أو إيقاف
Name[en]=Kheet Island: start or stop
Comment=يشغّل الجزيرة إن كانت متوقفة ويوقفها إن كانت تعمل
Comment[en]=Starts the island if it is stopped, stops it if it is running
Exec=$LAUNCHER toggle
Icon=$UPSTREAM_NAME
Terminal=false
Categories=Utility;
Keywords=island;toggle;
TOGGLE_EOF
    chmod 644 "$APPDIR/$APP-toggle.desktop"
}

write_manifest() {
    {
        echo "$PREFIX/bin/$APP"
        echo "$APPDIR/$UPSTREAM_NAME.desktop"
        echo "$APPDIR/$APP-toggle.desktop"
        echo "$ICONDIR/$UPSTREAM_NAME.svg"
        echo "$DATADIR/adzan.ogg"
        echo "$LIBDIR"
    } > "$MANIFEST"
}

start_island() {
    [ "$DO_START" = 1 ] || return 0
    if [ -z "${WAYLAND_DISPLAY:-}" ]; then
        say "Installed. Start it from the app menu, or with: $LAUNCHER start"
        return 0
    fi
    stop_island || true
    "$LAUNCHER" start >/dev/null 2>&1 || warn "The island did not start. Run '$LAUNCHER run' to see the error."
}

do_install() {
    check_system
    if [ "$FROM_SOURCE" = 1 ]; then
        build_from_source "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-$PWD/install.sh}")")"
    else
        local base
        if [ -n "${KHEET_ISLAND_RELEASE_BASE:-}" ]; then
            # A mirror, or a local folder, for testing the install without publishing a release.
            base="${KHEET_ISLAND_RELEASE_BASE%/}"
        elif [ -n "$VERSION" ]; then
            base="https://github.com/$REPO/releases/download/$VERSION"
        else
            base="https://github.com/$REPO/releases/latest/download"
        fi
        download_release "$base"
        stage_release "$TMP"
    fi

    say "Setting up the command and the menu entries"
    write_launcher
    write_desktop_entries
    write_manifest

    start_island

    say "Kheet Island ${VERSION_LABEL:-} is installed"
    note "command:   $LAUNCHER toggle   (start if stopped, stop if running)"
    note "settings:  inside the island: click it, then the gear"
    note "update:    run this same command again"
    note "remove:    curl -fsSL https://raw.githubusercontent.com/$REPO/main/install.sh | bash -s -- --uninstall"
    if [ -z "${WAYLAND_DISPLAY:-}" ]; then
        note "Log in to Plasma on Wayland to see it."
    fi
}

if [ "$DO_UNINSTALL" = 1 ]; then
    uninstall
else
    do_install
fi
