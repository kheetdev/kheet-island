import QtQuick
import org.kde.kirigami as Kirigami

// A one-colour icon by its theme name. The common ones come from our own set (data/icons), so they
// match each other whatever icon theme is in use; the rest come from the theme.
Kirigami.Icon {
    property string name
    readonly property var own: [
        "audio-headphones",
        "audio-input-microphone",
        "audio-volume-high",
        "audio-volume-muted",
        "camera-photo-symbolic",
        "chronometer",
        "color-picker-symbolic",
        "configure",
        "document-edit-symbolic",
        "download-symbolic",
        "edit-copy-symbolic",
        "edit-delete-symbolic",
        "edit-find-symbolic",
        "edit-paste-symbolic",
        "edit-undo",
        "external-link-symbolic",
        "folder-download-symbolic",
        "go-home",
        "go-next",
        "go-previous",
        "link-symbolic",
        "media-playback-pause",
        "media-playback-start",
        "media-playlist-repeat",
        "media-playlist-shuffle",
        "media-repeat-single",
        "media-skip-backward",
        "media-skip-forward",
        "network-bluetooth-activated",
        "network-wireless",
        "network-wireless-disconnected",
        "notifications",
        "notifications-disabled",
        "overflow-menu",
        "pin-symbolic",
        "system-lock-screen-symbolic",
        "system-suspend-inhibited",
        "utilities-system-monitor-symbolic",
        "view-grid",
        "view-list-symbolic",
        "view-media-equalizer",
        "view-media-lyrics",
        "window-close-symbolic"
    ]

    // Settings, Look: "Use system icons". On the window, so every icon can see it without being told.
    readonly property bool system: Window.window !== null && Window.window.systemIcons === true

    // An icon theme draws the outline for the -symbolic name and the full-colour picture for the
    // plain one. The plain media names come out as solid discs in a dark pill, so ask for the
    // symbolic form. Our own set below is drawn as outlines already, so it needs nothing.
    readonly property var needsSymbolic: [
        "media-playback-start", "media-playback-pause", "media-skip-backward", "media-skip-forward",
        "media-playlist-repeat", "media-playlist-shuffle", "media-repeat-single",
        "view-media-lyrics", "view-media-equalizer",
        "audio-volume-high", "audio-volume-muted", "audio-headphones", "audio-input-microphone",
        "network-wireless", "network-bluetooth-activated",
        "notifications", "notifications-disabled"
    ]
    readonly property string themed: needsSymbolic.indexOf(name) >= 0 && !name.endsWith("-symbolic")
        ? name + "-symbolic" : name
    source: !system && own.includes(name) ? Qt.resolvedUrl("../data/icons/" + name + ".svg") : themed
    isMask: true
    // Our own are drawn at the size asked for, not the nearest standard icon size.
    roundToIconSize: system
}
