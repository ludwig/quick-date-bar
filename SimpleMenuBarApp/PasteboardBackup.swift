//
//  PasteboardBackup.swift
//  SimpleMenuBarApp
//

import Cocoa

/// Writes strings to the pasteboard while keeping whatever the user had there,
/// so an accidental copy can be undone.
final class PasteboardBackup {
    private let pasteboard: NSPasteboard
    private var savedItems: [NSPasteboardItem] = []
    /// The pasteboard's change count right after this app last wrote to it.
    private var ownChangeCount: Int?

    /// Tests pass a private pasteboard, so they never touch the clipboard.
    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    var hasBackup: Bool {
        !savedItems.isEmpty
    }

    /// Whether reading the general pasteboard is allowed without an alert.
    ///
    /// Since macOS 15.4 a programmatic read of the general pasteboard shows a
    /// "paste from other apps" alert unless the user chose Always Allow in
    /// System Settings. `.default` means the app has never triggered the alert;
    /// the first read shows it once and flips the state to `.ask`. That one
    /// alert is deliberate: an app only appears in the Paste from Other Apps
    /// settings pane after it has triggered the alert. Under `.ask` every read
    /// would prompt again, so the snapshot is skipped until the user picks
    /// Always Allow.
    var isReadAllowed: Bool {
        guard #available(macOS 15.4, *) else { return true }
        switch pasteboard.accessBehavior {
        case .default, .alwaysAllow:
            return true
        case .ask, .alwaysDeny:
            return false
        @unknown default:
            return false
        }
    }

    /// Where the user can grant access when `isReadAllowed` is false.
    static let accessHint =
        "Restore is unavailable until SimpleMenuBarApp is allowed under "
        + "System Settings › Privacy & Security › Paste from Other Apps."

    /// Returns whether the string is on the pasteboard.
    @discardableResult
    func copy(_ string: String) -> Bool {
        // An unchanged count means the pasteboard still holds this app's own
        // text, so what the user had is already saved.
        if pasteboard.changeCount != ownChangeCount {
            savedItems = isReadAllowed ? snapshot() : []
        }
        pasteboard.clearContents()
        let copied = pasteboard.setString(string, forType: .string)
        ownChangeCount = pasteboard.changeCount
        return copied
    }

    /// Returns whether the saved items are back on the pasteboard.
    @discardableResult
    func restore() -> Bool {
        defer { savedItems = [] }
        pasteboard.clearContents()
        return pasteboard.writeObjects(savedItems)
    }

    /// Copies every pasteboard item with all of its representations.
    private func snapshot() -> [NSPasteboardItem] {
        (pasteboard.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) {
                    copy.setData(data, forType: type)
                }
            }
            return copy
        }
    }
}
