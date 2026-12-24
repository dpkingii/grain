import SwiftUI

struct SessionsView: View {
    let model: TimerModel
    @State private var weekOffset = 0
    @State private var deleting: SessionSummary?
    @State private var adding = false

    var body: some View {
        let week = model.week(weekOffset)
        let sessions = model.sessions(startingIn: week)
        Form {
            if !model.data.intervals.isEmpty {
                Section {
                    weekHeader(week)
                    WeekChart(model: model, week: week)
                    ForEach(model.totalsBySubject(in: week), id: \.subject.id) { item in
                        LabeledContent {
                            Text(DurationFormat.short(item.duration)).monospacedDigit()
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(SubjectColor.color(for: item.subject, in: model.data.subjects))
                                    .frame(width: 9, height: 9)
                                Text(item.subject.name)
                            }
                        }
                    }
                }
            }
            if !sessions.isEmpty {
                Section("Sessions") {
                    ForEach(sessions) { session in
                        SessionRow(model: model, session: session) { deleting = session }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .overlay {
            if model.data.intervals.isEmpty {
                ContentUnavailableView(
                    "No sessions yet", systemImage: "timer",
                    description: Text("Start the timer or add a session, and your study time appears here."))
            }
        }
        .frame(minWidth: 460, minHeight: 280)
        .toolbar {
            Button("Add Session", systemImage: "plus") { adding = true }
                .help("Add a session by hand")
        }
        .sheet(isPresented: $adding) {
            AddSessionView(model: model, before: week.end) { weekOffset = model.weekOffset(of: $0) }
        }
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

    private func weekHeader(_ week: DateInterval) -> some View {
        HStack(spacing: 12) {
            Text(title(of: week)).fontWeight(.semibold)
            Text(DurationFormat.short(model.total(in: week))).foregroundStyle(.secondary).monospacedDigit()
            Spacer()
            Button("Previous week", systemImage: "chevron.left") { weekOffset -= 1 }
                .disabled(!model.hasHistory(before: week.start))
            Button("Next week", systemImage: "chevron.right") { weekOffset += 1 }
                .disabled(weekOffset == 0)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }

    private func title(of week: DateInterval) -> String {
        switch weekOffset {
        case 0: return "This week"
        case -1: return "Last week"
        default:
            let lastDay = week.end.addingTimeInterval(-1)
            return (week.start..<lastDay).formatted(.interval.month().day().year())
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

struct DurationFields: View {
    @Binding var hours: Int
    @Binding var minutes: Int

    var body: some View {
        HStack {
            TextField("Hours", value: $hours, format: .number).frame(width: 44)
            Text("h")
            TextField("Minutes", value: $minutes, format: .number).frame(width: 44)
            Text("m")
        }
        .labelsHidden()
        .textFieldStyle(.roundedBorder)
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
            DurationFields(hours: $hours, minutes: $minutes)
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
