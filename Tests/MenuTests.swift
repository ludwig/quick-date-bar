// Checks for the menu's items, the icon and its check mark. Nothing here adds
// an icon to the menu bar or registers the hotkey.

import AppKit

@MainActor
enum MenuTests {
    static func run() async {
        items()
        icon()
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
        // An evening when the UTC date is already the next day.
        let evening = Date(timeIntervalSince1970: 1_797_992_225) // 2026-12-22T18:17:05-08:00
        func describe(_ entry: CopyEntry, hotKeyActive: Bool = true) -> String {
            let item = entry.menuItem(at: evening, hotKeyActive: hotKeyActive)
            guard #available(macOS 14.4, *) else { return item.title }
            return "\(item.title) [\(item.keyEquivalent)] \(item.subtitle ?? "none")"
        }

        print("Menu items")
        let menu = [
            "Copy today's date [1] 2026-12-22, or ⌃⌥⌘D from any app",
            "Copy now in ISO8601 format [2] 2026-12-22T18:17:05-08:00",
            "Copy now as filename string [3] 2026_12_22__18_17_05",
            "Copy UTC date and time [4] 2026-12-23 02:17Z",
            "Copy UTC time [5] 02:17Z",
            "Copy written date [6] 22 Dec 2026",
            "Copy current week [w] 2026-W52",
            "Copy new UUID [u] a new random one each time",
            "Copy Evernote journal prefix [e] 2026-12-22: Tuesday... ",
            "Copy Hugo front matter template [f] six lines, dated now",
        ]
        expect("\(CopyEntry.builtIn.count)", "\(menu.count)", "number of built-in items")
        for (entry, expected) in zip(CopyEntry.builtIn, menu) {
            expect(describe(entry), expected, entry.title)
        }
        expect(describe(.todaysDate, hotKeyActive: false), "Copy today's date [1] 2026-12-22", "no hotkey hint when it isn't registered")
        expect("\(DateFormats.hugoFrontMatter(from: evening).split(separator: "\n").count)", "6", "Hugo template's line count")

        let saved: [Any] = [["title": "Copy month", "format": "yyyy-MM", "key": "m"], ["format": "yyyy"], ["title": "no format"]]
        expect(saved.compactMap(CopyEntry.custom).map { describe($0) }.joined(separator: "; "), "Copy month [m] 2026-12; Copy yyyy [] 2026", "custom formats")
    }

    private static func icon() {
        /// The colors of the calendar and its star in a menu bar like this.
        func colors(_ bar: NSAppearance.Name) -> String {
            let button = NSButton(image: StatusBarController.icon, target: nil, action: nil)
            button.isBordered = false
            button.frame.size = StatusBarController.icon.size
            button.appearance = NSAppearance(named: bar)
            let bitmap = button.bitmapImageRepForCachingDisplay(in: button.bounds)!
            button.cacheDisplay(in: button.bounds, to: bitmap)
            let scale = bitmap.pixelsWide / Int(button.bounds.width)
            // Counted from the top left.
            return [(3, 14), (9, 12)].map { x, y in
                let color = bitmap.colorAt(x: x * scale, y: y * scale)!
                return color.alphaComponent < 0.5 ? "clear" : color.brightnessComponent < 0.5 ? "black" : "white"
            }.joined(separator: ", star ")
        }

        print("Menu bar icon")
        Tests.expect(colors(.vibrantDark), "black, star white", "where the other icons are white")
        Tests.expect(colors(.vibrantLight), "white, star black", "where they are black")
    }

    private static func checkMark() async {
        let expect = Tests.expect
        let button = NSButton()
        func icon() -> String {
            button.image === StatusBarController.checkIcon ? "check mark" : button.image === StatusBarController.icon ? "calendar" : "other"
        }

        print("Check mark after a copy")
        let first = StatusBarController.flash(button, replacing: nil, for: .milliseconds(50))
        expect(icon(), "check mark", "right away")
        await first.value
        expect(icon(), "calendar", "a moment later")

        let earlier = StatusBarController.flash(button, replacing: nil, for: .milliseconds(50))
        let later = StatusBarController.flash(button, replacing: earlier, for: .milliseconds(150))
        await earlier.value
        expect(icon(), "check mark", "a second copy keeps it up")
        await later.value
        expect(icon(), "calendar", "after the second copy")
        expect("\(StatusBarController.checkIcon.size)", "\(StatusBarController.icon.size)", "same size, so nothing in the menu bar moves")
    }
}
