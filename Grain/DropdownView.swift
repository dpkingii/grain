import SwiftUI

extension Color {
    static let grainBackground = Color(white: 0.09)
    static let grainAccent = Color(red: 0.90, green: 0.79, blue: 0.62)
}

struct DropdownView: View {
    let model: TimerModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Text(DurationFormat.clock(model.elapsed))
                    .font(.system(size: 42, weight: .light).monospacedDigit())
                    .foregroundStyle(model.state == .running ? Color.grainAccent : .primary)
                subjectMenu
            }

            HStack(spacing: 8) {
                Button(primaryTitle) { model.toggle() }
                    .buttonStyle(GrainButtonStyle(prominent: true))
                if model.state != .none {
                    Button("Finish") { model.finish() }
                        .buttonStyle(GrainButtonStyle(prominent: false))
                }
            }

            if let gap = model.awayGap {
                HStack {
                    Text("Away \(DurationFormat.short(gap.duration))").foregroundStyle(.secondary)
                    Spacer()
                    Button("Add back") { model.addBackAwayTime() }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.grainAccent)
                }
            }

            Divider()
            totals

            ForEach([model.saveError, model.loadNotice].compactMap { $0 }, id: \.self) { message in
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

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
        .font(.system(size: 13))
        .padding(18)
        .frame(width: 260)
        .background(Color.grainBackground)
        .preferredColorScheme(.dark)
    }

    private var primaryTitle: String {
        switch model.state {
        case .none: "Start"
        case .running: "Pause"
        case .paused: "Resume"
        }
    }

    private var subjectMenu: some View {
        Menu(model.subjectName(model.data.lastSubjectID)) {
            ForEach(model.activeSubjects) { subject in
                Button(subject.name) { model.selectSubject(subject.id) }
            }
            Divider()
            Button("Edit Subjects…") { open("settings") }
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel("Subject")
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

    private func open(_ id: String) {
        closeDropdown()
        openWindow(id: id)
        NSApp.activate(ignoringOtherApps: true)
    }

    // dismiss() hides the dropdown but leaves the menu bar item thinking it's open,
    // so the next click does nothing. Clicking the item keeps both in sync.
    private func closeDropdown() {
        for window in NSApp.windows {
            if let button = statusBarButton(in: window.contentView) {
                button.performClick(nil)
                return
            }
        }
    }

    private func statusBarButton(in view: NSView?) -> NSStatusBarButton? {
        guard let view else { return nil }
        if let button = view as? NSStatusBarButton { return button }
        return view.subviews.lazy.compactMap { statusBarButton(in: $0) }.first
    }
}

struct GrainButtonStyle: ButtonStyle {
    let prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.medium)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .foregroundStyle(prominent ? Color.black : .primary)
            .background(prominent ? Color.grainAccent : Color(white: 0.2), in: .rect(cornerRadius: 8))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.rect)
    }
}
