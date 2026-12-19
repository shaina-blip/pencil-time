import SwiftUI
import PencilTimeCore

/// Correct or delete a saved solve.
struct EntryEditView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: SolveEntry
    @State private var hours: Int
    @State private var minutes: Int
    @State private var seconds: Int
    @State private var confirmingDelete = false
    let types: [String]
    let onSave: (SolveEntry) -> Void
    let onDelete: () -> Void

    init(entry: SolveEntry, types: [String], onSave: @escaping (SolveEntry) -> Void, onDelete: @escaping () -> Void) {
        _draft = State(initialValue: entry)
        let total = Int(entry.duration.rounded())
        _hours = State(initialValue: total / 3600)
        _minutes = State(initialValue: (total / 60) % 60)
        _seconds = State(initialValue: total % 60)
        self.types = types.contains(entry.type) ? types : types + [entry.type]
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Puzzle") {
                    Picker("Puzzle type", selection: $draft.type) {
                        ForEach(types, id: \.self) { Text($0).tag($0) }
                    }
                    TextField("Book / puzzle #", text: $draft.ref)
                    DatePicker("Finished", selection: $draft.date)
                }
                Section {
                    Stepper(value: $hours, in: 0...99) { LabeledContent("Hours", value: "\(hours)") }
                    Stepper(value: $minutes, in: 0...59) { LabeledContent("Minutes", value: "\(minutes)") }
                    Stepper(value: $seconds, in: 0...59) { LabeledContent("Seconds", value: "\(seconds)") }
                } header: {
                    Text("Solve time · \(formatDuration(TimeInterval(totalSeconds)))")
                }
                Section("How hard did it feel?") {
                    Picker("Difficulty", selection: $draft.rating) {
                        Text("Not rated").tag(Difficulty?.none)
                        ForEach(Difficulty.allCases) { d in
                            Text("\(d.rawValue) · \(d.label)").tag(Difficulty?.some(d))
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Section("Note") {
                    TextField("What made it tricky?", text: $draft.note, axis: .vertical)
                        .lineLimit(1...5)
                }
                Section {
                    Button("Delete this solve", role: .destructive) { confirmingDelete = true }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.lilac)
            .navigationTitle("Edit solve")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var e = draft
                        e.duration = TimeInterval(totalSeconds)
                        e.ref = String(e.ref.prefix(100))
                        e.note = String(e.note.prefix(240))
                        onSave(e)
                        dismiss()
                    }
                    .bold()
                }
            }
            .confirmationDialog("Delete this solve?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete solve", role: .destructive) { onDelete(); dismiss() }
                Button("Keep it", role: .cancel) {}
            } message: {
                Text("This can’t be undone.")
            }
        }
        .tint(Theme.plum)
    }

    private var totalSeconds: Int { hours * 3600 + minutes * 60 + seconds }
}
