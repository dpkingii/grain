import SwiftUI

struct DropdownView: View {
    let model: TimerModel
    @Environment(\.openWindow) private var openWindow
    @AppStorage(Preferences.viewStyleKey) private var viewStyle = ViewStyle.glass

    var body: some View {
        Group {
            switch viewStyle {
            case .glass: GlassView(model: model, open: open)
            case .classic: ClassicView(model: model, open: open)
            case .compact: CompactView(model: model, open: open)
            }
        }
        .font(.system(size: 13))
        .preferredColorScheme(.dark)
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
