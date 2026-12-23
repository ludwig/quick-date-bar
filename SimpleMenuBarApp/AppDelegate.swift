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
    /// the Settings window.
    private static func mainMenu() -> NSMenu {
        let file = NSMenu()
        file.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let menu = NSMenu()
        menu.addItem(withTitle: "File", action: nil, keyEquivalent: "").submenu = file
        return menu
    }
}

