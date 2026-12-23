// Checks for choosing what the menu shows. The settings stay in memory.

import AppKit

@MainActor
enum MenuChoicesTests {
    static func run() {
        let expect = Tests.expect
        let defaults = MemoryDefaults()
        defaults.set([["title": "Copy month", "format": "yyyy-MM", "key": "m"]], forKey: "customFormats")
        let choices = MenuChoices(defaults: defaults)
        func names(_ entries: [CopyEntry]) -> String {
            entries.map(\.name).joined(separator: ", ")
        }

        print("Choosing what the menu shows")
        expect(names(choices.inMenu), "Today's date, Now in ISO8601 format, Now as filename string, UTC date and time, UTC time, Written date, Current week, New UUID, Month", "in the menu at first")
        expect(names(choices.available), "Evernote journal prefix, Hugo front matter template", "ready to add")
        expect("\(Set(choices.library.map(\.id)).count)", "\(choices.library.count)", "every item has its own ID")

        choices.setInMenu(choices.available[0], true)
        choices.setInMenu(choices.inMenu[6], false)
        choices.setInMenu(choices.inMenu.last!, false)
        let relaunched = MenuChoices(defaults: defaults)
        expect(names(relaunched.available), "Current week, Hugo front matter template, Month", "choices last")
        relaunched.setInMenu(relaunched.available[0], true)
        expect(names(relaunched.available), "Hugo front matter template, Month", "and can be undone")

        defaults.set(["week": false, "hugo": "yes"], forKey: "menuItems")
        expect(names(relaunched.available), "Current week, Evernote journal prefix, Hugo front matter template", "a value that isn't a yes or no is skipped, not the rest")

        defaults.set([["title": "Copy month", "format": "yyyy-MM"], ["title": "Copy month", "format": "MMMM", "key": "M"]], forKey: "customFormats")
        relaunched.setInMenu(relaunched.inMenu.last!, false)
        expect(relaunched.inMenu.last!.detail(at: Date(timeIntervalSince1970: 1_797_992_225)), "2026-12", "two formats can share a title")
        expect((relaunched.library.prefix(1) + relaunched.library.suffix(2)).map(\.keyLabel).joined(separator: ","), "⌘1,,⇧⌘M", "key labels")

        for entry in relaunched.inMenu { relaunched.setInMenu(entry, false) }
        expect("\(relaunched.inMenu.count)", "0", "the menu can be emptied")
    }
}

/// Settings that never reach the disk.
final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]

    override func object(forKey defaultName: String) -> Any? { values[defaultName] }
    override func set(_ value: Any?, forKey defaultName: String) { values[defaultName] = value }
}
