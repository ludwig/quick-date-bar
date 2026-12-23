//
//  SettingsWindow.swift
//  SimpleMenuBarApp
//

import ServiceManagement
import SwiftUI

/// Which formats the menu shows, and Launch at Login.
struct SettingsView: View {
    @ObservedObject var choices: MenuChoices
    @State private var loginStatus = SMAppService.mainApp.status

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
                if !choices.available.isEmpty {
                    Section("More formats") {
                        ForEach(choices.available) { row($0, inMenu: false, at: context.date) }
                    }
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

            VStack(alignment: .leading, spacing: 1) {
                Text(entry.name)
                Text(entry.detail(at: date))
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer()
            if !entry.keyEquivalent.isEmpty {
                Text("⌘\(entry.keyEquivalent.uppercased())")
                    .foregroundStyle(.secondary)
            }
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
