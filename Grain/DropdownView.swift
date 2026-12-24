import SwiftUI

struct DropdownView: View {
    let model: TimerModel
    @Environment(\.openWindow) private var openWindow
    @AppStorage(Preferences.totalsKey) private var totalsDisplay = TotalsDisplay.today

    var body: some View {
        VStack(spacing: 20) {
            Text(DurationFormat.clock(model.elapsed))
                .font(.system(size: 44, weight: .light).monospacedDigit())
                .foregroundStyle(model.state == .paused ? .secondary : .primary)

            HStack(spacing: 14) {
                Button { model.toggle() } label: {
                    roundLabel(primaryTitle, symbol: model.state == .running ? "pause.fill" : "play.fill")
                        .foregroundStyle(.white)
                }
                .buttonStyle(.glassProminent)
                .tint(.orange)
                .help(primaryTitle)
                if model.state != .none {
                    Button { model.finish() } label: { roundLabel("Finish", symbol: "stop.fill") }
                        .buttonStyle(.glass)
                        .help("Finish")
                }
            }
            .buttonBorderShape(.circle)

            if let gap = model.awayGap {
                HStack(spacing: 6) {
                    Text("Away \(DurationFormat.short(gap.duration))").foregroundStyle(.secondary)
                    Button("Add back") { model.addBackAwayTime() }
                        .buttonStyle(.plain)
                        .foregroundStyle(.orange)
                }
            }

            if let totals {
                Text(totals)
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            ForEach([model.saveError, model.loadNotice].compactMap { $0 }, id: \.self) { message in
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 20)
        .padding(.top, 40)
        .padding(.bottom, 20)
        .frame(width: 240)
        .overlay(alignment: .top) {
            HStack {
                if model.activeSubjects.count > 1 { subjectMenu }
                Spacer()
                moreMenu
            }
            .opacity(0.55)
            .padding(12)
        }
        .preferredColorScheme(.dark)
    }

    private var totals: String? {
        let today = "\(DurationFormat.short(model.today)) today"
        let week = "\(DurationFormat.short(model.thisWeek)) this week"
        return switch totalsDisplay {
        case .today: today
        case .week: week
        case .both: "\(today) · \(week)"
        case .nothing: nil
        }
    }

    private var primaryTitle: String {
        switch model.state {
        case .none: "Start"
        case .running: "Pause"
        case .paused: "Resume"
        }
    }

    private func roundLabel(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .labelStyle(.iconOnly)
            .font(.system(size: 17, weight: .medium))
            .contentTransition(.symbolEffect(.replace))
            .frame(width: 34, height: 34)
    }

    private var moreMenu: some View {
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

    private var subjectMenu: some View {
        Menu {
            ForEach(model.activeSubjects) { subject in
                Button(subject.name) { model.selectSubject(subject.id) }
            }
            Divider()
            Button("Edit Subjects…") { open("settings") }
        } label: {
            Text(model.subjectName(model.data.lastSubjectID))
                .font(.system(size: 12))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(maxWidth: 160, alignment: .leading)
        .accessibilityLabel("Subject")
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
