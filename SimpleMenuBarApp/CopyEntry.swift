//
//  CopyEntry.swift
//  SimpleMenuBarApp
//

import Cocoa

/// One thing the app can copy: its title, the text it puts on the pasteboard,
/// and the smaller line under the title.
@MainActor
struct CopyEntry: Identifiable {
    /// Names the item in the user's settings, so it never changes.
    let id: String
    let title: String
    let keyEquivalent: String
    let render: (Date) -> String
    /// Shown under the title when the text itself wouldn't help.
    var note: String?
    /// The global hotkey that copies the same thing.
    var hotKey: String?
    /// Whether the menu shows it before the user has chosen.
    var startsInMenu = true

    /// The title as the Settings window lists it, e.g. "Today's date".
    var name: String {
        let name = title.hasPrefix("Copy ") ? title.dropFirst(5) : title[...]
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    /// Its key while the menu is open. A capital letter needs Shift.
    var keyLabel: String {
        guard !keyEquivalent.isEmpty else { return "" }
        let shift = keyEquivalent == keyEquivalent.lowercased() ? "" : "⇧"
        return "\(shift)⌘\(keyEquivalent.uppercased())"
    }

    /// What it would copy at `date`, or its note.
    func detail(at date: Date) -> String {
        note ?? render(date)
    }

    /// An item whose text comes from a DateFormatter pattern.
    static func pattern(
        _ id: String, _ title: String, _ pattern: String, key: String,
        utc: Bool = false, startsInMenu: Bool = true
    ) -> CopyEntry {
        CopyEntry(id: id, title: title, keyEquivalent: key, render: {
            DateFormats.string(pattern, from: $0, in: utc ? .gmt : .current)
        }, startsInMenu: startsInMenu)
    }

    static let todaysDate = CopyEntry(
        id: "date",
        title: "Copy today's date",
        keyEquivalent: "1",
        render: { DateFormats.string(DateFormats.date, from: $0) },
        hotKey: "⌃⌥⌘D"
    )

    static let builtIn: [CopyEntry] = [
        todaysDate,
        CopyEntry(id: "iso8601", title: "Copy now in ISO8601 format", keyEquivalent: "2", render: DateFormats.iso8601),
        pattern("filename", "Copy now as filename string", DateFormats.filename, key: "3"),
        pattern("utcDateTime", "Copy UTC date and time", DateFormats.utcDateTime, key: "4", utc: true),
        pattern("utcTime", "Copy UTC time", DateFormats.utcTime, key: "5", utc: true),
        pattern("written", "Copy written date", DateFormats.written, key: "6"),
        pattern("week", "Copy current week", DateFormats.week, key: "w"),
        CopyEntry(
            id: "uuid",
            title: "Copy new UUID",
            keyEquivalent: "u",
            render: { _ in UUID().uuidString.lowercased() },
            note: "a new random one each time"
        ),
        pattern("evernote", "Copy Evernote journal prefix", DateFormats.journalPrefix, key: "e", startsInMenu: false),
        CopyEntry(
            id: "hugo",
            title: "Copy Hugo front matter template",
            keyEquivalent: "f",
            render: DateFormats.hugoFrontMatter,
            note: "six lines, dated now",
            startsInMenu: false
        ),
    ]

    /// The item to show in the menu, with what it would copy at `date`.
    func menuItem(at date: Date, hotKeyActive: Bool) -> NSMenuItem {
        var detail = detail(at: date)
        if let hotKey, hotKeyActive {
            detail += ", or \(hotKey) from any app"
        }
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: keyEquivalent)
        if #available(macOS 14.4, *) {
            item.subtitle = detail
        } else {
            item.title += " (\(detail))"
        }
        return item
    }

    /// User-defined patterns from the `customFormats` default: an array of
    /// dictionaries with `format` (DateFormatter pattern), optional `title`,
    /// and optional single-character `key`. Example:
    ///
    ///     defaults write com.SixtyThreeBooks.SimpleMenuBarApp customFormats \
    ///         -array-add '{ title = "Copy month"; format = "yyyy-MM"; key = "m"; }'
    static func custom(from defaults: UserDefaults = .standard) -> [CopyEntry] {
        let raw = defaults.array(forKey: "customFormats") as? [[String: Any]] ?? []
        return raw.compactMap { dict in
            guard let format = dict["format"] as? String, !format.isEmpty else { return nil }
            let title = dict["title"] as? String ?? "Copy \(format)"
            let key = dict["key"] as? String ?? ""
            return pattern("custom: \(title) \(format)", title, format, key: String(key.prefix(1)))
        }
    }
}
