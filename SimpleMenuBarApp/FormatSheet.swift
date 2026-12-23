//
//  FormatSheet.swift
//  SimpleMenuBarApp
//

import SwiftUI

/// Makes a format of the user's own and puts it in the menu.
struct FormatSheet: View {
    let choices: MenuChoices
    @State var draft = FormatDraft()
    @FocusState private var isTypingFormat: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("New format") {
                    TextField("Format", text: $draft.format, prompt: Text("yyyy-MM-dd"))
                        .focused($isTypingFormat)
                    VStack(alignment: .leading, spacing: 8) {
                        // These tick, but the text fields and the key don't
                        // need to redraw every second.
                        TimelineView(.periodic(from: .now, by: 1)) { parts(at: $0.date) }
                        Group {
                            if draft.hasWrongYear {
                                Label("YYYY gives the wrong year around New Year. Use yyyy.", systemImage: "exclamationmark.triangle.fill")
                                    .symbolRenderingMode(.multicolor)
                            } else {
                                Text("Put text in 'single quotes', like 'T'. [All the letters](https://www.unicode.org/reports/tr35/tr35-dates.html#Date_Format_Patterns)")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .font(.callout)
                    }
                    Toggle("Use UTC", isOn: $draft.utc)
                    TextField("Name", text: $draft.name, prompt: Text("optional"))
                    Picker("Key", selection: $draft.key) {
                        Text("None").tag("")
                        ForEach(choices.freeKeys, id: \.self) { Text("⌘\($0.uppercased())").tag($0) }
                    }
                }
                Section("In the menu") {
                    TimelineView(.periodic(from: .now, by: 1)) { preview(at: $0.date) }
                }
            }
            .formStyle(.grouped)
            .autocorrectionDisabled()
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Add") {
                    choices.add(draft)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!draft.isUsable)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { isTypingFormat = true }
    }

    /// The parts most formats need, each a button with its value now.
    private func parts(at date: Date) -> some View {
        let parts = [
            ("yyyy", "year"), ("MM", "month"), ("MMM", "month’s name"), ("dd", "day"),
            ("EEE", "weekday"), ("HH", "hour"), ("mm", "minute"), ("ss", "second"),
        ]
        return HStack(spacing: 6) {
            ForEach(parts, id: \.0) { letters, name in
                Button {
                    insert(letters)
                } label: {
                    VStack(spacing: 1) {
                        Text(DateFormats.string(letters, from: date, in: draft.utc ? .gmt : .current))
                            .monospacedDigit()
                        Text(letters)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .help("Insert the \(name)")
                .accessibilityLabel("Insert the \(name)")
            }
        }
    }

    /// Puts `letters` at the cursor while the format is being typed, or else at
    /// its end. The focus stays put: moving it to the format would select all
    /// of it, for the next part to replace.
    private func insert(_ letters: String) {
        if isTypingFormat, let editor = NSApp.keyWindow?.firstResponder as? NSTextView {
            editor.insertText(letters, replacementRange: editor.selectedRange())
        } else {
            draft.format += letters
        }
    }

    @ViewBuilder
    private func preview(at date: Date) -> some View {
        if draft.isUsable, let entry = CopyEntry.custom(draft.saved) {
            HStack {
                EntryText(title: entry.title, detail: entry.detail(at: date))
                Spacer()
                Text(entry.keyLabel)
                    .foregroundStyle(.secondary)
            }
        } else {
            EntryText(title: "Nothing yet", detail: draft.format.isEmpty ? "Type a format, or build it from the parts above." : "This format doesn’t give any text.")
        }
    }
}
