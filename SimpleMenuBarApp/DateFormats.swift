//
//  DateFormats.swift
//  SimpleMenuBarApp
//

import Foundation

/// Date-to-string rendering for every menu item.
///
/// Deliberately free of AppKit so it can be compiled and exercised with plain
/// `swiftc` (see `just test`). Formatters aren't cached: filling the whole menu
/// takes about a third of a millisecond, and a new formatter always uses the
/// current time zone.
enum DateFormats {
    static let date = "yyyy-MM-dd"
    /// Week-based year plus ISO week, e.g. 2025-12-29 -> 2026-W01.
    static let week = "YYYY-'W'ww"
    static let filename = "yyyy_MM_dd__HH_mm_ss"
    static let written = "d MMM yyyy"
    // The Z marks both of these as UTC.
    static let utcDateTime = "yyyy-MM-dd HH:mm'Z'"
    static let utcTime = "HH:mm'Z'"
    // See https://www.unicode.org/reports/tr35/tr35-dates.html#Date_Format_Patterns
    static let journalPrefix = "yyyy-MM-dd: EEEE... "

    static func string(_ pattern: String, from date: Date, in timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        // Fixed locale so digits and separators stay ASCII regardless of the
        // system locale; these strings feed filenames, front matter, and logs.
        formatter.locale = Locale(identifier: "en_US_POSIX")
        // ISO 8601 calendar so `ww` and `YYYY` follow Monday-start weeks with
        // the four-day rule instead of the locale's Sunday-start weeks.
        formatter.calendar = Calendar(identifier: .iso8601)
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }

    /// Local time with offset, e.g. 2026-09-10T00:15:30-07:00.
    static func iso8601(from date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZoneSeparator: .colon, timeZone: .current))
    }

    static func hugoFrontMatter(from date: Date) -> String {
        """
        ---
        title: "Your title here"
        date: \(iso8601(from: date))
        tags: []
        draft: false
        ---
        """
    }
}
