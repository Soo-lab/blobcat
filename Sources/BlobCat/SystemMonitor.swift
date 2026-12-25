import AppKit
import IOKit.ps
import PetCore

/// Watches battery and user input, and lets `ReactionEngine` decide what they
/// mean. Neither source needs any permission. Lives as long as the app.
final class SystemMonitor {
    private let onEvent: (PetEvent) -> Void
    private var engine = ReactionEngine()
    private var timer: Timer?
    private var powerSource: CFRunLoopSource?

    init(onEvent: @escaping (PetEvent) -> Void) { self.onEvent = onEvent }

    func start() {
        // React to the charger at once instead of at the next poll.
        let context = Unmanaged.passUnretained(self).toOpaque()
        if let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            Unmanaged<SystemMonitor>.fromOpaque(context).takeUnretainedValue().sample()
        }, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            powerSource = source
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [unowned self] _ in sample() }
        sample()
    }

    private func sample() {
        // Unlike systemUptime, this clock keeps running while the Mac sleeps.
        let now = Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9
        let events = engine.update(now: now, idle: idleSeconds(), battery: readBattery())
        events.forEach(onEvent)
        schedule()
    }

    /// Poll faster while the user is away, to notice their return quickly.
    private func schedule() {
        let interval = engine.isIdle ? 2.0 : 10.0
        if timer?.timeInterval == interval { return }
        timer?.invalidate()
        // A repeating Timer reports its interval; a one-shot reports zero.
        let next = Timer(timeInterval: interval, repeats: true) { [unowned self] _ in sample() }
        next.tolerance = interval / 4
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    private func idleSeconds() -> Double {
        // All ones is kCGAnyInputEventType, which Swift does not import.
        guard let anyInput = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    /// nil on a Mac without an internal battery.
    private func readBattery() -> BatteryReading? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let entry = IOPSGetPowerSourceDescription(info, source)?
                    .takeUnretainedValue() as? [String: Any],
                  entry[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = entry[kIOPSCurrentCapacityKey] as? Int,
                  let max = entry[kIOPSMaxCapacityKey] as? Int, max > 0,
                  let state = entry[kIOPSPowerSourceStateKey] as? String
            else { continue }
            return BatteryReading(percent: current * 100 / max, pluggedIn: state == kIOPSACPowerValue)
        }
        return nil
    }
}
