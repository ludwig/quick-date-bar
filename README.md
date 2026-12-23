# Quick Date Bar

A tiny macOS menu bar utility that copies the current date or time to the
clipboard in the formats I reach for most, and can put the previous clipboard
contents back if I copied by mistake.

## Menu

| Item | Copies | Key while the menu is open |
|---|---|---|
| Restore Old Pasteboard | what you had on the clipboard before the app copied over it | `⌘0` |
| Copy today's date | `2026-09-10` | `⌘1` |
| Copy now in ISO8601 format | `2026-09-10T00:15:30-07:00` | `⌘2` |
| Copy now as filename string | `2026_09_10__00_15_30` | `⌘3` |
| Copy UTC date and time | `2026-09-10 07:15Z` | `⌘4` |
| Copy UTC time | `07:15Z` | `⌘5` |
| Copy written date | `10 Sep 2026` | `⌘6` |
| Copy current week | `2026-W37` (ISO 8601 week) | `⌘W` |
| Copy new UUID | `3f2b8c1e-9a4d-4e7b-8f10-6c2d5a9e0b41` (random, lowercase) | `⌘U` |
| Copy Evernote journal prefix* | `2026-09-10: Thursday... ` | `⌘E` |
| Copy Hugo front matter template* | YAML block with the ISO timestamp | `⌘F` |
| Settings… | | `⌘,` |
| Quit | | `⌘Q` |

\* Not in the menu until you add it in Settings, which is also where you remove
the formats you don't use, make your own, and turn on Launch at Login.

**Global hotkey:** `⌃⌥⌘D` copies today's date from any app.

Each item shows what it would copy under its title (in brackets before macOS
14.4).

The menu bar icon is black where macOS draws the other icons white, and white
where it draws them black, so it's quick to find. After a copy it turns into a
check mark for a moment.

### Your own formats

**New format…** in Settings makes one. Type a
[DateFormatter pattern](https://www.unicode.org/reports/tr35/tr35-dates.html#Date_Format_Patterns)
such as `yyyy-MM`, or build it from the buttons under the field, and see what it
copies as you go. It can use UTC, and have a name and a key. Only keys no other
format has are listed. The trash icon next to a format of yours deletes it.

The Terminal can add one too. Only `format` is needed, and `utc = 1;` makes it UTC:

```sh
defaults write com.SixtyThreeBooks.SimpleMenuBarApp customFormats \
    -array-add '{ title = "Copy month"; format = "yyyy-MM"; key = "m"; }'
```

It's in the menu the next time you open it, below the built-in formats.

Write the year as `yyyy`. `YYYY` is the year the week belongs to, which goes with
the week number `ww`, as in `YYYY-'W'ww`. In a date it's wrong on a few days
around New Year. Both follow ISO 8601.

### Restore and pasteboard privacy

A copy first saves everything on the clipboard, so Restore can put it back.
Several copies in a row still restore what you had before the first one. On
macOS 15.4 and later, reading the clipboard programmatically shows a
"paste from other apps" alert the first time. After that the app appears in
System Settings › Privacy & Security › Paste from Other Apps. Choose
**Always Allow** there to keep Restore working; otherwise the app skips the
snapshot and Restore stays disabled (its tooltip explains this).

The app is ad-hoc signed, so macOS may forget that choice after reinstalling
a new build.

## Building

Requires Xcode and [just](https://github.com/casey/just).

```sh
just build     # Release build into build/DerivedData
just run       # build if needed, then launch from the build directory
just install   # build if needed, ad-hoc sign, replace /Applications copy, relaunch
just test      # checks for dates, Restore, the menu, its choices and your own formats, and the check mark
just icon      # regenerate the app icon PNGs from scripts/make-icon.swift
just release 1.0  # bump MARKETING_VERSION, commit, tag v1.0, build, zip, push, publish a GitHub release
just clean
```

`build.sh` is the underlying `xcodebuild` wrapper; it accepts
`CONFIGURATION`, `DERIVED_DATA_PATH`, and `CODE_SIGNING_ALLOWED` overrides.

## Layout

The source folder, the Xcode project and the bundle ID keep the app's first name,
SimpleMenuBarApp. Changing the ID would lose everyone's settings.

- `SimpleMenuBarApp/StatusBarController.swift`: the menu, its icon and the hotkey.
- `SimpleMenuBarApp/CopyEntry.swift`: everything the app can copy.
- `SimpleMenuBarApp/MenuChoices.swift`: which of those the menu shows, and the formats you made.
- `SimpleMenuBarApp/SettingsWindow.swift`: the Settings window (SwiftUI).
- `SimpleMenuBarApp/FormatSheet.swift`: its sheet for making a format.
- `SimpleMenuBarApp/DateFormats.swift`: all date rendering (Foundation only, testable).
- `SimpleMenuBarApp/PasteboardBackup.swift`: copy with snapshot, restore, privacy check.
- `SimpleMenuBarApp/GlobalHotKey.swift`: Carbon `RegisterEventHotKey` wrapper.
- `Tests/`: run by `just test` with plain `swiftc`, on a private pasteboard.
- `scripts/make-icon.swift`: draws the app icon (calendar SF Symbol on a blue tile); `just icon` writes all sizes into the asset catalog.
