#!/usr/bin/env bash
#
# Checks install.sh, the launcher and the uninstall without touching the real install.
#
# It fakes a release (a tarball laid out like the one CI publishes, with a stub binary that just
# sleeps and answers --restore-plasma) and installs it into a throwaway home. Then it checks that
# start, stop, toggle, status and uninstall do what they say, and that uninstall leaves nothing
# behind.
#
#   ./tools/test-install.sh

set -uo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=$(mktemp -d)
FAKE_HOME="$WORK/home"
RELEASE="$WORK/release"
FAILED=0

cleanup() {
    # The stub island may still be running.
    pkill -u "$(id -u)" -x dynamic-island >/dev/null 2>&1 || true
    rm -rf "$WORK"
}
trap cleanup EXIT

# A process killed but not reaped is a zombie, and pgrep still matches it. Only live ones count.
live_count() {
    local pid n=0
    for pid in $(pgrep -u "$(id -u)" -x dynamic-island 2>/dev/null); do
        grep -qs '^State:[[:space:]]*Z' "/proc/$pid/status" && continue
        n=$((n + 1))
    done
    echo "$n"
}

pass() { printf '  \033[32mok\033[0m   %s\n' "$*"; }
fail() { printf '  \033[31mFAIL\033[0m %s\n' "$*"; FAILED=$((FAILED + 1)); }
check() { if [ "$1" = 1 ]; then pass "$2"; else fail "$2"; fi; }
exists() { [ -e "$1" ] && echo 1 || echo 0; }
absent() { [ -e "$1" ] && echo 0 || echo 1; }

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }

# --- a fake release ---------------------------------------------------------------------------

say "Building a fake release"
mkdir -p "$FAKE_HOME" "$RELEASE/stage/bin" "$RELEASE/stage/share/dynamic-island" \
         "$RELEASE/stage/share/icons/hicolor/scalable/apps"

cat > "$WORK/stub.c" <<'EOF'
#include <string.h>
#include <unistd.h>
int main(int argc, char **argv) {
    if (argc > 1 && strcmp(argv[1], "--restore-plasma") == 0)
        return 0;
    for (;;)
        sleep(1);
    return 0;
}
EOF
gcc -O0 -o "$RELEASE/stage/bin/dynamic-island" "$WORK/stub.c" || { echo "gcc needed for this test"; exit 1; }
: > "$RELEASE/stage/share/dynamic-island/adzan.ogg"
printf '<svg xmlns="http://www.w3.org/2000/svg"/>\n' > "$RELEASE/stage/share/icons/hicolor/scalable/apps/dynamic-island.svg"
echo "v1.0.0-test" > "$RELEASE/stage/VERSION"
tar -czf "$RELEASE/kheet-island-x86_64.tar.gz" -C "$RELEASE/stage" .
( cd "$RELEASE" && sha256sum kheet-island-x86_64.tar.gz > kheet-island-x86_64.tar.gz.sha256 )
pass "fake release built"

# --- install ----------------------------------------------------------------------------------

say "install.sh"
HOME="$FAKE_HOME" KHEET_ISLAND_RELEASE_BASE="file://$RELEASE" \
    bash "$HERE/install.sh" --no-start > "$WORK/install.log" 2>&1
check $([ $? -eq 0 ] && echo 1 || echo 0) "install exits 0"
[ $FAILED -eq 0 ] || sed -n '1,60p' "$WORK/install.log"

P="$FAKE_HOME/.local"
check "$(exists "$P/bin/kheet-island")" "launcher in ~/.local/bin"
check "$(exists "$P/lib/kheet-island/dynamic-island")" "binary in ~/.local/lib/kheet-island"
check "$(exists "$P/share/applications/dynamic-island.desktop")" "app desktop entry"
check "$(exists "$P/share/applications/kheet-island-toggle.desktop")" "toggle desktop entry"
check "$(exists "$P/share/icons/hicolor/scalable/apps/dynamic-island.svg")" "icon"
check "$(exists "$P/share/dynamic-island/adzan.ogg")" "adhan sound"
check "$([ -x "$P/bin/kheet-island" ] && echo 1 || echo 0)" "launcher is executable"

# Nothing may be written outside the home or the prefix.
check "$(absent /usr/share/applications/dynamic-island.desktop)" "nothing written to /usr"

# The desktop entries have to be parseable and point at the launcher.
if command -v desktop-file-validate >/dev/null 2>&1; then
    desktop-file-validate "$P/share/applications/dynamic-island.desktop" \
        && pass "app desktop entry is valid" || fail "app desktop entry is invalid"
    desktop-file-validate "$P/share/applications/kheet-island-toggle.desktop" \
        && pass "toggle desktop entry is valid" || fail "toggle desktop entry is invalid"
fi
check "$(grep -c "^Exec=$P/bin/kheet-island toggle$" "$P/share/applications/kheet-island-toggle.desktop" | sed 's/^1$/1/;s/^0$/0/')" "toggle entry runs 'toggle'"
check "$(grep -q '^Name=الجزيرة$' "$P/share/applications/dynamic-island.desktop" && echo 1 || echo 0)" "desktop entry name is Arabic"

# --- start, stop, toggle ----------------------------------------------------------------------

