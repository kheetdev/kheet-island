import QtQuick
import QtTest
// The built module, not the source directory: a singleton is only a singleton when
// a qmldir says so, and the source directory has none. Importing the module is what
// makes Tr the object the app uses.
import Island

TestCase {
    id: tc
    name: "GlyphIcon"
    when: windowShown

    Component {
        id: winComp
        Window {
            property bool systemIcons: false
            property alias ours: a
            property alias other: b
            visible: true
            GlyphIcon { id: a; name: "configure" }
            GlyphIcon { id: b; name: "battery-010" }
        }
    }

    // "Use system icons" works at once, both ways.
    function test_system_icons_switch() {
        const win = createTemporaryObject(winComp, tc)
        verify(String(win.ours.source).endsWith("data/icons/configure.svg"))
        compare(win.other.source, "battery-010")
        win.systemIcons = true
        compare(win.ours.source, "configure")
        compare(win.ours.roundToIconSize, true)
        win.systemIcons = false
        verify(String(win.ours.source).endsWith("data/icons/configure.svg"))
    }
}
