import SwiftUI

extension TimerModel {
    var primaryTitle: String {
        switch state {
        case .none: "Start"
        case .running: "Pause"
        case .paused: "Resume"
        }
    }
}

struct SubjectMenu<Title: View>: View {
    let model: TimerModel
    let open: (String) -> Void
    @ViewBuilder let title: (String) -> Title

    var body: some View {
        Menu {
            ForEach(model.activeSubjects) { subject in
                Button(subject.name) { model.selectSubject(subject.id) }
            }
            Divider()
            Button("Edit Subjects…") { open("settings") }
        } label: {
            title(model.subjectName(model.data.lastSubjectID))
        }
        .menuStyle(.borderlessButton)
        .accessibilityLabel("Subject")
    }
}

struct MoreMenu: View {
    let open: (String) -> Void

    var body: some View {
        Menu {
            Button("Sessions") { open("sessions") }
            Button("Settings") { open("settings") }
            Divider()
            Button("Quit Grain") { NSApp.terminate(nil) }
        } label: {
            Image(systemName: "ellipsis")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("More")
    }
}

struct CornerMenus: View {
    let model: TimerModel
    let open: (String) -> Void

    var body: some View {
        HStack {
            if model.activeSubjects.count > 1 {
                SubjectMenu(model: model, open: open) { Text($0).font(.system(size: 12)) }
                    .menuIndicator(.hidden)
                    .frame(maxWidth: 160, alignment: .leading)
            }
            Spacer()
            MoreMenu(open: open)
        }
        .opacity(0.55)
    }
}

struct RoundTimerButtons: View {
    let model: TimerModel
    let diameter: CGFloat

    var body: some View {
        HStack(spacing: diameter * 0.4) {
            Button { model.toggle() } label: {
                label(model.primaryTitle, symbol: model.state == .running ? "pause.fill" : "play.fill")
                    .foregroundStyle(.white)
            }
            .buttonStyle(.glassProminent)
            .tint(.orange)
            .help(model.primaryTitle)
            if model.state != .none {
                Button { model.finish() } label: { label("Finish", symbol: "stop.fill") }
                    .buttonStyle(.glass)
                    .help("Finish")
            }
        }
        .buttonBorderShape(.circle)
    }

    private func label(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .labelStyle(.iconOnly)
            .font(.system(size: diameter / 2, weight: .medium))
            .contentTransition(.symbolEffect(.replace))
            .frame(width: diameter, height: diameter)
    }
}

struct AwayRow: View {
    let model: TimerModel

    var body: some View {
        if let gap = model.awayGap {
            HStack(spacing: 6) {
                Text("Away \(DurationFormat.short(gap.duration))").foregroundStyle(.secondary)
                Button("Add back") { model.addBackAwayTime() }
                    .buttonStyle(.plain)
                    .foregroundStyle(.orange)
            }
        }
    }
}

struct TotalsLine: View {
    let model: TimerModel
    var separator = " · "
    @AppStorage(Preferences.totalsKey) private var totalsDisplay = TotalsDisplay.today

    var body: some View {
        if let text {
            Text(text)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private var text: String? {
        let today = "\(DurationFormat.short(model.today)) today"
        let week = "\(DurationFormat.short(model.thisWeek)) this week"
        return switch totalsDisplay {
        case .today: today
        case .week: week
        case .both: today + separator + week
        case .nothing: nil
        }
    }
}

struct ProblemMessages: View {
    let model: TimerModel

    var body: some View {
        ForEach([model.saveError, model.loadNotice].compactMap { $0 }, id: \.self) { message in
            Text(message)
                .font(.caption)
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
