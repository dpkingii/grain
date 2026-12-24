import SwiftUI

struct CompactView: View {
    let model: TimerModel
    let open: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    if model.activeSubjects.count > 1 {
                        SubjectMenu(model: model, open: open) { Text($0).font(.system(size: 12)) }
                            .menuIndicator(.hidden)
                            .opacity(0.55)
                    }
                    Text(DurationFormat.clock(model.elapsed))
                        .font(.system(size: 28, weight: .light).monospacedDigit())
                        .foregroundStyle(model.state == .paused ? .secondary : .primary)
                        .fixedSize()
                    TotalsLine(model: model, separator: "\n").fixedSize()
                }
                Spacer(minLength: 0)
                RoundTimerButtons(model: model, diameter: 30)
                MoreMenu(open: open).opacity(0.55)
            }
            AwayRow(model: model)
            ProblemMessages(model: model)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(width: 290)
    }
}
