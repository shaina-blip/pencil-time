import SwiftUI
import PencilTimeCore

struct TimerView: View {
    @Environment(AppModel.self) private var model
    @State private var addingType = false
    @State private var newType = ""
    @State private var confirmingReset = false
    @FocusState private var focusedField: Field?
    enum Field { case ref, note }

    private var engine: SolveEngine { model.engine }

    var body: some View {
        ZStack {
            GraphPaper()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScreenHeader(eyebrow: "THE PAPER PUZZLE JOURNAL", title: "Pencil Time")
                    if let notice = model.notice {
                        Text(notice)
                            .font(.subheadline)
                            .foregroundStyle(Color(hex: 0x45256A))
                    }
                    if let error = model.saveError {
                        Text(error).font(.subheadline).foregroundStyle(.red)
                    }
                    Card {
                        typePicker
                        clock
                        if engine.phase == .reviewing {
                            saveForm
                        } else {
                            controls
                        }
                    }
                    Text("Lock your screen if you like. The clock keeps counting until you pause or finish.")
                        .font(.footnote)
                        .foregroundStyle(Theme.soft)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .alert("Add a puzzle type", isPresented: $addingType) {
            TextField("e.g. Nonogram", text: $newType)
            Button("Add") {
                let name = newType
                model.perform { $0.addType(name) }
                newType = ""
            }
            Button("Cancel", role: .cancel) { newType = "" }
        }
        .confirmationDialog("Reset to 00:00 and discard this unsaved solve?", isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Reset to 00:00", role: .destructive) {
                model.perform { $0.resetActive() }
                model.notice = "Timer reset. Saved solves are unchanged."
            }
            Button("Keep timer", role: .cancel) {}
        } message: {
            Text("Your journal won’t change.")
        }
        .sensoryFeedback(.impact, trigger: engine.phase)
    }

    // MARK: Pieces

