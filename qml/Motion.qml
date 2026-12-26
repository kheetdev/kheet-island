pragma Singleton
import QtQuick

// One place for how things move. Every card, popout and later port takes its timing from here, so
// the interface moves the same way everywhere instead of each file inventing a duration.
QtObject {
    // Durations, in milliseconds. Short enough that the panel never feels like it is waiting.
    readonly property int fast: 120      // press, hover, state layers
    readonly property int normal: 220    // a card appearing, a value settling
    readonly property int slow: 400      // a surface opening or closing

    // Curves. Easing types are numbers in QML, so they can be held here and used directly.
    readonly property int enter: Easing.OutCubic    // something arriving
    readonly property int exit: Easing.InCubic      // something leaving
    readonly property int settle: Easing.OutBack    // a press that springs back
    readonly property int standard: Easing.InOutQuad // a value that changes in place

    // The press: the state layer's opacity and how far a card sinks.
    readonly property real pressOpacity: 0.10
    readonly property real hoverOpacity: 0.05
    readonly property real pressScale: 0.985
}
