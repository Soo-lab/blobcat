/// One reading of the internal battery.
public struct BatteryReading: Equatable {
    /// 0...100.
    public var percent: Int
    /// On external power, whether or not current is flowing into the battery.
    public var pluggedIn: Bool

    public init(percent: Int, pluggedIn: Bool) {
        self.percent = percent
        self.pluggedIn = pluggedIn
    }
}

/// Turns periodic readings into events. Pure: time only enters through `update`.
///
/// Rules:
/// - Battery events are emitted on changes only. Low means on battery at or
///   below 20%; it ends on plugging in or on rising above 22% (so a reading
///   that wobbles around 20% does not repeat the warning).
/// - 5 minutes without input is `userIdle`, and counts as a break.
/// - `breakDue` comes after 50 minutes of activity without a break, and again
///   every 15 further minutes. Pauses shorter than 5 minutes count as activity,
///   but the reminder waits until someone is at the keyboard.
/// - A long gap between readings means the machine slept. It never counts as
///   activity; if the time away reaches 5 minutes it is a break.
public struct ReactionEngine {
    public static let lowPercent = 20
    public static let recoveredPercent = 23
    public static let idleAfter = 300.0
    public static let breakAfter = 50 * 60.0
    public static let remindEvery = 15 * 60.0
    /// Readings further apart than this had a system sleep between them.
    public static let sleepGap = 60.0
    /// Input this recent means someone is there to read a reminder.
    public static let presentWithin = 60.0

    public private(set) var isIdle = false
    /// Seconds of activity since the last break.
    public private(set) var activeTime = 0.0

    private var nextReminder = Self.breakAfter
    private var isLow = false
    private var wasPluggedIn: Bool?
    private var last: (time: Double, idle: Double)?

    public init() {}

    /// `now` is in seconds on a clock that keeps running during system sleep.
    /// `idle` is seconds since the last input. `battery` is nil when there is
    /// no battery or it could not be read.
    public mutating func update(now: Double, idle: Double, battery: BatteryReading?) -> [PetEvent] {
        var events: [PetEvent] = []
        if let battery { events += update(battery) }

        var elapsed = 0.0
        if let last {
            let gap = max(0, now - last.time)
            if gap <= Self.sleepGap {
                elapsed = gap
            } else if last.idle + gap >= Self.idleAfter {
                startOver()
            }
        }
        last = (now, idle)

        if idle >= Self.idleAfter {
            startOver()
            if !isIdle {
                isIdle = true
                events.append(.userIdle)
            }
        } else if isIdle {
            isIdle = false
            events.append(.userActive)
        } else {
            activeTime += elapsed
            if activeTime >= nextReminder && idle < Self.presentWithin {
                nextReminder = activeTime + Self.remindEvery
                events.append(.breakDue)
            }
        }
        return events
    }

    private mutating func update(_ battery: BatteryReading) -> [PetEvent] {
        var events: [PetEvent] = []
        let low = !battery.pluggedIn
            && battery.percent < (isLow ? Self.recoveredPercent : Self.lowPercent + 1)
        if low != isLow {
            isLow = low
            events.append(low ? .lowBattery : .batteryOK)
        }
        // After batteryOK, so that the pet ends up reacting to the charger.
        if wasPluggedIn == false && battery.pluggedIn { events.append(.charging) }
        wasPluggedIn = battery.pluggedIn
        return events
    }

    private mutating func startOver() {
        activeTime = 0
        nextReminder = Self.breakAfter
    }
}