    private var typePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What are you solving?")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            HStack(spacing: 8) {
                Menu {
                    Picker("Puzzle type", selection: Binding(
                        get: { engine.currentType },
                        set: { t in model.perform { $0.selectType(t) } })) {
                        ForEach(model.data.types, id: \.self) { Text($0).tag($0) }
                    }
                } label: {
                    HStack {
                        Text(engine.currentType)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        if engine.phase == .ready {
                            Image(systemName: "chevron.up.chevron.down").foregroundStyle(Theme.soft)
                        } else {
                            Image(systemName: "lock.fill").foregroundStyle(Theme.soft).font(.caption)
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 48)
                    .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: 0xB9A6CC)))
                }
                .disabled(engine.phase != .ready)
                .accessibilityLabel("Puzzle type, \(engine.currentType)")
                .accessibilityHint(engine.phase == .ready ? "Choose what you’re solving" : "Fixed until this solve is saved or reset")

                if engine.phase == .ready {
                    Button { addingType = true } label: {
                        Label("Add type", systemImage: "plus").labelStyle(.titleAndIcon)
                    }
                    .buttonStyle(OutlineButtonStyle())
                    .fixedSize()
                }
            }
        }
    }

    private var phaseText: String {
        switch engine.phase {
        case .ready: return "READY TO SOLVE"
        case .running: return "TIMING YOUR SOLVE"
        case .paused: return "PAUSED"
        case .reviewing: return "SOLVE COMPLETE"
        }
    }

    private var clock: some View {
        VStack(spacing: 2) {
            Text(phaseText)
                .font(.footnote.weight(.heavy))
                .tracking(1.6)
            TimelineView(.periodic(from: .now, by: 0.25)) { context in
                let elapsed = model.data.active?.elapsed(at: context.date) ?? 0
                Text(formatDuration(elapsed))
                    .font(.system(size: 76, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
                    .accessibilityLabel("Elapsed time, \(spokenDuration(elapsed))")
            }
            if let ref = model.data.active?.ref, !ref.isEmpty, engine.phase != .reviewing {
                Text(ref)
                    .font(.subheadline)
                    .foregroundStyle(Theme.soft)
                    .multilineTextAlignment(.center)
            }
        }
        .foregroundStyle(Color(hex: 0x412169))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 8)
        .background(Theme.clockBox, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var primaryTitle: String {
        switch engine.phase {
        case .ready: return "Start"
        case .running: return "Pause"
        default: return "Resume"
        }
    }

    @ViewBuilder private var controls: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button(primaryTitle) {
                    model.notice = nil
                    model.perform { $0.primaryAction() }
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("primaryTimerButton")

                if engine.phase != .ready {
                    Button("Finish") {
                        model.perform { $0.finish() }
                        focusedField = nil
                    }
                    .buttonStyle(OutlineButtonStyle())
                    .frame(maxWidth: 150)
                }
            }

            if engine.phase == .ready, let next = engine.nextRef {
                HStack(spacing: 12) {
                    Button {
                        model.notice = nil
                        model.perform { $0.startNext() }
                    } label: {
                        Label("Next puzzle", systemImage: "arrow.forward.circle")
                    }
                    .buttonStyle(OutlineButtonStyle())
                    .fixedSize()
                    .accessibilityHint("Starts timing \(next)")
                    Text(next)
                        .font(.subheadline)
                        .foregroundStyle(Theme.soft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityHidden(true)
                }
            }

            if engine.phase != .ready {
                Button("Reset timer") { confirmingReset = true }
                    .buttonStyle(QuietButtonStyle())
                    .frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder private var saveForm: some View {
        let rating = model.data.active?.rating
        VStack(alignment: .leading, spacing: 10) {
            Text("How hard did it feel?")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            HStack(spacing: 6) {
                ForEach(Difficulty.allCases) { d in
                    Button("\(d.rawValue)") {
                        model.perform { $0.toggleRating(d) }
                    }
                    .buttonStyle(OutlineButtonStyle(selected: rating == d))
                    .accessibilityLabel(d.accessibilityName)
                    .accessibilityAddTraits(rating == d ? .isSelected : [])
                }
            }
            Text(rating.map { "\($0.rawValue) · \($0.label)" } ?? "Optional. Rate the puzzle, not yourself.")
                .font(.subheadline)
                .foregroundStyle(Theme.soft)
                .accessibilityHidden(rating != nil)

            field(title: "Book / puzzle #", prompt: "e.g. Color Murdoku #12",
                  text: Binding(get: { model.data.active?.ref ?? "" }, set: { v in model.perform { $0.setRef(v) } }),
                  focus: .ref)
            field(title: "A quick note", prompt: "What made it tricky?",
                  text: Binding(get: { model.data.active?.note ?? "" }, set: { v in model.perform { $0.setNote(v) } }),
                  focus: .note)

            Button("Save solve") {
                focusedField = nil
                if let a = model.data.active {
                    model.perform { $0.save() }
                    model.notice = "Saved \(a.type) · \(formatDuration(a.accumulated))."
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 6)
            .accessibilityIdentifier("saveSolveButton")

            HStack {
                Button("Back to paused timer") { model.perform { $0.backToTimer() } }
                Spacer()
                Button("Reset timer") { confirmingReset = true }
            }
            .buttonStyle(QuietButtonStyle())
        }
    }

    private func field(title: String, prompt: String, text: Binding<String>, focus: Field) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title).font(.headline).foregroundStyle(Theme.ink)
                Text("optional").font(.subheadline).foregroundStyle(Theme.soft)
            }
            .accessibilityHidden(true)
            TextField(prompt, text: text)
                .focused($focusedField, equals: focus)
                .submitLabel(.done)
                .padding(.horizontal, 12)
                .frame(minHeight: 48)
                .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: 0xB9A6CC)))
                .accessibilityLabel("\(title), optional")
        }
        .padding(.top, 4)
    }
}
