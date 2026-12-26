import QtQuick

// The island's card. Every panel card is built from this, so the radius, the shadow, the way it
// answers a press and the shape of its header are decided once, here.
//
//   Card {
//       title: Tr.t("Resources")
//       subtitle: Tr.t("This machine")
//       actions: [ ... ]           // anything put here lands at the trailing end of the header
//       Label { }                  // the default property is the body
//   }
Item {
    id: card

    // One radius scale for the whole interface: 16 for cards, half of it for anything inside.
    readonly property int radius: 16
    readonly property int innerRadius: 8

    property string title: ""
    property string subtitle: ""
    // A small dim line at the end of the header, right of the title in English and left in Arabic.
    property string note: ""

    // The body, and the header's trailing slot.
    default property alias content: body.data
    property alias actions: actionSlot.data

    // A card that is given a height rather than growing with its content. The body area below the
    // header is then a box the card's content can anchor inside, which is how the dashboard cards
    // fill a column instead of stacking at the top of it.
    property real minHeight: 0
    readonly property real bodyHeight: bodyBox.height

    // A card that does something is pressable; one that only shows numbers is not.
    property bool interactive: false
    readonly property bool hovered: area.containsMouse
    readonly property bool pressed: area.pressed
    signal clicked()

    implicitWidth: 320
    implicitHeight: surface.height

    // Two layers of shadow: a tight one that seats the card on the island, and a wider, fainter one
    // that lifts it. Drawn as rounded rectangles rather than a blur effect: a ShaderEffect per card
    // would cost this APU more than the shadow is worth, and the island is already on a dark base.
    Rectangle {
        anchors.fill: surface
        anchors.margins: -1
        anchors.topMargin: -1
        anchors.bottomMargin: -3
        radius: card.radius + 2
        color: "#000000"
        opacity: 0.35
    }
    Rectangle {
        anchors.fill: surface
        anchors.margins: -6
        anchors.bottomMargin: -10
        radius: card.radius + 8
        color: "#000000"
        opacity: 0.12
    }

    Rectangle {
        id: surface
        width: parent.width
        height: Math.max(column.height + 28, card.minHeight)
        radius: card.radius
        // The card surface stays the island's own base: the accent is for what is inside it, never
        // for the surface, or it reads as a wash over a bright wallpaper.
        color: palette.base
        border.width: 1
        border.color: card.hovered && card.interactive ? palette.button : Qt.rgba(palette.button.r,
                            palette.button.g, palette.button.b, 0.6)

        // The state layer: the same surface, tinted by the text colour, so it works in dark, light
        // and glass without a second palette.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: palette.windowText
            opacity: card.pressed ? Motion.pressOpacity : card.hovered && card.interactive ? Motion.hoverOpacity : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.standard } }
        }

        Column {
            id: column
            x: 14
            y: 12
            width: parent.width - 28
            spacing: 10

            Row {
                id: headerRow
                width: parent.width
                height: Math.max(titleColumn.height, actionSlot.height)
                spacing: 8

                // Mirrors with the layout: in Arabic the title starts on the right.
                layoutDirection: Tr.rtl ? Qt.RightToLeft : Qt.LeftToRight

                Column {
                    id: titleColumn
                    width: parent.width - actionSlot.width - (actionSlot.width > 0 ? parent.spacing : 0)
                    spacing: 1
                    visible: card.title !== "" || card.subtitle !== ""

                    Text {
                        width: parent.width
                        text: card.title
                        visible: text !== ""
                        color: palette.windowText
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        horizontalAlignment: Tr.rtl ? Text.AlignRight : Text.AlignLeft
                    }
                    Text {
                        width: parent.width
                        text: card.subtitle
                        visible: text !== ""
                        color: palette.mid
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        horizontalAlignment: Tr.rtl ? Text.AlignRight : Text.AlignLeft
                    }
                }

                Row {
                    id: actionSlot
                    spacing: 6
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item {
                id: bodyBox
                width: parent.width
                // With a height given, the body is a box of exactly the room the card has left, so
                // a child can anchor to its middle; without one it is as tall as its content.
                height: card.minHeight > 0 ? Math.max(0, card.minHeight - 38 - headerRow.height) : body.implicitHeight

                Column {
                    id: body
                    width: parent.width
                    spacing: 8
                }
            }
        }
    }

    // The note sits under the header, in the body's own column, so it never pushes the title around.
    Text {
        parent: surface
        x: 14
        y: surface.height - height - 10
        width: surface.width - 28
        text: card.note
        visible: text !== ""
        color: palette.mid
        font.pixelSize: 11
        elide: Text.ElideRight
        horizontalAlignment: Tr.rtl ? Text.AlignRight : Text.AlignLeft
    }

    MouseArea {
        id: area
        anchors.fill: surface
        enabled: card.interactive
        hoverEnabled: true
        cursorShape: card.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: card.clicked()
    }
}
