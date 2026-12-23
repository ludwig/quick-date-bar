//
//  AppDelegate.swift
//  SimpleMenuBarApp
//
//  Created by Luis Armendariz on 4/16/23.
//

import Cocoa

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBarController: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = Self.mainMenu()
        statusBarController = StatusBarController()
    }

    /// A menu bar app shows no main menu, but its keys still work: ⌘W closes
    /// the Settings window, and the rest edit its text fields.
    private static func mainMenu() -> NSMenu {
        let menu = NSMenu()
        func add(_ title: String, _ items: [(title: String, action: Selector, key: String)]) {
            let submenu = NSMenu(title: title)
            for item in items {
                submenu.addItem(withTitle: item.title, action: item.action, keyEquivalent: item.key)
            }
            menu.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = submenu
        }
        add("File", [("Close", #selector(NSWindow.performClose(_:)), "w")])
        add("Edit", [
            ("Undo", Selector(("undo:")), "z"),
            ("Redo", Selector(("redo:")), "Z"),
            ("Cut", #selector(NSText.cut(_:)), "x"),
            ("Copy", #selector(NSText.copy(_:)), "c"),
            ("Paste", #selector(NSText.paste(_:)), "v"),
            ("Select All", #selector(NSText.selectAll(_:)), "a"),
        ])
        return menu
    }
}
