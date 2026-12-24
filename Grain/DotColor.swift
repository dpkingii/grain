import AppKit

/// Saved as a preset name ("White" or "Orange"), or as "#RRGGBB" for a custom color.
nonisolated struct DotColor: RawRepresentable, Hashable {
    let rawValue: String

    static let orange = DotColor(rawValue: "Orange")
    static let presets = [DotColor(rawValue: "White"), orange]

    init(rawValue: String) {
        self.rawValue = rawValue
    }

    init(custom color: NSColor) {
        let rgb = color.usingColorSpace(.sRGB) ?? .systemOrange
        let parts = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent]
            .map { Int((min(max($0, 0), 1) * 255).rounded()) }
        rawValue = String(format: "#%02X%02X%02X", parts[0], parts[1], parts[2])
    }

    var nsColor: NSColor {
        if rawValue == "White" { return .white }
        guard rawValue.hasPrefix("#"), let hex = Int(rawValue.dropFirst(), radix: 16) else { return .systemOrange }
        return NSColor(
            srgbRed: CGFloat(hex >> 16 & 0xFF) / 255,
            green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1)
    }
}
