import AppKit

final class ActivityMonitor: NSObject {
    private let model: TimerModel
    private var timer: Timer?

    init(model: TimerModel) {
        self.model = model
        super.init()

        let timer = Timer(timeInterval: 0.5, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(systemPaused), name: NSWorkspace.willSleepNotification, object: nil)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(systemPaused), name: .init("com.apple.screenIsLocked"), object: nil)
    }

    @objc private func tick() {
        let anyInput = CGEventType(rawValue: ~0)!
        model.tick(idleSeconds: CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput))
    }

    @objc private func systemPaused() {
        model.systemPaused()
    }
}
