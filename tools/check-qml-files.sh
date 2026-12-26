#!/bin/sh
# Every .qml and .js file in qml/ must be in the module's QML_FILES list.
#
# Why this exists: QML_FILES is what gets compiled into the binary. A file that is in the source
# tree but missing from that list still resolves when the tests run against the tree, and still
# resolves for anyone who builds and runs from the build directory. It only disappears from the
# installed module, where a `.import "file.js"` in another QML file then fails and takes the whole
# component with it. That is how v0.1.7 and v0.1.8 shipped with a window that drew nothing:
# qml/i18n.js was in the tree, in the tests, and not in QML_FILES.
#
# Usage: tools/check-qml-files.sh [CMakeLists.txt] [build-dir]
#   With a build dir, it also checks the module qmldir that CMake generated there, which is the
#   file the installed module is built from.
set -eu

root=$(dirname "$0")/..
cmake_file=${1:-$root/CMakeLists.txt}
build_dir=${2:-}

# The QML_FILES list, which may wrap over several lines: take everything from QML_FILES up to the
# next closing paren or the next keyword that starts a new argument.
listed=$(sed -n '/qt_add_qml_module(/,/^)/p' "$cmake_file" \
    | tr '\n' ' ' \
    | sed 's/.*QML_FILES//; s/RESOURCES.*//' \
    | tr ' ' '\n' \
    | grep -E '^qml/' \
    | sed 's|^qml/||' \
    | sort)

# qmldir is the tests' own import file. It is not part of the module: CMake writes the module's
# own qmldir, and shipping this one would overwrite it.
allowed="qmldir"

have=$(cd "$root/qml" && ls -1 *.qml *.js 2>/dev/null | sort)
missing=""
for f in $have; do
    case " $allowed " in
        *" $f "*) continue ;;
    esac
    if ! printf '%s\n' "$listed" | grep -qx "$f"; then
        missing="$missing $f"
    fi
done

status=0

if [ -n "$missing" ]; then
    echo "FAIL: these files are in qml/ but not in the module's QML_FILES list:" >&2
    for f in $missing; do echo "  qml/$f" >&2; done
    echo "" >&2
    echo "They resolve when the tests run against the source tree and vanish from the installed" >&2
    echo "module. Add each one to QML_FILES in CMakeLists.txt." >&2
    status=1
fi

# Anything listed that does not exist is the opposite mistake, and also breaks the build.
for f in $listed; do
    if [ ! -f "$root/qml/$f" ]; then
        echo "FAIL: QML_FILES lists qml/$f, which does not exist." >&2
        status=1
    fi
done

if [ -n "$build_dir" ]; then
    qmldir=$(find "$build_dir" -name qmldir -path '*Island*' 2>/dev/null | head -1)
    if [ -z "$qmldir" ]; then
        echo "FAIL: no generated module qmldir under $build_dir (was the module built?)" >&2
        status=1
    else
        echo "checked against $qmldir"
        for f in $have; do
            case " $allowed " in
                *" $f "*) continue ;;
            esac
            if ! grep -qE "^[a-z]*[A-Za-z]* *[0-9.]* *$f\$|^singleton [A-Za-z]* [0-9.]* $f\$|(^| )$f( |\$)" "$qmldir"; then
                echo "FAIL: qml/$f is not in the generated module qmldir" >&2
                status=1
            fi
        done
    fi
fi

if [ "$status" -eq 0 ]; then
    echo "ok: all $(printf '%s\n' "$have" | wc -l | tr -d ' ') files in qml/ are in QML_FILES"
fi
exit "$status"
