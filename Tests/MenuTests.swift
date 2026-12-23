// Checks for the menu's items and the icon's check mark. Nothing here adds an
// icon to the menu bar or registers the hotkey.

import AppKit

@MainActor
enum MenuTests {
    static func run() async {
        items()
        await checkMark()
    }

    private static func items() {
        let expect = Tests.expect
        setenv("TZ", "America/Los_Angeles", 1)
        NSTimeZone.resetSystemTimeZone()
        defer {
            unsetenv("TZ")
            NSTimeZone.resetSystemTimeZone()
        }
        let noon = Date(timeIntervalSince1970: 1_798_056_000) // 2026-12-23T12:00:00-08:00
        func describe(_ entry: CopyEntry, hotKeyActive: Bool = true) -> String {
            let item = entry.menuItem(at: noon, hotKeyActive: hotKeyActive)
            guard #available(macOS 14.4, *) else { return item.title }
            return "\(item.title) [\(item.keyEquivalent)] \(item.subtitle ?? "none")"
        }

        print("Menu items")
        let menu = [
            "Copy today's date [1] 2026-12-23, or ⌃⌥⌘D from any app",
            "Copy now in ISO8601 format [2] 2026-12-23T12:00:00-08:00",
            "Copy now as filename string [3] 2026_12_23__12_00_00",
            "Copy current week [w] 2026-W52",
            "Copy Evernote journal prefix [e] 2026-12-23: Wednesday... ",
            "Copy Hugo front matter template [f] six lines, dated now",
            "Copy new UUID [u] a new random one each time",
        ]
        expect("\(CopyEntry.builtIn.count)", "\(menu.count)", "number of built-in items")
        for (entry, expected) in zip(CopyEntry.builtIn, menu) {
            expect(describe(entry), expected, entry.title)
        }
        expect(describe(.todaysDate, hotKeyActive: false), "Copy today's date [1] 2026-12-23", "no hotkey hint when it isn't registered")
        expect("\(DateFormats.hugoFrontMatter(from: noon).split(separator: "\n").count)", "6", "Hugo template's line count")

        let suite = "quick-date-bar-tests"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set([["title": "Copy month", "format": "yyyy-MM", "key": "m"], ["format": "yyyy"], ["title": "no format"]], forKey: "customFormats")
        expect(CopyEntry.custom(from: defaults).map { describe($0) }.joined(separator: "; "), "Copy month [m] 2026-12; Copy yyyy [] 2026", "custom formats")
    }

    private static func checkMark() async {
        let expect = Tests.expect
        let button = NSButton()
        func icon() -> String {
            button.image === StatusBarController.checkIcon ? "check mark" : button.image === StatusBarController.icon ? "calendar" : "other"
        }

        print("Check mark after a copy")
        let first = StatusBarController.flash(button, for: .milliseconds(50))
        expect(icon(), "check mark", "right away")
        await first.value
        expect(icon(), "calendar", "a moment later")

        let earlier = StatusBarController.flash(button, for: .milliseconds(50))
        earlier.cancel()
        let later = StatusBarController.flash(button, for: .milliseconds(150))
        await earlier.value
        expect(icon(), "check mark", "a second copy keeps it up")
        await later.value
        expect(icon(), "calendar", "after the second copy")
        expect("\(StatusBarController.checkIcon.size)", "\(StatusBarController.icon.size)", "same size, so nothing in the menu bar moves")
    }
}
