import QtQuick
import QtTest
import "../qml/logic.js" as L
import "../qml/weather.js" as W

// The text the interface builds rather than looks up: day names, times, lengths, the weather's
// words. These are the strings that stayed English when only the labels were translated, so they
// are checked in both languages rather than trusting the dictionary alone.
TestCase {
    name: "generatedText"

    readonly property var day: new Date(2026, 9, 23)   // Friday 23 October 2026

    function test_day_and_month_names() {
        compare(L.dateText(day, "en"), "Fri 23 Oct")
        compare(L.dateText(day, "ar"), "الجمعة 23 أكتوبر")
        compare(L.dayName(day, day, "en"), "Today")
        compare(L.dayName(day, day, "ar"), "اليوم")
        const tomorrow = new Date(2026, 9, 24)
        compare(L.dayName(tomorrow, day, "en"), "Tomorrow")
        compare(L.dayName(tomorrow, day, "ar"), "غداً")
        const later = new Date(2026, 10, 12)
        compare(L.dayName(later, day, "en"), "Thu 12 Nov")
        compare(L.dayName(later, day, "ar"), "الخميس 12 نوفمبر")
    }

    function test_clock_and_lengths() {
        const afternoon = new Date(2026, 9, 23, 15, 45)
        compare(L.clockTime(afternoon, true, "en"), "3:45 PM")
        // An Arabic time carries a leading RLM: a string that starts with a digit is laid out left
        // to right by Qt, which puts "م" on the wrong side of the number without the marker.
        compare(L.clockTime(afternoon, true, "ar"), "\u200F3:45 م")
        compare(L.clockTime(afternoon, false, "ar"), "\u200F15:45")
        compare(L.lengthText(45, "en"), "45 min")
        compare(L.lengthText(45, "ar"), "45 دقيقة")
        compare(L.lengthText(80, "en"), "1 h 20 min")
        compare(L.lengthText(80, "ar"), "1 ساعة 20 دقيقة")
    }

    function test_all_day_and_relative() {
        const ev = { start: new Date(2026, 9, 23).toISOString(), end: new Date(2026, 9, 23, 1).toISOString(), allDay: true }
        compare(L.eventWhen(ev, false, "en"), "All day")
        compare(L.eventWhen(ev, false, "ar"), "طوال اليوم")
        compare(L.eventDetail(ev, day, true, "ar"), "طوال اليوم")
    }

    function test_battery_words() {
        compare(L.batteryTooltip(82, "Charging", 80, "en"), "82% · Charging · 1 h 20 min until full")
        compare(L.batteryTooltip(82, "Charging", 80, "ar"), "82% · تشحن · 1 ساعة 20 دقيقة حتى الامتلاء")
        compare(L.batteryTooltip(100, "Full", -1, "ar"), "100% · مكتملة الشحن")
    }

    function test_weather_words() {
        compare(W.describe(0, "en").text, "Clear")
        compare(W.describe(0, "ar").text, "صافٍ")
        compare(W.describe(2, "en").text, "Partly cloudy")
        compare(W.describe(2, "ar").text, "غائم جزئياً")
        compare(W.describe(61, "ar").text, "مطر")
        // The icon name never changes with the language.
        compare(W.describe(61, "ar").icon, "weather-showers")
    }

    function test_every_generated_string_is_translated() {
        // Nothing may fall through to English: each of these must differ from its English form.
        const pairs = [
            [L.dateText(day, "en"), L.dateText(day, "ar")],
            [L.lengthText(80, "en"), L.lengthText(80, "ar")],
            [L.batteryTooltip(45, "Discharging", 125, "en"), L.batteryTooltip(45, "Discharging", 125, "ar")],
            [W.describe(95, "en").text, W.describe(95, "ar").text]
        ]
        for (const [en, ar] of pairs)
            verify(en !== ar, "still English: " + en)
    }
}
