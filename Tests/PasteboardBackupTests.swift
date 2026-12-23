// Checks for PasteboardBackup on a private pasteboard, so a run never touches
// the clipboard or shows the paste alert.

import AppKit

@MainActor
enum PasteboardBackupTests {
    static func run() {
        let expect = Tests.expect
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }

        /// What another app does when the user copies something there.
        func userCopies(_ strings: String...) {
            pasteboard.clearContents()
            pasteboard.writeObjects(strings.map { $0 as NSString })
        }
        func contents() -> String {
            (pasteboard.pasteboardItems ?? [])
                .map { $0.string(forType: .string) ?? "?" }
                .joined(separator: " + ")
        }

        print("Restore")
        let backup = PasteboardBackup(pasteboard: pasteboard)
        expect("\(backup.hasBackup)", "false", "nothing to restore at first")

        userCopies("paragraph")
        backup.copy("2026-12-22")
        expect(contents(), "2026-12-22", "a copy replaces the clipboard")
        expect("\(backup.hasBackup)", "true", "a copy keeps what was there")
        backup.restore()
        expect(contents(), "paragraph", "after one copy")
        expect("\(backup.hasBackup)", "false", "a restore uses up the backup")

        backup.copy("2026-12-22")
        backup.restore()
        expect(contents(), "paragraph", "after copying again")

        backup.copy("2026-12-22")
        backup.copy("some-uuid")
        backup.restore()
        expect(contents(), "paragraph", "after two copies in a row")

        backup.copy("2026-12-22")
        userCopies("link")
        backup.copy("some-uuid")
        backup.restore()
        expect(contents(), "link", "after the user copies in between")

        userCopies("a.png", "b.png", "c.png")
        backup.copy("2026-12-22")
        backup.restore()
        expect(contents(), "a.png + b.png + c.png", "several items")

        let rich = NSPasteboardItem()
        rich.setString("bold", forType: .string)
        rich.setString("<b>bold</b>", forType: .html)
        pasteboard.clearContents()
        pasteboard.writeObjects([rich])
        backup.copy("2026-12-22")
        backup.restore()
        expect(pasteboard.string(forType: .html) ?? "none", "<b>bold</b>", "formatted text keeps its formatting")

        let promise = Promise()
        func userCopiesPromise() {
            promise.reads = 0
            let item = NSPasteboardItem()
            item.setDataProvider(promise, forTypes: [.string, .html, .rtf])
            pasteboard.clearContents()
            pasteboard.writeObjects([item])
        }
        userCopiesPromise()
        backup.copy("2026-12-22")
        expect("\(backup.hasBackup)", "false", "nothing to restore when the other app never supplies its data")

        print("Paste permission")
        let gated = GatedBackup(pasteboard: pasteboard)
        userCopies("old")
        gated.copy("2026-12-22")
        expect("\(gated.hasBackup)", "true", "allowed: a copy keeps what was there")
        gated.mayRead = false
        userCopiesPromise()
        gated.copy("2026-12-22")
        expect("\(promise.reads)", "0", "not allowed: reads")
        expect(contents(), "2026-12-22", "not allowed: the copy still works")
        expect("\(gated.hasBackup)", "false", "not allowed: the older backup is dropped")
    }
}

/// Data an app promises and never supplies. Counts the reads.
private final class Promise: NSObject, NSPasteboardItemDataProvider {
    var reads = 0

    func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
        reads += 1
    }
}

/// Stands in for the paste permission, which a private pasteboard doesn't have.
private final class GatedBackup: PasteboardBackup {
    var mayRead = true

    override var isReadAllowed: Bool { mayRead }
}
