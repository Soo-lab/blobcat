import PetCore

/// Feeds a ReactionEngine with fake time.
private struct Clock {
    var engine = ReactionEngine()
    var now = 1000.0

    /// Advances by `seconds` in one step, as if the machine slept through it.
    mutating func read(after seconds: Double = 0, idle: Double = 0,
                       battery: BatteryReading? = nil) -> [PetEvent] {
        now += seconds
        return engine.update(now: now, idle: idle, battery: battery)
    }

    /// Someone typing, polled every 10 seconds.
    mutating func work(minutes: Double) -> [PetEvent] {
        (0..<Int(minutes * 6)).flatMap { _ in read(after: 10) }
    }

    /// Nobody typing, awake and polled every 10 seconds.
    mutating func away(minutes: Double) -> [PetEvent] {
        (1...Int(minutes * 6)).flatMap { read(after: 10, idle: Double($0) * 10) }
    }
}

private func on(_ percent: Int) -> BatteryReading { BatteryReading(percent: percent, pluggedIn: false) }
private func plugged(_ percent: Int) -> BatteryReading { BatteryReading(percent: percent, pluggedIn: true) }

func reactionTests() {
    batteryTests()
    idleTests()
    breakTests()
    systemSleepTests()
}

private func batteryTests() {
    do {
        var c = Clock()
        check(c.read(battery: on(50)) == [], "healthy battery at launch is silent")
        check(c.read(battery: on(21)) == [], "21% is not low")
        check(c.read(battery: on(20)) == [.lowBattery], "20% is low")
        check(c.read(battery: on(20)) == [], "low is not repeated")
        check(c.read(battery: on(5)) == [], "still low, still quiet")
        check(c.read(battery: plugged(5)) == [.batteryOK, .charging], "plugging in while low")
        check(c.read(battery: plugged(6)) == [], "charging is not repeated")
        check(c.read(battery: on(6)) == [.lowBattery], "unplugged while still low")
    }
    do {
        var c = Clock()
        check(c.read(battery: on(10)) == [.lowBattery], "low at launch")
    }
    do {
        var c = Clock()
        check(c.read(battery: plugged(10)) == [], "plugged in at launch is silent, even when low")
        check(c.read(battery: on(50)) == [], "unplugging a healthy battery is silent")
        check(c.read(battery: plugged(50)) == [.charging], "plugging in a healthy battery")
    }
    do {
        var c = Clock()
        _ = c.read(battery: on(20))
        check(c.read(battery: on(21)) == [], "wobble above 20 stays low")
        check(c.read(battery: on(20)) == [], "wobble does not repeat the warning")
        check(c.read(battery: on(23)) == [.batteryOK], "recovery on battery")
    }
    do {
        var c = Clock()
        check(c.read(battery: nil) == [], "no battery")
        _ = c.read(battery: on(15))
        check(c.read(battery: nil) == [], "failed read emits nothing")
        check(c.read(battery: on(15)) == [], "failed read does not forget the state")
    }
}

private func idleTests() {
    var c = Clock()
    check(c.read() == [], "active at launch is silent")
    check(c.read(after: 10, idle: 299) == [], "not yet idle")
    check(c.read(after: 1, idle: 300) == [.userIdle], "idle at 5 minutes")
    check(c.read(after: 10, idle: 310) == [], "idle is not repeated")
    check(c.read(after: 2, idle: 1) == [.userActive], "input again")
    check(c.read(after: 10) == [], "active is not repeated")

    var launched = Clock()
    check(launched.read(idle: 4000) == [.userIdle], "idle at launch")
}

private func breakTests() {
    do {
        var c = Clock()
        _ = c.read()
        check(c.work(minutes: 49) == [], "no reminder before 50 minutes")
        check(c.work(minutes: 1) == [.breakDue], "reminder at 50 minutes")
        check(c.work(minutes: 14) == [], "no nagging")
        check(c.work(minutes: 1) == [.breakDue], "reminds again after 15 minutes")
        check(c.work(minutes: 15) == [.breakDue], "and again")
    }
    do {
        var c = Clock()
        _ = c.read()
        _ = c.work(minutes: 40)
        check(c.away(minutes: 6) == [.userIdle], "walks away")
        check(c.read(after: 10) == [.userActive], "comes back")
        check(c.work(minutes: 49) == [], "break restarted the clock")
        check(c.work(minutes: 1) == [.breakDue], "50 minutes after the break")
    }
    do {
        var c = Clock()
        _ = c.read()
        _ = c.work(minutes: 40)
        check(c.away(minutes: 4) == [], "short pause is not idle")
        check(c.work(minutes: 6) == [.breakDue], "short pause counts as activity")
    }
    do {
        var c = Clock()
        _ = c.read()
        _ = c.work(minutes: 48)
        check(c.away(minutes: 4) == [], "no reminder to an empty chair")
        check(c.read(after: 10) == [.breakDue], "reminder on return from a short pause")
    }
}

private func systemSleepTests() {
    do {
        var c = Clock()
        _ = c.read()
        _ = c.work(minutes: 40)
        check(c.read(after: 8 * 3600) == [], "no reminder on waking")
        check(c.engine.activeTime == 0, "long sleep is a break")
        check(c.work(minutes: 49) == [], "clock restarted")
        check(c.work(minutes: 1) == [.breakDue], "50 minutes after waking")
    }
    do {
        var c = Clock()
        _ = c.read()
        _ = c.work(minutes: 40)
        check(c.read(after: 200) == [], "short sleep")
        check(c.engine.activeTime == 2400, "short sleep is not activity, nor a break")
        check(c.work(minutes: 9) == [], "sleep did not count")
        check(c.work(minutes: 1) == [.breakDue], "reminder after 50 awake minutes")
    }
    do {
        var c = Clock()
        _ = c.read()
        _ = c.work(minutes: 40)
        _ = c.away(minutes: 3)
        _ = c.read(after: 180)
        check(c.engine.activeTime == 0, "pause plus sleep over 5 minutes is a break")
    }
    do {
        var c = Clock()
        _ = c.read()
        _ = c.away(minutes: 6)
        check(c.read(after: 3600, idle: 3960) == [], "still idle after a dark wake")
        check(c.read(after: 3600) == [.userActive], "active on waking")
    }
    do {
        var c = Clock()
        _ = c.read()
        check(c.read(after: -500) == [] && c.engine.activeTime == 0, "clock going backwards is ignored")
    }
}
