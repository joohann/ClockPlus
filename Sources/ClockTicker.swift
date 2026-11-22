import AppKit

/// Calls `onTick` exactly on each second or minute boundary.
///
/// One non-repeating timer per tick, rescheduled from the current time, so it never drifts.
/// The timer runs in `.common` mode, so the clock keeps going while a menu is open.
/// Clock changes, time zone changes and wake from sleep trigger an immediate tick.
@MainActor
final class ClockTicker: NSObject {
    enum Granularity {
        case second, minute
        var step: TimeInterval { self == .second ? 1 : 60 }
    }

    var granularity: Granularity {
        didSet { if granularity != oldValue { tick() } }
    }
    var onTick: (Date) -> Void = { _ in }
    private var timer: Timer?

    init(granularity: Granularity) {
        self.granularity = granularity
    }

    func start() {
        let center = NotificationCenter.default
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            center.addObserver(self, selector: #selector(timeDidChange), name: name, object: nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(timeDidChange), name: NSWorkspace.didWakeNotification, object: nil)
        tick()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    @objc private func timeDidChange(_ notification: Notification) {
        Log.clock.debug("Tick on \(notification.name.rawValue, privacy: .public)")
        tick()
    }

    @objc private func tick() {
        onTick(Date())
        scheduleNext()
    }

    private func scheduleNext() {
        timer?.invalidate()
        let step = granularity.step
        let now = Date().timeIntervalSinceReferenceDate
        let next = Date(timeIntervalSinceReferenceDate: (now / step).rounded(.down) * step + step)
        let timer = Timer(fireAt: next, interval: 0, target: self, selector: #selector(tick),
                          userInfo: nil, repeats: false)
        // A little tolerance lets macOS coalesce wake-ups; timers never fire early.
        timer.tolerance = step == 1 ? 0.05 : 0.5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
