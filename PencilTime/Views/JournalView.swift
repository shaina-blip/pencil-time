import SwiftUI
import UniformTypeIdentifiers
import PencilTimeCore

struct JournalView: View {
    @Environment(AppModel.self) private var model
    @State private var filter: String? = nil
    @State private var editing: SolveEntry?
    @State private var pendingDelete: SolveEntry?
    @State private var importing = false
    @State private var importPreview: IdentifiedPreview?
    @State private var importError: String?

    private var entries: [SolveEntry] { model.engine.entries(ofType: filter) }

    var body: some View {
        NavigationStack {
            ZStack {
                GraphPaper()
                List {
                    Section {
                        TypeFilterMenu(types: model.data.types, selection: $filter)
                    }
                    .listRowBackground(Theme.paper)

                    Section {
                        if entries.isEmpty {
                            Text(model.data.entries.isEmpty
                                 ? "No solves here yet. Save a timed puzzle to start your journal."
                                 : "No \(filter ?? "") solves yet.")
                                .foregroundStyle(Theme.soft)
                        }
                        ForEach(entries) { entry in
                            Button { editing = entry } label: { EntryRow(entry: entry) }
                                .buttonStyle(.plain)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button("Delete", role: .destructive) { pendingDelete = entry }
                                }
                                .accessibilityHint("Opens this solve to correct it")
                                .accessibilityActions {
                                    Button("Delete") { pendingDelete = entry }
                                }
                        }
                    } header: {
                        if !entries.isEmpty {
                            Text("\(entries.count) solve\(entries.count == 1 ? "" : "s") · newest first")
                        }
                    }
                    .listRowBackground(Theme.paper)

                    Section {
                        Button { importing = true } label: {
                            Label("Import Pencil Time CSV…", systemImage: "square.and.arrow.down")
                        }
                        if !model.data.entries.isEmpty {
                            ShareLink(item: CSVExport(entries: model.engine.sortedEntries),
                                      preview: SharePreview("Pencil Time solves")) {
                                Label("Export CSV", systemImage: "square.and.arrow.up")
                            }
                        }
                    } footer: {
                        Text("Your journal stays on this iPhone. Export a CSV to keep a copy.")
                    }
                    .listRowBackground(Theme.paper)
                }
                .scrollContentBackground(.hidden)
                .foregroundStyle(Theme.ink)
            }
            .navigationTitle("Solve journal")
            .toolbarBackground(Theme.lilac, for: .navigationBar)
        }
        .sheet(item: $editing) { entry in
            EntryEditView(entry: entry, types: model.data.types) { updated in
                model.perform { $0.update(updated) }
            } onDelete: {
                model.perform { $0.delete(id: entry.id) }
            }
        }
        .confirmationDialog("Delete this solve?", isPresented: Binding(
            get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible, presenting: pendingDelete) { entry in
            Button("Delete solve", role: .destructive) { model.perform { $0.delete(id: entry.id) } }
            Button("Keep it", role: .cancel) {}
        } message: { entry in
            Text("\(entry.type)\(entry.ref.isEmpty ? "" : " · \(entry.ref)") · \(formatDuration(entry.duration)). This can’t be undone.")
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.commaSeparatedText, .plainText, .text]) { result in
            switch result {
            case .success(let url):
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                do {
                    let raw = try Data(contentsOf: url)
                    let text = String(decoding: raw, as: UTF8.self)
                    importPreview = IdentifiedPreview(preview: model.engine.previewImport(csv: text))
                } catch {
                    importError = "Couldn’t read that file: \(error.localizedDescription)"
                }
            case .failure(let error):
                importError = error.localizedDescription
            }
        }
        .sheet(item: $importPreview) { wrapped in
            ImportPreviewView(preview: wrapped.preview) {
                var added = 0
                model.perform { added = $0.applyImport(wrapped.preview) }
                model.notice = "Imported \(added) solve\(added == 1 ? "" : "s")."
                importPreview = nil
            } onCancel: { importPreview = nil }
        }
        .alert("Import failed", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(importError ?? "") }
    }
}

struct IdentifiedPreview: Identifiable {
    let id = UUID()
    let preview: ImportPreview
}

struct TypeFilterMenu: View {
    var types: [String]
    @Binding var selection: String?
    var body: some View {
        Picker("Puzzle type", selection: $selection) {
            Text("All puzzle types").tag(String?.none)
            ForEach(types, id: \.self) { Text($0).tag(String?.some($0)) }
        }
        .pickerStyle(.menu)
        .tint(Theme.plum)
    }
}

struct EntryRow: View {
    var entry: SolveEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.type + (entry.ref.isEmpty ? "" : " · \(entry.ref)"))
                    .font(.headline)
                Spacer(minLength: 8)
                Text(formatDuration(entry.duration))
                    .font(.headline)
                    .monospacedDigit()
            }
            Text(entry.date.formatted(date: .abbreviated, time: .omitted) + " · " +
                 (entry.rating.map { "\($0.rawValue)/5 \($0.label)" } ?? "Not rated"))
                .font(.subheadline)
                .foregroundStyle(Theme.soft)
            if !entry.note.isEmpty {
                Text(entry.note).font(.subheadline)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([
            entry.type, entry.ref.isEmpty ? nil : entry.ref, spokenDuration(entry.duration),
            entry.date.formatted(date: .long, time: .omitted),
            entry.rating.map { $0.accessibilityName } ?? "Not rated",
            entry.note.isEmpty ? nil : "Note: \(entry.note)",
        ].compactMap { $0 }.joined(separator: ", "))
    }
}

/// Hands the share sheet a real file called `pencil-time-solves.csv`.
struct CSVExport: Transferable {
    var entries: [SolveEntry]
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { export in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("pencil-time-solves.csv")
            try Data(PencilTimeCSV.export(export.entries).utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
