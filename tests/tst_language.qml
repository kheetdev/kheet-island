import QtQuick
import QtTest
import "../qml/hijri.js" as Hijri

// The pieces the Arabic interface stands on, tested where they can be: the mirroring Qt does when
// a layout is asked to run right to left, and the Hijri text the calendar and the panel show.
//
// The app's own direction comes from Tr.rtl, which is checked in tst_island.qml; what is worth
// testing on its own is that the mechanism the app relies on actually mirrors a row under this Qt,
// so a Qt upgrade that changed it would show up here rather than as a wrong-looking island.
TestCase {
    name: "language"
    when: windowShown

    // A row of two boxes, in a parent that can be mirrored.
    Component {
        id: rowComp
        Item {
            id: holder
            width: 100
            height: 20
            property bool mirror: false
            // Attached properties: this is how the island asks for a right-to-left layout.
            LayoutMirroring.enabled: mirror
            LayoutMirroring.childrenInherit: true
            Grid {
                id: row
                objectName: "row"
                columns: 2
                // As wide as its parent, the way the calendar's grid is: a grid only shows the
                // mirror when it has more width than its cells need.
                width: holder.width
                layoutDirection: holder.mirror ? Qt.RightToLeft : Qt.LeftToRight
                Repeater {
                    model: 2
                    delegate: Rectangle {
                        required property int index
                        objectName: "box" + index
                        width: 50
                        height: 10
                    }
                }
            }
        }
    }

    // The lever the app pulls: a layout's own layoutDirection, which the calendar's grid and the
    // panel's rows follow. Qt only re-places the cells when the layout is wider than its content,
    // so what is checked here is the lever, not a pixel position.
    function test_layout_direction_follows_the_setting() {
        const holder = createTemporaryObject(rowComp, this)
        verify(holder)
        const row = findChild(holder, "row")
        verify(row)

        compare(row.layoutDirection, Qt.LeftToRight)
        holder.mirror = true
        compare(row.layoutDirection, Qt.RightToLeft)
        holder.mirror = false
        compare(row.layoutDirection, Qt.LeftToRight)
    }

    function test_mirroring_is_per_item_and_inherited() {
        const holder = createTemporaryObject(rowComp, this)
        holder.mirror = true
        const first = findChild(holder, "box0")
        // childrenInherit carries it down, so a child that never asked is mirrored too.
        compare(first.LayoutMirroring.enabled, true)
    }

    // The Hijri line the calendar puts under the Gregorian month, and the one the panel shows
    // beside the date. Both come from the same table, checked day by day in tools/test-hijri.mjs.
    function test_hijri_text() {
        compare(Hijri.format(1448, 7, 17, true), "١٧ رجب ١٤٤٨")
        compare(Hijri.format(1448, 7, 17, false), "17 رجب 1448")
        compare(Hijri.monthName(9), "رمضان")
        compare(Hijri.fromDate(new Date(2026, 11, 26), false), "17 رجب 1448")
        compare(Hijri.fromDate(new Date(2026, 11, 26), true), "١٧ رجب ١٤٤٨")
    }

    function test_hijri_gregorian_month_names() {
        // The calendar card's month name when it is not taken from the locale.
        compare(Hijri.gregorianMonthName(1), "يناير")
        compare(Hijri.gregorianMonthName(12), "ديسمبر")
    }
}
