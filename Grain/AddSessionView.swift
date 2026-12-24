import SwiftUI

struct AddSessionView: View {
    let model: TimerModel
    let onAdd: (Date) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var subjectID: UUID
    @State private var start: Date
    @State private var hours = 1
    @State private var minutes = 0

    init(model: TimerModel, before limit: Date, onAdd: @escaping (Date) -> Void) {
        self.model = model
        self.onAdd = onAdd
        _subjectID = State(initialValue: model.data.lastSubjectID)
        _start = State(initialValue: model.latestFreeStart(duration: 3600, before: limit))
    }

    private var isValidDuration: Bool {
        hours >= 0 && (0..<60).contains(minutes) && hours + minutes > 0
    }

    var body: some View {
        let slot = model.slot(start: start, duration: TimeInterval(hours * 3600 + minutes * 60))
        VStack(spacing: 0) {
            Form {
                Section("Add Session") {
                    Picker("Subject", selection: $subjectID) {
                        ForEach(model.activeSubjects) { Text($0.name).tag($0.id) }
                    }
                    DatePicker("Started", selection: $start, in: ...model.now)
                    LabeledContent("Duration") { DurationFields(hours: $hours, minutes: $minutes) }
                    if isValidDuration, case .failure(let problem) = slot {
                        Text(problem.rawValue).font(.caption).foregroundStyle(.orange)
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Add") {
                    guard case .success(let slot) = slot else { return }
                    model.addSession(subjectID: subjectID, in: slot)
                    onAdd(slot.start)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!isValidDuration || (try? slot.get()) == nil)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 380, height: 270)
    }
}
