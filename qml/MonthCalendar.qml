import QtQuick
import "logic.js" as L
import "hijri.js" as Hijri

Column {
    id: cal

    readonly property color accent: palette.accent
    property var calendar: null
    // The holiday calendar (another CalendarSource), and whether observances count too.
    property var holidays: null
    property bool observances: true
    // Day key -> "public" or "observance".
    property var holidayDays: ({})
    property int year: new Date().getFullYear()
    property int month0: new Date().getMonth()
    readonly property var cells: L.monthGrid(year, month0)
    property var eventDays: ({})
    // The day clicked to see its events ({y, m, d}), or null; a second click lets it go.
    property var selected: null
    signal dayPicked(var day)
    function pick(cell) {
        if (selected && selected.y === cell.y && selected.m === cell.m && selected.d === cell.d)
            selected = null
        else
            selected = { y: cell.y, m: cell.m, d: cell.d }
        dayPicked(selected ? new Date(selected.y, selected.m, selected.d) : null)
    }

    // The month's name in the interface's language, and the Hijri months it covers. A Gregorian
    // month usually spans two Hijri months, so both are named: "رجب – شعبان ١٤٤٨".
    readonly property string monthTitle: rtlRun(L.months(Tr.effectiveLanguage)[month0] + " " + year)
    // The base direction of a mixed string is otherwise left to right, which put the two Hijri
    // months in the wrong order on screen. The month and the year are laid out as separate items
    // instead, in the order they should be read, so the order is the layout's and nothing can
    // reorder it.
    function rtlRun(text) { return Tr.rtl ? "\u202B" + text + "\u202C" : text }

    // The Hijri months the Gregorian month covers, one item per word, already in the order they
    // appear on screen: left to right, which for Arabic means the last word first.
    readonly property var hijriParts: {
        if (!Tr.hijri)
            return []
        const first = Hijri.toHijri(year, month0 + 1, 1)
        const lastDay = new Date(year, month0 + 1, 0).getDate()
        const last = Hijri.toHijri(year, month0 + 1, lastDay)
        if (!first || !last)
            return []
        const digits = d => Hijri.digits(d, Tr.arabicDigits)
        let parts
        if (first.year !== last.year)
            parts = [Hijri.monthName(first.month), digits(first.year), "–",
                     Hijri.monthName(last.month), digits(last.year)]
        else if (first.month !== last.month)
            parts = [Hijri.monthName(first.month), "–", Hijri.monthName(last.month), digits(first.year)]
        else
            parts = [Hijri.monthName(first.month), digits(first.year)]
        return Tr.rtl ? parts.slice().reverse() : parts
    }

    // The letters above the day numbers. Arabic has its own, in the same Sunday-first order.
    readonly property var weekdayLetters: Tr.rtl
        ? ["ح", "ن", "ث", "ر", "خ", "ج", "س"]
        : ["S", "M", "T", "W", "T", "F", "S"]

    function key(y, m, d) { return y + "-" + m + "-" + d }

    function shift(delta) {
        const d = new Date(year, month0 + delta, 1)
        year = d.getFullYear()
        month0 = d.getMonth()
    }

    function loadDots() {
        const days = {}
        if (calendar) {
            const first = cells[0]
            const last = cells[cells.length - 1]
            for (const ev of calendar.occurrences(new Date(first.y, first.m, first.d), new Date(last.y, last.m, last.d))) {
                const s = new Date(ev.start)
                days[key(s.getFullYear(), s.getMonth(), s.getDate())] = true
            }
        }
        eventDays = days
        const hol = {}
        if (holidays) {
            const first = cells[0]
            const last = cells[cells.length - 1]
            for (const ev of L.holidayEvents(holidays.occurrences(new Date(first.y, first.m, first.d), new Date(last.y, last.m, last.d)), observances)) {
                const s = new Date(ev.start)
                const k = key(s.getFullYear(), s.getMonth(), s.getDate())
                if (hol[k] !== "public")
                    hol[k] = ev.publicHoliday ? "public" : "observance"
            }
        }
        holidayDays = hol
    }
    onHolidaysChanged: loadDots()
    onObservancesChanged: loadDots()
    Connections {
        target: cal.holidays
        function onChanged() { cal.loadDots() }
    }

    onCellsChanged: loadDots()
    onCalendarChanged: loadDots()
    Connections {
        target: cal.calendar
        function onChanged() { cal.loadDots() }
    }

    spacing: 8

    Item {
        width: parent.width
        height: cal.hijriParts.length > 0 ? 36 : 26
        Column {
            anchors.verticalCenter: parent.verticalCenter
            // The month and the Hijri months start at the edge the language starts from: on the
            // right in Arabic, on the left in English.
            anchors.left: Tr.rtl ? undefined : parent.left
            anchors.right: Tr.rtl ? parent.right : undefined
            // The month arrows sit at the trailing edge; keep the title and the Hijri months clear
            // of them in either direction.
            anchors.rightMargin: Tr.rtl ? 52 : 0
            anchors.leftMargin: Tr.rtl ? 0 : 52
            width: parent.width - 52
            spacing: 1
            Text {
                text: cal.monthTitle
                // As wide as the header, so the alignment actually has somewhere to align to.
                width: parent.width
                color: palette.windowText
                font.pixelSize: 14
                font.weight: Font.DemiBold
                horizontalAlignment: Tr.rtl ? Text.AlignRight : Text.AlignLeft
            }
            // One item per word, in reading order, so nothing reorders it. A single line high,
            // and it fits the card at its narrowest in every case: one month, two months, two years.
            Item {
                width: parent.width
                height: cal.hijriParts.length > 0 ? hijriRow.height : 0
                Row {
                    id: hijriRow
                    objectName: "hijriMonth"
                    // The words are already in reading order; this only decides which edge the
                    // line starts from, and in Arabic that is the right.
                    anchors.right: Tr.rtl ? parent.right : undefined
                    anchors.left: Tr.rtl ? undefined : parent.left
                    spacing: 4
                    Repeater {
                        model: cal.hijriParts
                        delegate: Text {
                            required property string modelData
                            text: modelData
                            color: palette.mid
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: 2
            ControlButton { iconName: "go-previous"; iconSize: 12; onClicked: cal.shift(-1) }
            ControlButton { iconName: "go-next"; iconSize: 12; onClicked: cal.shift(1) }
        }
    }

    Grid {
        columns: 7
        // Sunday on the right in an Arabic layout, so the week reads the way it is written.
        layoutDirection: Tr.rtl ? Qt.RightToLeft : Qt.LeftToRight
        // A 6-week month packs tighter so it takes no more room than a 5-week one.
        readonly property bool sixWeeks: cal.cells.length > 35
        rowSpacing: sixWeeks ? 0 : 4
        readonly property real cellW: cal.width / 7

        Repeater {
            model: cal.weekdayLetters
            delegate: Text {
                required property string modelData
                width: parent.cellW
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                color: palette.mid
                font.pixelSize: 10
            }
        }

        Repeater {
            model: cal.cells
            delegate: Item {
                required property var modelData
                readonly property var today: new Date()
                readonly property bool isToday: modelData.y === today.getFullYear() && modelData.m === today.getMonth() && modelData.d === today.getDate()
                width: parent.cellW
                height: parent.sixWeeks ? 23 : 24

                MouseArea {
                    objectName: "day-" + modelData.y + "-" + (modelData.m + 1) + "-" + modelData.d
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cal.pick(modelData)
                }
                // The picked day's ring.
                Rectangle {
                    readonly property bool picked: cal.selected !== null && cal.selected.y === modelData.y && cal.selected.m === modelData.m && cal.selected.d === modelData.d
                    objectName: picked ? "pickedDay" : ""
                    visible: picked
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    radius: 12
                    color: "transparent"
                    border.color: cal.accent
                    border.width: 1.5
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 22
                    height: 22
                    radius: 11
                    color: cal.accent
                    visible: isToday
                }
                Text {
                    anchors.centerIn: parent
                    text: modelData.d
                    // White on the accent circle in either mode.
                    readonly property string holiday: cal.holidayDays[cal.key(modelData.y, modelData.m, modelData.d)] || ""
                    // Public holidays in orange; white on the accent circle in either mode.
                    color: isToday ? "#ffffff" : holiday === "public" ? (modelData.inMonth ? "#ff9f0a" : Qt.darker("#ff9f0a", 1.6))
                         : modelData.inMonth ? palette.windowText : palette.mid
                    font.pixelSize: 12
                    font.weight: isToday ? Font.Bold : Font.Normal
                }
                Rectangle {
                    visible: !isToday && cal.eventDays[cal.key(modelData.y, modelData.m, modelData.d)] === true
                    anchors.horizontalCenter: parent.horizontalCenter
                    // Side by side with a festival's dot.
                    anchors.horizontalCenterOffset: festivalDot.visible ? -3 : 0
                    anchors.bottom: parent.bottom
                    width: 3
                    height: 3
                    radius: 1.5
                    color: cal.accent
                }
                // An observance (festival, religious day): an orange dot.
                Rectangle {
                    id: festivalDot
                    objectName: visible ? "festivalDot" : ""
                    visible: !isToday && cal.holidayDays[cal.key(modelData.y, modelData.m, modelData.d)] === "observance"
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: cal.eventDays[cal.key(modelData.y, modelData.m, modelData.d)] === true ? 3 : 0
                    anchors.bottom: parent.bottom
                    width: 3
                    height: 3
                    radius: 1.5
                    color: "#ff9f0a"
                }
            }
        }
    }
}
