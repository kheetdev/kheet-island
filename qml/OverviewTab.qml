import QtQuick
import QtQuick.Shapes
import "logic.js" as L
import "hijri.js" as Hijri
import "weather.js" as W

// The Overview tab: three cards on this machine's own numbers, in the island's own card grammar.
//
// Loaded behind a Loader like the System tab, so nothing here runs while the tab is closed: the one
// timer below is off unless the tab is visible, and nothing reads /proc until it is.
Item {
    id: tab

    property var stats: null
    // { day(offset), next(ms) } from the prayer source, or null when prayer times are off.
    property var prayers: null
    property var player: null
    property var weather: null
    property bool hour12: false
    property var now: () => new Date()

    readonly property int gap: 10
    readonly property real columnWidth: Math.round((width - gap) / 2)

    // Bumped by the timer so the values below re-evaluate; the numbers themselves come from the
    // island's own sampler, which this tab does not duplicate.
    property int tick: 0

    Timer {
        objectName: "refreshTimer"
        interval: 30000
        repeat: true
        running: tab.visible
        onTriggered: tab.tick++
    }

    Component.onCompleted: if (stats) stats.sample()

    // --- the numbers ---------------------------------------------------------------------------

    readonly property int cpu: stats ? stats.cpuPercent : 0
    readonly property int gpu: stats ? stats.gpuPercent : -1
    readonly property real memUsed: stats ? stats.memUsed : 0
    readonly property real memTotal: stats && stats.memTotal > 0 ? stats.memTotal : 6.7 * 1024 * 1024 * 1024
    readonly property real memPercent: memTotal > 0 ? memUsed / memTotal : 0
    readonly property real diskFree: stats ? stats.diskFree : 0
    readonly property real diskTotal: stats && stats.diskTotal > 0 ? stats.diskTotal : 1
    readonly property var history: stats ? stats.useHistory : []

    // GiB with one decimal, in the interface's digits.
    function gib(bytes) {
        return Tr.num((Math.round(bytes / (1024 * 1024 * 1024) * 10) / 10).toFixed(1))
    }

    // tick is read in these two so the countdown follows the timer; the prayer times themselves do
    // not change while the panel is open.
    readonly property var nextPrayer: tick >= 0 && prayers ? prayers.next(now().getTime()) : null
    readonly property var tomorrowFajr: {
        if (tick < 0 || !prayers)
            return null
        const tomorrow = prayers.day(1)
        return tomorrow && tomorrow.length ? tomorrow[0] : null
    }
    // How long until the next prayer, in pieces rather than one string: bidi reorders a sentence
    // like "1 h 35 min" when it is handed over as a whole, and the hours end up on the wrong side.
    readonly property var nextPrayerIn: {
        if (!nextPrayer)
            return []
        const mins = Math.max(0, Math.ceil((nextPrayer.ms - now().getTime()) / 60000))
        if (mins < 60)
            return [Tr.fill("%1 min", mins)]
        const h = Math.floor(mins / 60)
        const m = mins % 60
        return m > 0 ? [Tr.fill("%1 h", h), Tr.fill("%1 min", m)] : [Tr.fill("%1 h", h)]
    }
    // The same for tomorrow's first prayer: the words and the time stay in their own runs.
    readonly property var tomorrowParts: {
        if (!tomorrowFajr)
            return []
        return [Tr.t("Tomorrow") + " " + tomorrowFajr.name,
                L.clockTime(new Date(tomorrowFajr.ms), tab.hour12, Tr.effectiveLanguage)]
    }

    readonly property string hijriToday: Hijri.fromDate(now(), Tr.arabicDigits)

    readonly property string weatherText: {
        const code = weather ? weather.code : -1
        return W.describe(code, Tr.effectiveLanguage).text
    }
    readonly property string temperatureText: {
        if (!weather || isNaN(weather.temperature))
            return Tr.t("Weather unavailable")
        return Tr.num(weather.temperature) + "°"
    }

    readonly property var rows: {
        const out = []
        out.push({ label: Tr.t("Memory"),
                   parts: [{ t: gib(memUsed) + " / " + gib(memTotal) }, { t: Tr.t("GiB"), dim: true }],
                   fraction: memPercent })
        if (gpu >= 0)
            out.push({ label: Tr.t("GPU"), parts: [{ t: gpu + "%" }], fraction: gpu / 100 })
        out.push({ label: Tr.t("Disk"),
                   parts: [{ t: gib(diskFree) }, { t: Tr.t("GiB"), dim: true }, { t: Tr.t("free"), dim: true }],
                   fraction: diskTotal > 0 ? 1 - diskFree / diskTotal : 0 })
        return out
    }

    // The CPU history as a polyline, newest at the trailing edge of the reading direction.
    function sparkPoints(w, h) {
        const pts = []
        const n = history.length
        if (n < 2 || w <= 0 || h <= 0)
            return pts
        for (let i = 0; i < n; ++i) {
            const v = Math.max(0, Math.min(100, history[i])) / 100
            const x = (n - 1 - i) / (n - 1) * w
            pts.push(Qt.point(Tr.rtl ? w - x : x, h - v * h))
        }
        return pts
    }

    // --- the layout ------------------------------------------------------------------------------
    //
    // One card across the top for the machine's own numbers, then the prayer and the weather side by
    // side under it. The cards are given heights rather than growing with their content, so the tab
    // fills the panel at any font size instead of stacking at the top of it.

    Column {
        id: layout
        anchors.fill: parent
        spacing: tab.gap

        Card {
            id: resourcesCard
            objectName: "resourcesCard"
            width: parent.width
            minHeight: Math.round((tab.height - tab.gap) * 0.56)
            title: Tr.t("Resources")
            subtitle: Tr.t("This machine")

            Item {
                objectName: "cpuRow"
                width: parent.width
                height: resourcesCard.bodyHeight

                // The CPU arc, at the leading edge: a track and a sweep, drawn rather than shipped.
                Item {
                    id: arcBox
                    width: 84
                    height: 84
                    anchors.verticalCenter: parent.verticalCenter
                    x: Tr.rtl ? parent.width - width : 0

                    Shape {
                        anchors.fill: parent
                        ShapePath {
                            strokeColor: Qt.rgba(palette.windowText.r, palette.windowText.g, palette.windowText.b, 0.12)
                            strokeWidth: 7
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            PathAngleArc { centerX: 42; centerY: 42; radiusX: 34; radiusY: 34; startAngle: -90; sweepAngle: 360 }
                        }
                    }
                    Shape {
                        anchors.fill: parent
                        ShapePath {
                            strokeColor: tab.cpu >= 85 ? "#ff9f0a" : palette.accent
                            strokeWidth: 7
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            PathAngleArc {
                                centerX: 42; centerY: 42; radiusX: 34; radiusY: 34
                                startAngle: -90
                                sweepAngle: Math.max(1, 360 * tab.cpu / 100)
                                Behavior on sweepAngle { NumberAnimation { duration: Motion.normal; easing.type: Motion.standard } }
                            }
                        }
                    }
                    // The number and what it counts, inside the ring: the ring's own edge is where
                    // the label was clipping into the stroke before.
                    Column {
                        anchors.centerIn: parent
                        spacing: 0
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tab.cpu + "%"
                            color: palette.windowText
                            font.pixelSize: 18
                            font.weight: Font.DemiBold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Tr.t("CPU")
                            color: palette.mid
                            font.pixelSize: 11
                        }
                    }
                }

                // RAM, GPU and disk: a label at the leading edge, the values at the trailing one, and
                // a bar under the two that have a proportion.
                Column {
                    id: barsColumn
                    width: Math.min(220, Math.max(150, parent.width - arcBox.width - 240))
                    anchors.verticalCenter: parent.verticalCenter
                    x: Tr.rtl ? 0 : parent.width - width
                    spacing: 10

                    Repeater {
                        model: tab.rows
                        delegate: Item {
                            id: barRow
                            required property var modelData
                            width: barsColumn.width
                            height: 22

                            Text {
                                text: barRow.modelData.label
                                color: palette.mid
                                font.pixelSize: 11
                                x: Tr.rtl ? parent.width - width : 0
                                anchors.top: parent.top
                            }
                            // Each value is a row of its own texts: a unit inside the same string
                            // would be moved by bidi and read on the wrong side of the number.
                            Row {
                                layoutDirection: Tr.rtl ? Qt.RightToLeft : Qt.LeftToRight
                                spacing: 4
                                x: Tr.rtl ? 0 : parent.width - width
                                anchors.top: parent.top

                                Repeater {
                                    model: barRow.modelData.parts
                                    delegate: Text {
                                        required property var modelData
                                        text: modelData.t
                                        color: modelData.dim ? palette.mid : palette.windowText
                                        font.pixelSize: 11
                                        font.weight: modelData.dim ? Font.Normal : Font.DemiBold
                                    }
                                }
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 2
                                radius: 1
                                color: Qt.rgba(palette.windowText.r, palette.windowText.g, palette.windowText.b, 0.1)
                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, barRow.modelData.fraction === undefined ? 0 : barRow.modelData.fraction))
                                    height: parent.height
                                    radius: parent.radius
                                    color: palette.accent
                                    // Fills from the leading edge, which swaps with the language.
                                    x: Tr.rtl ? parent.width - width : 0
                                }
                            }
                        }
                    }
                }

                // The CPU's own history, between the ring and the bars, newest at the trailing edge.
                Item {
                    id: sparkBox
                    x: Tr.rtl ? barsColumn.x + barsColumn.width + 18 : arcBox.x + arcBox.width + 14
                    width: Math.max(0, (Tr.rtl ? arcBox.x : barsColumn.x) - x - (Tr.rtl ? 14 : 18))
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom

                    Shape {
                        anchors.fill: parent
                        ShapePath {
                            strokeColor: palette.accent
                            strokeWidth: 1.6
                            fillColor: "transparent"
                            PathPolyline { path: tab.sparkPoints(sparkBox.width, sparkBox.height) }
                        }
                    }
                }
            }
        }

        Row {
            id: bottomRow
            width: parent.width
            height: tab.height - resourcesCard.height - tab.gap
            spacing: tab.gap
            layoutDirection: Tr.rtl ? Qt.RightToLeft : Qt.LeftToRight

            Card {
                id: prayerCard
                objectName: "prayerCard"
                width: (bottomRow.width - tab.gap) / 2
                minHeight: bottomRow.height
                title: Tr.t("Next prayer")
                subtitle: tab.hijriToday

                Item {
                    width: parent.width
                    height: prayerCard.bodyHeight

                    // The name is the one thing worth the middle of the card.
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Tr.rtl ? parent.width - width : 0
                        layoutDirection: Tr.rtl ? Qt.RightToLeft : Qt.LeftToRight
                        spacing: 8

                        Text {
                            id: prayerName
                            text: tab.nextPrayer ? tab.nextPrayer.name : Tr.t("Prayer times are off")
                            color: palette.windowText
                            font.pixelSize: 22
                            font.weight: Font.DemiBold
                        }
                        Row {
                            anchors.baseline: prayerName.baseline
                            layoutDirection: Tr.rtl ? Qt.RightToLeft : Qt.LeftToRight
                            spacing: 4

                            Repeater {
                                model: tab.nextPrayerIn
                                delegate: Text {
                                    required property var modelData
                                    text: modelData
                                    color: palette.mid
                                    font.pixelSize: 11
                                }
                            }
                        }
                    }

                    Row {
                        anchors.bottom: parent.bottom
                        x: Tr.rtl ? parent.width - width : 0
                        layoutDirection: Tr.rtl ? Qt.RightToLeft : Qt.LeftToRight
                        spacing: 6

                        Repeater {
                            model: tab.tomorrowParts
                            delegate: Text {
                                required property var modelData
                                text: modelData
                                color: palette.mid
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }

            Card {
                id: mediaCard
                objectName: "mediaCard"
                width: (bottomRow.width - tab.gap) / 2
                minHeight: bottomRow.height
                title: tab.player ? Tr.t("Now playing") : Tr.t("Weather")
                subtitle: tab.player ? (tab.player.track || "") : tab.weatherText

                Item {
                    width: parent.width
                    height: mediaCard.bodyHeight

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        text: tab.player ? (tab.player.artist || Tr.t("Nothing playing")) : tab.temperatureText
                        color: palette.windowText
                        font.pixelSize: tab.player ? 13 : 26
                        font.weight: tab.player ? Font.Normal : Font.DemiBold
                        elide: Text.ElideRight
                        horizontalAlignment: Tr.rtl ? Text.AlignRight : Text.AlignLeft
                    }
                }
            }
        }
    }
}
