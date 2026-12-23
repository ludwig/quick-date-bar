//
//  SettingsWindow.swift
//  SimpleMenuBarApp
//

import ServiceManagement
import SwiftUI

/// Which formats the menu shows, making and deleting your own, and Launch at
/// Login.
struct SettingsView: View {
    @ObservedObject var choices: MenuChoices
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var isMaking = false
    @State private var deleting: CopyEntry?

    var body: some View {
        // Ticks, so each row shows what it would copy now.
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Form {
                Section("In the menu") {
                    ForEach(choices.inMenu) { row($0, inMenu: true, at: context.date) }
                    if choices.inMenu.isEmpty {
                        Text("Nothing yet. Add a format from the list below.")
                            .foregroundStyle(.secondary)
                    }
                }
                Section("More formats") {
                    ForEach(choices.available) { row($0, inMenu: false, at: context.date) }
                    Button("New format…") { isMaking = true }
                }
                Section {
                    Toggle("Launch at Login", isOn: Binding(get: { loginStatus == .enabled }, set: setLaunchAtLogin))
                    if loginStatus == .requiresApproval {
                        Text("Turned off in System Settings › General › Login Items.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 460)
        .frame(minHeight: 300)
        .sheet(isPresented: $isMaking) { FormatSheet(choices: choices) }
        .confirmationDialog(
            "Delete “\(deleting?.name ?? "")”?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            presenting: deleting
        ) { entry in
            Button("Delete", role: .destructive) {
                withAnimation { choices.delete(entry) }
            }
        } message: { _ in
            Text("You can’t undo this.")
        }
        // It can change in System Settings while this window is open.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginStatus = SMAppService.mainApp.status
        }
    }

    private func row(_ entry: CopyEntry, inMenu: Bool, at date: Date) -> some View {
        let action = inMenu ? "Remove from the menu" : "Add to the menu"
        return HStack(spacing: 10) {
            Button {
                withAnimation { choices.setInMenu(entry, !inMenu) }
            } label: {
                Image(systemName: inMenu ? "minus.circle.fill" : "plus.circle.fill")
                    .symbolRenderingMode(inMenu ? .hierarchical : .multicolor)
                    .foregroundStyle(.secondary)
                    .imageScale(.large)
            }
            .buttonStyle(.plain)
            .help(action)
            .accessibilityLabel("\(action): \(entry.name)")

            EntryText(title: entry.name, detail: entry.detail(at: date))
            Spacer()
            if entry.isCustom {
                Button {
                    deleting = entry
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Delete this format")
                .accessibilityLabel("Delete \(entry.name)")
            }
            Text(entry.keyLabel)
                .foregroundStyle(.secondary)
                // Lines the trash icons up, also beside a row without a key.
                .frame(minWidth: 26, alignment: .trailing)
        }
    }

    private func setLaunchAtLogin(_ on: Bool) {
        let service = SMAppService.mainApp
        do {
            if service.status == .requiresApproval {
                // Registered but blocked by the user; only System Settings can
                // clear that.
                SMAppService.openSystemSettingsLoginItems()
            } else if on {
                try service.register()
            } else {
                try service.unregister()
            }
        } catch {
            NSLog("Launch at Login change failed: %@", error.localizedDescription)
        }
        loginStatus = service.status
    }
}

/// An item's title over what it would copy.
struct EntryText: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
            Text(detail)
                .font(.callout)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
    }
}

extension NSWindow {
    static func settings(choices: MenuChoices) -> NSWindow {
        let content = NSHostingController(rootView: SettingsView(choices: choices))
        let window = NSWindow(contentViewController: content)
        window.title = "Quick Date Bar Settings"
        window.styleMask = [.titled, .closable, .resizable]
        window.isReleasedWhenClosed = false
        // Tall enough for every row; AppKit keeps it within the screen.
        window.setContentSize(content.view.fittingSize)
        window.center()
        return window
    }
}
