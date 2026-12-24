import SwiftUI

struct GlassView: View {
    let model: TimerModel
    let open: (String) -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text(DurationFormat.clock(model.elapsed))
                .font(.system(size: 44, weight: .light).monospacedDigit())
                .foregroundStyle(model.state == .paused ? .secondary : .primary)
            RoundTimerButtons(model: model, diameter: 34)
            AwayRow(model: model)
            TotalsLine(model: model)
            ProblemMessages(model: model).multilineTextAlignment(.center)
        }
        .padding(.horizontal, 20)
        .padding(.top, 40)
        .padding(.bottom, 20)
        .frame(width: 240)
        .overlay(alignment: .top) { CornerMenus(model: model, open: open).padding(12) }
    }
}
