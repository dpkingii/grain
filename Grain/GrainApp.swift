import KeyboardShortcuts
import SwiftUI

extension KeyboardShortcuts.Name {
    static let toggleTimer = Self("toggleTimer", default: .init(.s, modifiers: [.control, .option]))
}

enum TotalsDisplay: String, CaseIterable {
    case today = "Today"
    case week = "This week"
    case both = "Both"
    case nothing = "Nothing"
}

enum ViewStyle: String, CaseIterable {
    case glass = "Glass"
    case classic = "Classic"
    case compact = "Compact"
}

enum Preferences {
    static let dotColorKey = "dotColor"
    static let viewStyleKey = "viewStyle"
    static let totalsKey = "totalsDisplay"
    static let idleLimitKey = "idleLimitMinutes"
    static let defaultIdleLimit = 5

    static var idleLimit: TimeInterval {
        let minutes = UserDefaults.standard.object(forKey: idleLimitKey) as? Int ?? defaultIdleLimit
        return TimeInterval(minutes * 60)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = TimerModel(
        store: SessionStore(url: SessionStore.defaultURL),
        idleLimit: { Preferences.idleLimit })
    private var monitor: ActivityMonitor?

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor = ActivityMonitor(model: model)
        KeyboardShortcuts.onKeyDown(for: .toggleTimer) { [model] in model.toggle() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.pause()
    }
}

@main
struct GrainApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            DropdownView(model: delegate.model)
        } label: {
            MenuBarLabel(model: delegate.model)
        }
        .menuBarExtraStyle(.window)

        Window("Sessions", id: "sessions") {
            SessionsView(model: delegate.model).preferredColorScheme(.dark)
        }
        .defaultSize(width: 520, height: 420)

        Window("Grain Settings", id: "settings") {
            SettingsView(model: delegate.model).preferredColorScheme(.dark)
        }
        .windowResizability(.contentSize)
    }
}
