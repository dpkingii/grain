import SwiftUI

struct SessionsView: View {
    let model: TimerModel
    @State private var deleting: SessionSummary?

    var body: some View {
        let sessions = model.finishedSessions.filter { $0.end > model.now.addingTimeInterval(-7 * 24 * 3600) }
        Form {
            if model.thisWeek >= 1 {
                Section("This week") {
                    ForEach(model.thisWeekBySubject, id: \.subject.id) { item in
                        LabeledContent(item.subject.name) {
                            Text(DurationFormat.short(item.duration)).monospacedDigit()
                        }
                    }
                }
            }
            if !sessions.isEmpty {
                Section("Last 7 days") {
                    ForEach(sessions) { session in
                        SessionRow(model: model, session: session) { deleting = session }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .overlay {
            if sessions.isEmpty, model.thisWeek < 1 {
                ContentUnavailableView(
                    "No sessions yet", systemImage: "timer",
                    description: Text("Finished sessions from the last 7 days appear here."))
            }
        }
        .frame(minWidth: 460, minHeight: 280)
        .confirmationDialog(
            "Delete this session?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            presenting: deleting
        ) { session in
            Button("Delete", role: .destructive) { model.deleteSession(session.id) }
        } message: { session in
            Text("\(DurationFormat.short(session.duration)) of \(model.subjectName(session.subjectID)) will be removed from your totals. This can't be undone.")
        }
    }
}

private struct SessionRow: View {
    let model: TimerModel
    let session: SessionSummary
    let onDelete: () -> Void
    @State private var editing = false

    var body: some View {
        HStack {
            Text(session.start, format: .dateTime.weekday().month().day().hour().minute())
            Spacer()

            Picker("Subject", selection: Binding(
                get: { session.subjectID },
                set: { model.setSubject($0, of: session.id) })
            ) {
                ForEach(model.data.subjects.filter { !$0.archived || $0.id == session.subjectID }) {
                    Text($0.name).tag($0.id)
                }
            }
            .labelsHidden()
            .buttonStyle(.borderless)
            .fixedSize()

            Button { editing = true } label: {
                Text(DurationFormat.short(session.duration)).frame(width: 60, alignment: .trailing)
            }
                .buttonStyle(.borderless)
                .monospacedDigit()
                .help("Change duration")
                .popover(isPresented: $editing) {
                    DurationEditor(model: model, session: session) { editing = false }
                }

            Button("Delete session", systemImage: "trash", action: onDelete)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
        }
    }
}

private struct DurationEditor: View {
    let model: TimerModel
    let session: SessionSummary
    let onDone: () -> Void
    @State private var hours: Int
    @State private var minutes: Int

    init(model: TimerModel, session: SessionSummary, onDone: @escaping () -> Void) {
        self.model = model
        self.session = session
        self.onDone = onDone
        _hours = State(initialValue: Int(session.duration) / 3600)
        _minutes = State(initialValue: Int(session.duration) / 60 % 60)
    }

    private var duration: TimeInterval { TimeInterval(hours * 3600 + minutes * 60) }
    private var longest: TimeInterval { model.maxDuration(of: session) }
    private var isValid: Bool {
        hours >= 0 && (0..<60).contains(minutes) && duration > 0 && duration <= longest
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("Hours", value: $hours, format: .number).frame(width: 44)
                Text("h")
                TextField("Minutes", value: $minutes, format: .number).frame(width: 44)
                Text("m")
            }
            .textFieldStyle(.roundedBorder)
            Text("Up to \(DurationFormat.short(longest)), so it doesn't overlap the next session.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Cancel", action: onDone).keyboardShortcut(.cancelAction)
                Button("Save") {
                    model.setDuration(duration, of: session.id)
                    onDone()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!isValid)
            }
        }
        .padding()
        .frame(width: 240)
    }
}
