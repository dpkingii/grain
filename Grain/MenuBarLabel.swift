import SwiftUI

struct MenuBarLabel: View {
    let model: TimerModel

    var body: some View {
        Image(nsImage: Self.image(state: model.state, elapsed: model.elapsed))
    }

    // MenuBarExtra ignores font modifiers on text, so digits would shift as they change.
    // A template image keeps them fixed-width and still follows the menu bar color.
    static func image(state: TimerModel.State, elapsed: TimeInterval) -> NSImage {
        let time = DurationFormat.clock(elapsed)
        let text = NSAttributedString(
            string: state == .none ? "" : time,
            attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)])
        let textSize = text.size()
        let height: CGFloat = 18
        let markWidth: CGFloat = 9
        let gap: CGFloat = state == .none ? 0 : 5
        let size = NSSize(width: ceil(markWidth + gap + textSize.width), height: height)

        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.black.set()
            switch state {
            case .none:
                let ring = NSBezierPath(ovalIn: NSRect(x: 1, y: 5.5, width: 7, height: 7))
                ring.lineWidth = 1.5
                ring.stroke()
            case .running:
                NSBezierPath(ovalIn: NSRect(x: 1, y: 5.5, width: 7, height: 7)).fill()
            case .paused:
                NSBezierPath(rect: NSRect(x: 1, y: 5, width: 2.5, height: 8)).fill()
                NSBezierPath(rect: NSRect(x: 5.5, y: 5, width: 2.5, height: 8)).fill()
            }
            text.draw(at: NSPoint(x: markWidth + gap, y: (height - textSize.height) / 2))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = switch state {
        case .none: "Grain, no session"
        case .running: "Grain, running, \(time)"
        case .paused: "Grain, paused, \(time)"
        }
        return image
    }
}
