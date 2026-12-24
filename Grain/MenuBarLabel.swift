import SwiftUI

struct MenuBarLabel: View {
    let model: TimerModel
    @AppStorage(Preferences.dotColorKey) private var dotColor = DotColor.orange

    var body: some View {
        Image(nsImage: Self.image(state: model.state, elapsed: model.elapsed, dot: dotColor.nsColor))
    }

    // MenuBarExtra ignores font modifiers on text, so digits would shift as they change.
    // An image keeps them fixed-width. Template images can't show the colored dot, so the
    // running image uses labelColor, which resolves against the menu bar when drawn.
    static func image(state: TimerModel.State, elapsed: TimeInterval, dot: NSColor) -> NSImage {
        let time = DurationFormat.clock(elapsed)
        let text = NSAttributedString(
            string: state == .none ? "" : time,
            attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium),
                .foregroundColor: NSColor.labelColor,
            ])
        let textSize = text.size()
        let height: CGFloat = 18
        let markWidth: CGFloat = state == .none ? 16 : 9
        let gap: CGFloat = state == .none ? 0 : 5
        let size = NSSize(width: ceil(markWidth + gap + textSize.width), height: height)

        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.labelColor.set()
            switch state {
            case .none:
                let center = NSPoint(x: 7.5, y: height / 2)
                let radius: CGFloat = 6.5
                let ring = NSBezierPath()
                ring.lineWidth = 2
                ring.lineCapStyle = .round
                ring.appendArc(withCenter: center, radius: radius, startAngle: 7, endAngle: 83, clockwise: true)
                ring.stroke()
                let offset = radius * cos(.pi / 4)
                NSBezierPath(ovalIn: NSRect(x: center.x + offset - 2.5, y: center.y + offset - 2.5, width: 5, height: 5)).fill()
            case .running:
                dot.setFill()
                NSBezierPath(ovalIn: NSRect(x: 1, y: 5.5, width: 7, height: 7)).fill()
            case .paused:
                NSBezierPath(rect: NSRect(x: 1, y: 5, width: 2.5, height: 8)).fill()
                NSBezierPath(rect: NSRect(x: 5.5, y: 5, width: 2.5, height: 8)).fill()
            }
            text.draw(at: NSPoint(x: markWidth + gap, y: (height - textSize.height) / 2))
            return true
        }
        image.isTemplate = state != .running
        image.accessibilityDescription = switch state {
        case .none: "Grain, no session"
        case .running: "Grain, running, \(time)"
        case .paused: "Grain, paused, \(time)"
        }
        return image
    }
}
