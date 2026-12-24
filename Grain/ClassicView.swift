import SwiftUI

private extension Color {
    static let sand = Color(red: 0.90, green: 0.79, blue: 0.62)
}

struct ClassicView: View {
    let model: TimerModel
    let open: (String) -> Void

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Text(DurationFormat.clock(model.elapsed))
                    .font(.system(size: 42, weight: .light).monospacedDigit())
                    .foregroundStyle(model.state == .running ? Color.sand : .primary)
                SubjectMenu(model: model, open: open) { Text($0) }.fixedSize()
            }

            HStack(spacing: 8) {
                Button(model.primaryTitle) { model.toggle() }
                    .buttonStyle(WideButtonStyle(prominent: true))
                if model.state != .none {
                    Button("Finish") { model.finish() }
                        .buttonStyle(WideButtonStyle(prominent: false))
                }
            }

            if let gap = model.awayGap {
                HStack {
                    Text("Away \(DurationFormat.short(gap.duration))").foregroundStyle(.secondary)
                    Spacer()
                    Button("Add back") { model.addBackAwayTime() }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.sand)
                }
            }

            Divider()
            totals
            ProblemMessages(model: model).frame(maxWidth: .infinity, alignment: .leading)
            Divider()

            HStack {
                Button("Sessions") { open("sessions") }
                Spacer()
                Button("Settings") { open("settings") }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(width: 260)
        .background(Color(white: 0.09))
    }

    private var totals: some View {
        VStack(spacing: 6) {
            totalRow("Today", model.today)
            totalRow("This week", model.thisWeek)
            ForEach(model.thisWeekBySubject, id: \.subject.id) { item in
                totalRow(item.subject.name, item.duration)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 12)
            }
        }
    }

    private func totalRow(_ title: String, _ duration: TimeInterval) -> some View {
        HStack {
            Text(title).lineLimit(1)
            Spacer()
            Text(DurationFormat.short(duration)).monospacedDigit()
        }
    }
}

private struct WideButtonStyle: ButtonStyle {
    let prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.medium)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .foregroundStyle(prominent ? Color.black : .primary)
            .background(prominent ? Color.sand : Color(white: 0.2), in: .rect(cornerRadius: 8))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.rect)
    }
}
