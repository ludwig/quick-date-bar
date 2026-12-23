//
//  StatusBarController.swift
//  SimpleMenuBarApp
//
//  Created by Luis Armendariz on 4/16/23.
//

import Carbon.HIToolbox
import Cocoa
import ServiceManagement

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
    static func pattern(_ title: String, _ pattern: String, key: String) -> CopyEntry {
        CopyEntry(title: title, keyEquivalent: key, render: { DateFormats.string(pattern, from: $0) })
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
        pattern("Copy current week", DateFormats.week, key: "w"),
        pattern("Copy Evernote journal prefix", DateFormats.journalPrefix, key: "e"),
        CopyEntry(
            title: "Copy Hugo front matter template",
            keyEquivalent: "f",
            render: DateFormats.hugoFrontMatter,
            note: "six lines, dated now"
        ),
        CopyEntry(
            title: "Copy new UUID",
            keyEquivalent: "u",
            render: { _ in UUID().uuidString.lowercased() },
            note: "a new random one each time"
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

@MainActor
class StatusBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let pasteboard = PasteboardBackup()
    private let restoreItem: NSMenuItem
    private var entries: [CopyEntry] = []
    private var dateHotKey: GlobalHotKey?
    private var flash: Task<Void, Never>?

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        restoreItem = NSMenuItem(
            title: "Restore Old Pasteboard",
            action: #selector(restoreOldPasteboardItem),
            keyEquivalent: "0"
        )
        super.init()

        restoreItem.target = self
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        statusItem.button?.image = Self.icon

        // ⌃⌥⌘D copies today's date from any app.
        dateHotKey = GlobalHotKey(
            keyCode: kVK_ANSI_D,
            modifiers: controlKey | optionKey | cmdKey
        ) { [weak self] in
            self?.copy(.todaysDate)
        }
        if dateHotKey == nil {
            NSLog("Could not register the ⌃⌥⌘D global hotkey")
        }
    }

    // MARK: - Icon

    /// A solid calendar with a star cut out. As a template image the menu bar
    /// tints it dark or light to match its appearance, and the cutouts show
    /// the bar through, so it reads heavier than the outline SF Symbol.
    static let icon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let context = NSGraphicsContext.current else { return false }
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 1.5, y: 1, width: 15, height: 13.5), xRadius: 3, yRadius: 3).fill()

            context.compositingOperation = .clear
            // Gaps around the binder rings, the header line, and the star.
            for x: CGFloat in [4, 11] {
                NSBezierPath(roundedRect: NSRect(x: x, y: 12, width: 3, height: 6), xRadius: 1.5, yRadius: 1.5).fill()
            }
            NSRect(x: 1.5, y: 10, width: 15, height: 1).fill(using: .clear)
            let star = NSBezierPath()
            let center = NSPoint(x: 9, y: 5.6)
            for i in 0..<10 {
                let radius: CGFloat = i.isMultiple(of: 2) ? 3.6 : 1.5
                let angle = CGFloat.pi / 2 + CGFloat(i) * .pi / 5
                let point = NSPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
                if i == 0 { star.move(to: point) } else { star.line(to: point) }
            }
            star.close()
            star.fill()

            context.compositingOperation = .sourceOver
            for x: CGFloat in [4.75, 11.75] {
                NSBezierPath(roundedRect: NSRect(x: x, y: 12.5, width: 1.5, height: 5), xRadius: 0.75, yRadius: 0.75).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Quick Date"
        return image
    }()

    /// Stands in for the calendar after a copy, at the same size so nothing in
    /// the menu bar moves.
    static let checkIcon: NSImage = {
        let image = NSImage(size: icon.size, flipped: false) { _ in
            let check = NSBezierPath()
            check.move(to: NSPoint(x: 3.5, y: 8.4))
            check.line(to: NSPoint(x: 7.4, y: 4.6))
            check.line(to: NSPoint(x: 14.6, y: 13))
            check.lineWidth = 2.4
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            NSColor.black.setStroke()
            check.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Copied"
        return image
    }()

    /// Shows the check mark on `button`, then the calendar again. Cancels
    /// `previous`, which would take the check mark down too soon.
    static func flash(
        _ button: NSButton,
        replacing previous: Task<Void, Never>? = nil,
        for duration: Duration = .seconds(0.9)
    ) -> Task<Void, Never> {
        previous?.cancel()
        button.image = checkIcon
        return Task {
            try? await Task.sleep(for: duration)
            if !Task.isCancelled {
                button.image = icon
            }
        }
    }

    /// The only sign the hotkey gives that it worked.
    private func showCheckMark() {
        guard let button = statusItem.button else { return }
        flash = Self.flash(button, replacing: flash)
    }

    // MARK: - Menu

    /// Rebuilds every item right before the menu is shown, so each one shows
    /// what it would copy now.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let now = Date()

        restoreItem.isEnabled = pasteboard.hasBackup
        restoreItem.toolTip = pasteboard.isReadAllowed ? nil : PasteboardBackup.accessHint
        menu.addItem(restoreItem)
        menu.addItem(.separator())

        // Re-read defaults on every open so `defaults write` takes effect
        // without relaunching.
        let custom = CopyEntry.custom()
        entries = CopyEntry.builtIn + custom
        for (index, entry) in entries.enumerated() {
            if index == CopyEntry.builtIn.count {
                menu.addItem(.separator())
            }
            let item = entry.menuItem(at: now, hotKeyActive: dateHotKey != nil)
            item.action = #selector(copyEntry(_:))
            item.target = self
            item.tag = index
            menu.addItem(item)
        }

        menu.addItem(.separator())
        let loginItem = NSMenuItem(
            title: "Launch at Login",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        loginItem.target = self
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(loginItem)

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    // MARK: - Actions

    @objc private func copyEntry(_ sender: NSMenuItem) {
        guard entries.indices.contains(sender.tag) else { return }
        copy(entries[sender.tag])
    }

    private func copy(_ entry: CopyEntry) {
        if pasteboard.copy(entry.render(Date())) {
            showCheckMark()
        }
    }

    @objc private func restoreOldPasteboardItem() {
        if pasteboard.restore() {
            showCheckMark()
        }
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled:
                try service.unregister()
            case .requiresApproval:
                // Registered but blocked by the user; only System Settings
                // can clear that.
                SMAppService.openSystemSettingsLoginItems()
            default:
                try service.register()
            }
        } catch {
            NSLog("Launch at Login change failed: %@", error.localizedDescription)
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
