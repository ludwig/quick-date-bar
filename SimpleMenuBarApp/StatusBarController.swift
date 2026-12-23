//
//  StatusBarController.swift
//  SimpleMenuBarApp
//
//  Created by Luis Armendariz on 4/16/23.
//

import Carbon.HIToolbox
import Cocoa

@MainActor
class StatusBarController: NSObject, NSMenuDelegate, NSWindowDelegate {
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let choices = MenuChoices()
    private let pasteboard = PasteboardBackup()
    private let restoreItem: NSMenuItem
    private var entries: [CopyEntry] = []
    private var dateHotKey: GlobalHotKey?
    private var flash: Task<Void, Never>?
    private var settings: NSWindow?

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

    /// A solid calendar in the opposite color of the icons beside it, to be
    /// found at a glance: black where macOS draws them white, and white where
    /// it draws them black. The line and the star have the others' color, so
    /// it shows on any wallpaper. It can't be a template image, since macOS
    /// draws those like the rest.
    static let icon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let context = NSGraphicsContext.current else { return false }
            let othersAreWhite = NSAppearance.currentDrawing().bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let (body, details): (NSColor, NSColor) = othersAreWhite ? (.black, .white) : (.white, .black)

            // The edges are on whole points, to be sharp on a 1x display too.
            body.setFill()
            NSBezierPath(roundedRect: NSRect(x: 1, y: 1, width: 16, height: 14), xRadius: 3, yRadius: 3).fill()
            // The binder rings, with a gap around each.
            for x: CGFloat in [3, 11] {
                context.compositingOperation = .clear
                NSBezierPath(roundedRect: NSRect(x: x, y: 12, width: 4, height: 6), xRadius: 2, yRadius: 2).fill()
                context.compositingOperation = .sourceOver
                NSBezierPath(roundedRect: NSRect(x: x + 1, y: 13, width: 2, height: 4), xRadius: 1, yRadius: 1).fill()
            }

            details.setFill()
            NSRect(x: 1, y: 10, width: 16, height: 1).fill()
            let star = NSBezierPath()
            let center = NSPoint(x: 9, y: 5.3)
            for i in 0..<10 {
                let radius: CGFloat = i.isMultiple(of: 2) ? 4 : 1.7
                let angle = CGFloat.pi / 2 + CGFloat(i) * .pi / 5
                let point = NSPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
                if i == 0 { star.move(to: point) } else { star.line(to: point) }
            }
            star.close()
            star.fill()
            return true
        }
        image.accessibilityDescription = "Quick Date Bar"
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
        replacing previous: Task<Void, Never>?,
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

        entries = choices.inMenu
        for (index, entry) in entries.enumerated() {
            let item = entry.menuItem(at: now, hotKeyActive: dateHotKey != nil)
            item.action = #selector(copyEntry(_:))
            item.target = self
            item.tag = index
            menu.addItem(item)
        }

        if !entries.isEmpty {
            menu.addItem(.separator())
        }
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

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

    @objc private func openSettings() {
        let window = settings ?? .settings(choices: choices)
        window.delegate = self
        settings = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        // macOS can decline to activate the app; the window shows anyway.
        window.orderFrontRegardless()
    }

    /// Lets the window go, so its clock doesn't tick while it's closed.
    func windowWillClose(_ notification: Notification) {
        settings = nil
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
