// Checks for the formats a user makes and deletes. The settings stay in memory.

import Foundation

@MainActor
enum CustomFormatTests {
    static func run() {
        making()
        deleting()
    }

    private static func making() {
        let expect = Tests.expect
        let evening = Date(timeIntervalSince1970: 1_797_992_225) // 2026-12-23T02:17:05Z
        let defaults = MemoryDefaults()
        let choices = MenuChoices(defaults: defaults)
        /// The menu's last item, as the next launch would show it.
        func last() -> String {
            let entry = MenuChoices(defaults: defaults).inMenu.last!
            return "\(entry.title) [\(entry.keyEquivalent)] \(entry.detail(at: evening))"
        }

        print("Making a format")
        expect(choices.freeKeys.joined(), "789abcdghijklmnoprstvxyz", "keys to choose from")
        choices.add(FormatDraft(format: "yyyy-MM", name: "month", key: "m"))
        expect(last(), "Copy month [m] 2026-12", "it goes at the end of the menu")
        expect(choices.freeKeys.joined(), "789abcdghijklnoprstvxyz", "its key is taken")
        choices.add(FormatDraft(format: "HH:mm 'UTC'", name: " Copy UTC clock ", utc: true))
        expect(last(), "Copy UTC clock [] 02:17 UTC", "in UTC, with a name that already says Copy")
        choices.add(FormatDraft(format: "yyyy"))
        choices.add(FormatDraft(format: "yyyy"))
        expect(last(), "Copy yyyy [] 2026", "without a name")
        expect(choices.library.suffix(2).map(\.name).joined(separator: ", "), "yyyy, yyyy", "Settings lists it by its pattern, as typed")
        expect("\(Set(choices.library.map(\.id)).count)", "\(choices.library.count)", "the same format twice is two items")

        let day = FormatDraft(format: "dd", name: "day")
        choices.add(day)
        choices.add(day)
        expect("\(choices.library.count { $0.name == "Day" })", "1", "pressing Add twice makes one")
        let typed = CopyEntry.custom(["format": "HH:mm", "utc": "YES"]) // the Terminal saves it as text
        expect(typed?.detail(at: evening) ?? "none", "02:17", "UTC from the Terminal")

        let usable = ["", " ", "n", "yyyy", "'at'"].map { FormatDraft(format: $0).isUsable }
        expect("\(usable)", "[false, false, false, true, true]", "a format has to give some text")

        let years = [
            ("yyyy-MM-dd", "fine"), ("yyyy 'Year'", "fine"), (DateFormats.week, "fine"), ("yyyy-MM-dd 'W'ww", "fine"),
            ("YYYY-MM-dd", "Use yyyy."), ("d.M.YY", "Use yyyy."), ("YYYY 'week'", "Use yyyy."),
            ("yyyy-'W'ww", "Use YYYY."), ("yyyy-'W'ww-e", "Use YYYY."),
        ]
        for (format, advice) in years {
            expect(FormatDraft(format: format).yearWarning.map { String($0.suffix(9)) } ?? "fine", advice, "the year in \(format)")
        }
    }

    private static func deleting() {
        let expect = Tests.expect
        // The way `defaults write` leaves them, two of them unreadable.
        let byHand: [Any] = [["title": "Copy month", "format": "yyyy-MM", "key": "m"], ["title": "no format"], "not a format"]
        let defaults = MemoryDefaults()
        defaults.set(byHand, forKey: "customFormats")
        let choices = MenuChoices(defaults: defaults)
        func own() -> String {
            choices.library.filter(\.isCustom).map(\.name).joined(separator: ", ")
        }

        print("Deleting a format")
        expect(own(), "Month", "one that can't be read doesn't hide the rest")
        choices.add(FormatDraft(format: "yyyy", name: "year"))
        choices.add(FormatDraft(format: "dd", name: "day"))
        expect(own(), "Month, Year, Day", "before")
        choices.delete(choices.library.first { $0.name == "Year" } ?? .todaysDate)
        expect(own(), "Month, Day", "only that one goes")
        expect("\(defaults.array(forKey: "customFormats")?.count ?? 0)", "4", "the unreadable ones stay in the settings")

        let month = choices.library.first { $0.name == "Month" } ?? .todaysDate
        choices.setInMenu(month, false)
        choices.delete(month)
        expect(own(), "Day", "one the menu didn't show")
        defaults.set(byHand, forKey: "customFormats")
        expect(choices.inMenu.last!.name, "Month", "it starts in the menu when it's added back")
    }
}
