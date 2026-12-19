import SwiftUI
import PencilTimeCore

/// Shows exactly what an import will add before anything changes.
struct ImportPreviewView: View {
    let preview: ImportPreview
    let onImport: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            List {
                if let failure = preview.failure {
                    Section { Text(failure) }
                } else {
                    Section {
                        LabeledContent("New solves to add", value: "\(preview.newEntries.count)")
                        LabeledContent("Already in your journal (skipped)", value: "\(preview.duplicateCount)")
                        if !preview.errors.isEmpty {
                            LabeledContent("Rows that couldn’t be read", value: "\(preview.errors.count)")
                        }
                        if !preview.newTypes.isEmpty {
                            LabeledContent("New puzzle types", value: preview.newTypes.joined(separator: ", "))
                        }
                    } footer: {
                        Text("Unrated solves stay unrated. Nothing already in your journal is changed.")
                    }

                    if !preview.newEntries.isEmpty {
                        Section("Will be added") {
                            ForEach(preview.newEntries.sorted { $0.date > $1.date }.prefix(50)) { EntryRow(entry: $0) }
                            if preview.newEntries.count > 50 {
                                Text("…and \(preview.newEntries.count - 50) more").foregroundStyle(Theme.soft)
                            }
                        }
                    }
                    if !preview.errors.isEmpty {
                        Section("Skipped rows") {
                            ForEach(preview.errors.prefix(20), id: \.line) { err in
                                Text("Line \(err.line): \(err.message)").font(.subheadline)
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.lilac)
            .navigationTitle("Import preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel) }
                ToolbarItem(placement: .confirmationAction) {
                    Button(preview.newEntries.isEmpty ? "Nothing to add" : "Import \(preview.newEntries.count)", action: onImport)
                        .bold()
                        .disabled(preview.newEntries.isEmpty)
                }
            }
        }
        .tint(Theme.plum)
    }
}
