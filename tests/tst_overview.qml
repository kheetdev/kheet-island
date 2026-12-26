import QtQuick
import QtTest
import "../qml"
import "../qml" as Island

// The Overview tab: three cards built from this machine's numbers, and nothing running while the
// tab is closed. The stats and prayer objects are stubs shaped like the real ones, so this test
// does not need the C++ side and can run anywhere.
TestCase {
    name: "overview"

    // This file asserts the Arabic interface, so it pins Arabic rather than inheriting it.
    function initTestCase() {
        Tr.language = "ar"
        Tr.hijri = true
    }

    when: windowShown

    readonly property var stubStats: ({
        cpuPercent: 42,
        gpuPercent: 7,
        memUsed: 3.2 * 1024 * 1024 * 1024,
        memTotal: 6.7 * 1024 * 1024 * 1024,
        diskFree: 120 * 1024 * 1024 * 1024,
        diskTotal: 480 * 1024 * 1024 * 1024,
        useHistory: [10, 30, 20, 55, 42],
        sample: function () {}
    })

    // The shape the prayer source has: next(nowMs) and day(offset).
    function stubPrayers() {
        const base = new Date(2026, 11, 26, 18, 0).getTime()
        return {
            next: function () { return { key: "isha", name: "العشاء", ms: base + 95 * 60000 } },
            day: function (offset) {
                return [{ key: "fajr", name: "الفجر", ms: base + (24 + 5) * 3600000 * (offset || 1) }]
            }
        }
    }

    Component {
        id: tabComp
        Island.OverviewTab {
            width: 760
            height: 420
            stats: stubStats
            prayers: stubPrayers()
            now: () => new Date(2026, 11, 26, 18, 0)
        }
    }

    function find(item, name) {
        if (item.objectName === name)
            return item
        for (let i = 0; i < item.children.length; ++i) {
            const hit = find(item.children[i], name)
            if (hit)
                return hit
        }
        return null
    }

    function texts(item, out) {
        if (item.text !== undefined && item.text !== "")
            out.push(item.text)
        for (let i = 0; i < item.children.length; ++i)
            texts(item.children[i], out)
        return out
    }

    function test_cards_build() {
        const tab = createTemporaryObject(tabComp, this)
        verify(tab)
        verify(find(tab, "resourcesCard"), "resources card")
        verify(find(tab, "prayerCard"), "prayer card")
        verify(find(tab, "mediaCard"), "media card")
    }

    function test_resources_show_the_machines_numbers() {
        const tab = createTemporaryObject(tabComp, this)
        const all = texts(tab, [])
        verify(all.indexOf("42%") >= 0, "the CPU figure: " + all.join(" | "))
        // 3.2 of 6.7 GiB, in the interface's own words.
        verify(all.some(t => t.indexOf("3.2") === 0), "the memory figure: " + all.join(" | "))
        verify(all.some(t => t.indexOf("120") === 0), "the disk figure: " + all.join(" | "))
    }

    function test_prayer_and_hijri() {
        const tab = createTemporaryObject(tabComp, this)
        const all = texts(tab, [])
        verify(all.indexOf("العشاء") >= 0, "the next prayer: " + all.join(" | "))
        // 26 December 2026 is 17 Rajab 1448.
        verify(all.some(t => t.indexOf("رجب") >= 0), "the Hijri date: " + all.join(" | "))
        // 95 minutes away, written as the interface writes lengths.
        verify(all.some(t => t.indexOf("ساعة") >= 0 || t.indexOf("دقيقة") >= 0), "the countdown: " + all.join(" | "))
    }

    function test_weather_card_when_nothing_is_playing() {
        const tab = createTemporaryObject(tabComp, this)
        tab.player = null
        tab.weather = { code: 2, temperature: 21 }
        const all = texts(tab, [])
        verify(all.indexOf("غائم جزئياً") >= 0, "the weather word: " + all.join(" | "))
        verify(all.indexOf("21°") >= 0, "the temperature: " + all.join(" | "))
    }

    // A window of its own, because an Item that is not in a shown window always reports
    // visible: false and would make this test pass without testing anything.
    Component {
        id: windowComp
        Window {
            width: 760
            height: 420
            visible: true
            Island.OverviewTab {
                id: tabInWindow
                anchors.fill: parent
                stats: stubStats
                prayers: stubPrayers()
                now: () => new Date(2026, 11, 26, 18, 0)
            }
        }
    }

    function test_nothing_runs_while_the_tab_is_closed() {
        // The tab is loaded behind a Loader that is only active while it is open; this checks the
        // other half of that promise, that the tab's own timer is off until it is shown.
        const win = createTemporaryObject(windowComp, this)
        verify(win)
        waitForRendering(win.contentItem)
        const tab = win.contentItem.children[0]
        verify(tab, "the tab is in the window")
        let timer = null
        // A Timer is not an Item, so it is in the tab's data rather than its visual children.
        for (let i = 0; i < tab.data.length; ++i) {
            if (tab.data[i].objectName === "refreshTimer")
                timer = tab.data[i]
        }
        verify(timer, "the tab has a timer")
        verify(timer.running, "the timer runs while the tab is open")
        tab.visible = false
        verify(!timer.running, "the timer stops when the tab is hidden")
    }

    function test_english_and_arabic_agree_on_the_shape() {
        const tab = createTemporaryObject(tabComp, this)
        const before = texts(tab, []).length
        Tr.language = "en"
        const english = texts(tab, [])
        Tr.language = "ar"
        const arabic = texts(tab, [])
        compare(english.length, arabic.length)
        compare(before, arabic.length)
        // The numbers are the same numbers in both languages.
        verify(english.indexOf("42%") >= 0 && arabic.indexOf("42%") >= 0)
    }
}
