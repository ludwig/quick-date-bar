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
    }
}
