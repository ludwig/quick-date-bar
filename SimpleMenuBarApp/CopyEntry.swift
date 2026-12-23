//
//  CopyEntry.swift
//  SimpleMenuBarApp
//

import Cocoa

/// One copyable menu item: its title, the text it puts on the pasteboard, and
/// the smaller line under the title.
@MainActor
struct CopyEntry {
    let title: String
    let keyEquivalent: String
    let render: (Date) -> String
    /// Shown under the title when the text itself wouldn't help.
    var note: String?
    /// The global hotkey that copies the same thing.
    var hotKey: String?

    /// An item whose text comes from a DateFormatter pattern.
    static func pattern(_ title: String, _ pattern: String, key: String, utc: Bool = false) -> CopyEntry {
        CopyEntry(title: title, keyEquivalent: key, render: {
            DateFormats.string(pattern, from: $0, in: utc ? .gmt : .current)
        })
    }

    static let todaysDate = CopyEntry(
        title: "Copy today's date",
        keyEquivalent: "1",
        render: { DateFormats.string(DateFormats.date, from: $0) },
        hotKey: "⌃⌥⌘D"
    )

    static let builtIn: [CopyEntry] = [
        todaysDate,
        CopyEntry(title: "Copy now in ISO8601 format", keyEquivalent: "2", render: DateFormats.iso8601),
        pattern("Copy now as filename string", DateFormats.filename, key: "3"),
        pattern("Copy UTC date and time", DateFormats.utcDateTime, key: "4", utc: true),
        pattern("Copy UTC time", DateFormats.utcTime, key: "5", utc: true),
        pattern("Copy written date", DateFormats.written, key: "6"),
        pattern("Copy current week", DateFormats.week, key: "w"),
        CopyEntry(
            title: "Copy new UUID",
            keyEquivalent: "u",
            render: { _ in UUID().uuidString.lowercased() },
            note: "a new random one each time"
        ),
        pattern("Copy Evernote journal prefix", DateFormats.journalPrefix, key: "e"),
        CopyEntry(
            title: "Copy Hugo front matter template",
            keyEquivalent: "f",
            render: DateFormats.hugoFrontMatter,
            note: "six lines, dated now"
        ),
    ]

    /// The item to show in the menu, with what it would copy at `date`.
    func menuItem(at date: Date, hotKeyActive: Bool) -> NSMenuItem {
        var detail = note ?? render(date)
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
            return pattern(title, format, key: String(key.prefix(1)))
        }
    }
}
