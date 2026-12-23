//
//  MenuChoices.swift
//  SimpleMenuBarApp
//

import Combine
import Foundation

/// Which items the menu shows, and the formats the user made. Saves only what
/// the user changed, so an item added in a later version starts wherever that
/// version puts it.
@MainActor
final class MenuChoices: ObservableObject {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Everything the app can copy. Read from the settings each time, so
    /// `defaults write` takes effect without relaunching.
    var library: [CopyEntry] { CopyEntry.builtIn + customFormats.compactMap(CopyEntry.custom) }
    var inMenu: [CopyEntry] { library.filter(isInMenu) }
    var available: [CopyEntry] { library.filter { !isInMenu($0) } }

    func isInMenu(_ entry: CopyEntry) -> Bool {
        changes[entry.id] ?? entry.startsInMenu
    }

    func setInMenu(_ entry: CopyEntry, _ inMenu: Bool) {
        changes[entry.id] = inMenu
    }

    /// Keys no item has yet. 0 and Q aren't listed: they're Restore and Quit.
    var freeKeys: [String] {
        let taken = Set(library.map(\.keyEquivalent))
        return "123456789abcdefghijklmnoprstuvwxyz".map(String.init).filter { !taken.contains($0) }
    }

    /// Adding the same draft again replaces it, so a double click makes one.
    func add(_ draft: FormatDraft) {
        customFormats = customFormats(without: draft.id) + [draft.saved]
    }

    /// Also forgets whether the menu showed it, so it starts there if it's
    /// added back.
    func delete(_ entry: CopyEntry) {
        customFormats = customFormats(without: entry.id)
        changes[entry.id] = nil
    }

    private func customFormats(without id: String) -> [Any] {
        customFormats.filter { CopyEntry.custom($0)?.id != id }
    }

    private var changes: [String: Bool] {
        get { defaults.dictionary(forKey: "menuItems")?.compactMapValues { $0 as? Bool } ?? [:] }
        set {
            objectWillChange.send()
            defaults.set(newValue, forKey: "menuItems")
        }
    }

    /// As they're saved, with any that can't be read.
    private var customFormats: [Any] {
        get { defaults.array(forKey: "customFormats") ?? [] }
        set {
            objectWillChange.send()
            defaults.set(newValue, forKey: "customFormats")
        }
    }
}
