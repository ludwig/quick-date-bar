//
//  MenuChoices.swift
//  SimpleMenuBarApp
//

import Combine
import Foundation

/// Which items the menu shows. Saves only what the user changed, so an item
/// added in a later version starts wherever that version puts it.
@MainActor
final class MenuChoices: ObservableObject {
    private static let key = "menuItems"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Everything the app can copy. Read from the settings each time, so
    /// `defaults write` takes effect without relaunching.
    var library: [CopyEntry] { CopyEntry.builtIn + CopyEntry.custom(from: defaults) }
    var inMenu: [CopyEntry] { library.filter(isInMenu) }
    var available: [CopyEntry] { library.filter { !isInMenu($0) } }

    func isInMenu(_ entry: CopyEntry) -> Bool {
        changes[entry.id] ?? entry.startsInMenu
    }

    func setInMenu(_ entry: CopyEntry, _ inMenu: Bool) {
        objectWillChange.send()
        defaults.set(changes.merging([entry.id: inMenu]) { $1 }, forKey: Self.key)
    }

    private var changes: [String: Bool] {
        defaults.dictionary(forKey: Self.key)?.compactMapValues { $0 as? Bool } ?? [:]
    }
}
