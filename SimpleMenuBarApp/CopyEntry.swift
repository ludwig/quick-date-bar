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
    /// Whether the user made it, so it can be deleted.
    var isCustom = false
    /// A format without a name goes by its pattern.
    var isNamed = true

    /// The title as the Settings window lists it, e.g. "Today's date". A pattern
    /// stays as it is, since a capital letter would mean something else.
    var name: String {
        let name = title.hasPrefix("Copy ") ? title.dropFirst(5) : title[...]
        return isNamed ? name.prefix(1).uppercased() + name.dropFirst() : String(name)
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

    /// A format of the user's own, from one entry of the `customFormats` setting:
    /// a dictionary with `format` (DateFormatter pattern), and optional `title`,
    /// single-character `key`, `utc` and `id`. Settings writes them, and so
    /// can the Terminal:
    ///
    ///     defaults write com.SixtyThreeBooks.SimpleMenuBarApp customFormats \
    ///         -array-add '{ title = "Copy month"; format = "yyyy-MM"; key = "m"; }'
    static func custom(_ saved: Any) -> CopyEntry? {
        guard let saved = saved as? [String: Any], let format = saved["format"] as? String, !format.isEmpty else { return nil }
        let title = saved["title"] as? String ?? "Copy \(format)"
        let key = saved["key"] as? String ?? ""
        // One from the Terminal has no ID of its own.
        let id = saved["id"] as? String ?? "custom: \(title) \(format)"
        // The Terminal saves a yes or no as text.
        let utc = (saved["utc"] as AnyObject?)?.boolValue ?? false
        var entry = pattern(id, title, format, key: String(key.prefix(1)), utc: utc)
        entry.isCustom = true
        entry.isNamed = title != "Copy \(format)"
        return entry
    }
}

/// A format being made in Settings.
struct FormatDraft {
    var id = UUID().uuidString
    var format = ""
    var name = ""
    var key = ""
    var utc = false

    /// Whether it gives any text. DateFormatter leaves out a letter it doesn't
    /// know, and can leave out the rest with it.
    var isUsable: Bool {
        !DateFormats.string(format, from: .now).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// What's wrong with its year, when that's likely a slip. YYYY is the year
    /// the week belongs to, so it goes with a week number and yyyy with a date.
    /// The other one looks right until a few days around New Year.
    var yearWarning: String? {
        // Every second piece is in quotes.
        let letters = Set(format.split(separator: "'", omittingEmptySubsequences: false)
            .enumerated().filter { $0.offset.isMultiple(of: 2) }.flatMap(\.element))
        if letters.contains("Y"), !letters.contains("w") {
            return "YYYY gives the wrong year around New Year. Use yyyy."
        }
        if letters.contains("y"), letters.contains("w"), letters.isDisjoint(with: "MLdDQq") {
            return "With ww, yyyy is wrong around New Year. Use YYYY."
        }
        return nil
    }

    /// The entry `CopyEntry.custom` reads back.
    var saved: [String: Any] {
        let name = name.trimmingCharacters(in: .whitespaces)
        let title = name.hasPrefix("Copy ") ? name : "Copy \(name.isEmpty ? format : name)"
        return ["id": id, "title": title, "format": format, "key": key, "utc": utc]
    }
}