say "launcher"
L="$P/bin/kheet-island"
"$L" status >/dev/null 2>&1; check $([ $? -ne 0 ] && echo 1 || echo 0) "status says stopped before start"
"$L" start >/dev/null 2>&1; check $([ $? -eq 0 ] && echo 1 || echo 0) "start exits 0"
"$L" status >/dev/null 2>&1; check $([ $? -eq 0 ] && echo 1 || echo 0) "status says running"
check "$([ "$(live_count)" = 1 ] && echo 1 || echo 0)" "exactly one live process"
check "$([ "$(live_count)" = 1 ] && echo 1 || echo 0)" "no second copy"
"$L" start >/dev/null 2>&1
check "$([ "$(live_count)" = 1 ] && echo 1 || echo 0)" "start twice keeps one copy"
"$L" toggle >/dev/null 2>&1
check "$([ "$(live_count)" = 0 ] && echo 1 || echo 0)" "toggle stops a running island"
"$L" toggle >/dev/null 2>&1
check "$([ "$(live_count)" = 1 ] && echo 1 || echo 0)" "toggle starts a stopped island"
"$L" stop >/dev/null 2>&1
check "$([ "$(live_count)" = 0 ] && echo 1 || echo 0)" "stop stops it"
"$L" stop >/dev/null 2>&1; check $([ $? -eq 0 ] && echo 1 || echo 0) "stopping a stopped island is not an error"

# --- uninstall ---------------------------------------------------------------------------------

say "uninstall"
HOME="$FAKE_HOME" bash "$HERE/install.sh" --uninstall > "$WORK/uninstall.log" 2>&1
check $([ $? -eq 0 ] && echo 1 || echo 0) "uninstall exits 0"

check "$(absent "$P/bin/kheet-island")" "launcher removed"
check "$(absent "$P/lib/kheet-island")" "binary and manifest removed"
check "$(absent "$P/share/applications/dynamic-island.desktop")" "app entry removed"
check "$(absent "$P/share/applications/kheet-island-toggle.desktop")" "toggle entry removed"
check "$(absent "$P/share/icons/hicolor/scalable/apps/dynamic-island.svg")" "icon removed"
check "$(absent "$P/share/dynamic-island")" "data folder removed"
check "$(absent "$FAKE_HOME/.config/dynamic-island.conf")" "settings removed"
check "$(absent "$FAKE_HOME/.local/share/dynamic-island")" "user data removed"

leftover=$(find "$FAKE_HOME" -mindepth 1 \( -path "$FAKE_HOME/.cache" -o -path "$FAKE_HOME/.local" -o -path "$FAKE_HOME/.config" \) -prune -o -type f -print 2>/dev/null | grep -i island || true)
check "$([ -z "$leftover" ] && echo 1 || echo 0)" "nothing named island left in the home"

# --keep-settings keeps the two files that hold what the user made.
say "uninstall --keep-settings"
HOME="$FAKE_HOME" KHEET_ISLAND_RELEASE_BASE="file://$RELEASE" bash "$HERE/install.sh" --no-start >/dev/null 2>&1
mkdir -p "$FAKE_HOME/.local/share/dynamic-island" "$FAKE_HOME/.config"
echo "language=ar" > "$FAKE_HOME/.config/dynamic-island.conf"
echo '{"tasks":[]}' > "$FAKE_HOME/.local/share/dynamic-island/todo.json"
HOME="$FAKE_HOME" bash "$HERE/install.sh" --uninstall --keep-settings >/dev/null 2>&1
check "$(exists "$FAKE_HOME/.config/dynamic-island.conf")" "settings kept with --keep-settings"
check "$(exists "$FAKE_HOME/.local/share/dynamic-island/todo.json")" "tasks kept with --keep-settings"
check "$(absent "$P/bin/kheet-island")" "launcher still removed with --keep-settings"

# --- a release without a checksum, and a broken one ---------------------------------------------

say "checksum"
cp -r "$RELEASE" "$WORK/nosum"
rm -f "$WORK/nosum/kheet-island-x86_64.tar.gz.sha256"
HOME="$WORK/home2" KHEET_ISLAND_RELEASE_BASE="file://$WORK/nosum" \
    bash "$HERE/install.sh" --no-start > "$WORK/nosum.log" 2>&1
check $([ $? -eq 0 ] && echo 1 || echo 0) "install without a checksum file still works"

cp -r "$RELEASE" "$WORK/badsum"
echo "0000000000000000000000000000000000000000000000000000000000000000  kheet-island-x86_64.tar.gz" \
    > "$WORK/badsum/kheet-island-x86_64.tar.gz.sha256"
HOME="$WORK/home3" KHEET_ISLAND_RELEASE_BASE="file://$WORK/badsum" \
    bash "$HERE/install.sh" --no-start > "$WORK/badsum.log" 2>&1
check $([ $? -ne 0 ] && echo 1 || echo 0) "a wrong checksum stops the install"
check "$(absent "$WORK/home3/.local/bin/kheet-island")" "nothing installed after a bad checksum"

say "result"
if [ $FAILED -eq 0 ]; then
    printf '  \033[32mall checks passed\033[0m\n\n'
    exit 0
fi
printf '  \033[31m%d check(s) failed\033[0m\n\n' "$FAILED"
exit 1
