import SwiftUI

struct SessionsView: View {
    let model: TimerModel
    @State private var deleting: SessionSummary?

    var body: some View {
        let sessions = model.recentSessions
        List(sessions) { session in
            SessionRow(model: model, session: session) { deleting = session }
        }
        .overlay {
            if sessions.isEmpty {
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
                .foregroundStyle(.secondary)
                .frame(width: 160, alignment: .leading)

            Picker("Subject", selection: Binding(
                get: { session.subjectID },
                set: { model.setSubject($0, of: session.id) })
            ) {
                ForEach(model.data.subjects.filter { !$0.archived || $0.id == session.subjectID }) {
                    Text($0.name).tag($0.id)
                }
            }
            .labelsHidden()

            Button(DurationFormat.short(session.duration)) { editing = true }
                .monospacedDigit()
                .help("Change duration")
                .popover(isPresented: $editing) {
                    DurationEditor(model: model, session: session) { editing = false }
                }

            Button("Delete session", systemImage: "trash", action: onDelete)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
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
