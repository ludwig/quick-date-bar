// Runs every check that needs no menu bar, compiled with plain swiftc.
// Run with `just test`.

import Foundation

@main
@MainActor
struct Tests {
    private static var failures = 0

    static func expect(_ actual: String, _ expected: String, _ label: String) {
        if actual == expected {
            print("  ok   \(label): \(actual)")
        } else {
            failures += 1
            print("  FAIL \(label): got \(actual), expected \(expected)")
        }
    }

    static func main() async {
        DateFormatsTests.run()
        PasteboardBackupTests.run()
        MenuChoicesTests.run()
        CustomFormatTests.run()
        await MenuTests.run()

        if failures > 0 {
            print("\n\(failures) failure(s)")
            exit(1)
        }
        print("\nAll checks passed")
    }
}
