pragma Singleton
import QtQuick
import QtCore
import "i18n-ar.js" as Ar

// The interface's language, and the Hijri date setting that goes with it.
//
// Arabic is the default: the island is built for an Arabic-first desktop. Every label goes through
// Tr.t("English") and looks its Arabic up in i18n-ar.js; anything not translated yet stays in
// English rather than turning blank.
//
// Changing the language takes effect at once: the labels are bindings, so they re-evaluate, and the
// layout flips with them. The date and time formats follow `qtLocale`, so the calendar's month and
// day names come out in Arabic too.
QtObject {
    id: tr

    // The island's own settings file, so the language is one setting with everything else.
    //
    // No category: the keys live at the top of the file, under the [General] section that
    // QSettings writes for root-level keys, and src/main.cpp reads them there. With a category,
    // QSettings stores the group as [%General] and writes it back as a group named "General",
    // which neither side could read: the app started on its compiled-in defaults every time and
    // the language picked in Settings never survived a restart.
    property Settings settings: Settings {
        id: general
        // Set by main.cpp. Empty when the QML runs on its own (the tests), where Settings then uses
        // its usual place.
        location: (typeof islandConfigPath === "string" && islandConfigPath !== "")
                  ? "file://" + islandConfigPath : ""
        property string language: "ar"
        property bool hijri: true
        property bool arabicDigits: false
    }

    // "ar", "en", or "system" to follow Plasma.
    property alias language: general.language
    // Show the Hijri date beside the Gregorian one, from the Umm al-Qura table.
    property alias hijri: general.hijri
    // ٠١٢٣ instead of 0123, for the Hijri date only; the clock keeps the digits Plasma uses.
    property alias arabicDigits: general.arabicDigits

    readonly property string effectiveLanguage: language === "system"
        ? (Qt.locale().name.slice(0, 2) === "ar" ? "ar" : "en")
        : language

    // Right to left is Arabic. Everything that lays itself out asks this.
    readonly property bool rtl: effectiveLanguage === "ar"

    // For the date formatting: the month and day names come from here. Pass it to a date's
    // toLocaleDateString(date, format); Qt.formatDate takes no locale and warns if given one.
    readonly property var qtLocale: Qt.locale(effectiveLanguage === "ar" ? "ar" : "en")

    function t(text) {
        if (effectiveLanguage !== "ar")
            return text
        return Ar.STRINGS[text] !== undefined ? Ar.STRINGS[text] : text
    }

    // A dictionary pattern with its number filled in: "%1 min" and 5 give "5 دقيقة" in Arabic.
    function fill(pattern, value) {
        return t(pattern).replace("%1", value)
    }

    // ٠١٢٣ when asked for, for numbers this file prints itself.
    function num(value) {
        const s = String(value)
        if (!arabicDigits)
            return s
        let out = ""
        for (let i = 0; i < s.length; ++i) {
            const c = s.charCodeAt(i) - 48
            out += c >= 0 && c <= 9 ? "٠١٢٣٤٥٦٧٨٩"[c] : s[i]
        }
        return out
    }
}
