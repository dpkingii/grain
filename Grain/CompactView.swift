import SwiftUI

struct CompactView: View {
    let model: TimerModel
    let open: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CornerMenus(model: model, open: open)
            HStack {
                Text(DurationFormat.clock(model.elapsed))
                    .font(.system(size: 28, weight: .light).monospacedDigit())
                    .foregroundStyle(model.state == .paused ? .secondary : .primary)
                Spacer()
                RoundTimerButtons(model: model, diameter: 22)
            }
            AwayRow(model: model)
            TotalsLine(model: model)
            ProblemMessages(model: model)
        }
        .padding(12)
        .frame(width: 240)
    }
}
