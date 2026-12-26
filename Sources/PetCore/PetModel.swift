/// What the pet is doing. Positions are in screen points, y pointing up (AppKit).
public enum PetState: Equatable, CaseIterable {
    case idle, walk, sleep, happy, worried, dragged, falling, landing, celebrate, sulk, greet
}

/// A screen edge a pet can hold on to.
public enum Cling: String, CaseIterable {
    case left, right
}

/// The walkable area: `floor` is the y the pet's feet rest on.
public struct PetBounds: Equatable {
    public var minX: Double
    public var maxX: Double
    public var floor: Double
    public var ceiling: Double

    public init(minX: Double, maxX: Double, floor: Double, ceiling: Double = 100_000) {
        self.ceiling = ceiling
        self.minX = minX
        self.maxX = maxX
        self.floor = floor
    }
}

public struct PetModel {
    public static let walkSpeed = 40.0      // points per second
    public static let gravity = 1800.0      // points per second squared
    public static let landingTime = 0.25
    public static let happyTime = 1.2
    public static let chargingTime = 2.0
    public static let celebrateTime = 4.0
    public static let sulkTime = 5.0
    public static let breakTime = 4.0
    public static let messageTime = 5.0
    public static let breakMessageTime = 10.0

    static let lowBatteryText = "Battery's low... plug me in?"
    static let chargingText = "Charging! Yay!"
    static let breakText = "50 minutes! Time for a break?"
    static let successText = "Build passed! Woo!"
    static let failureText = "Build failed..."

    /// A one-off animation with a message. Higher priority may interrupt lower.
    private struct Reaction {
        let state: PetState
        let text: String
        let duration: Double
        let textDuration: Double
        let priority: Int      // 0 charging, 1 break, 2 build result
    }

    public private(set) var state: PetState = .idle
    /// Left edge of the pet.
    public private(set) var x: Double
    /// Feet of the pet.
    public private(set) var y: Double
    public private(set) var facingRight = true
    /// Seconds spent in the current state.
    public private(set) var stateTime = 0.0
    public var width: Double
    /// Text for the speech bubble, or nil.
    public private(set) var message: String?
    /// Doing something with another pet.
    public private(set) var isInteracting = false
    private var pace = 1.0
    /// A visual effect in progress, and how long it has been running.
    public private(set) var effect: Effect?
    public private(set) var effectTime = 0.0
    public private(set) var isLeaving = false
    /// Heading for a snack.
    public private(set) var isSeeking = false
    private var mournWhenThere = false
    /// The edge being held, and the one being headed for.
    public private(set) var cling: Cling?
    private var goal: Cling?
    private var clingLeft = 0.0
    private var climbingUp = true
    public var height: Double { width * Double(Sprite.height) / Double(Sprite.width) }
    private var velocityX = 0.0
    private var isThrown = false
    private var hitHard = false

    private var velocityY = 0.0
    private var messageLeft = 0.0
    private var isAway = false              // no input for a while
    private var isLowBattery = false
    private var owesBatteryWarning = false
    private var activePriority = -1         // of the reaction now playing
    private var pending: Reaction?          // waiting until it can be seen
    private var stateDuration = 2.0
    private let random: () -> Double

    /// `random` returns values in 0..<1; tests pass a fixed one.
    public init(x: Double, y: Double, width: Double,
                random: @escaping () -> Double = { Double.random(in: 0..<1) }) {
        self.x = x
        self.y = y
        self.width = width
        self.random = random
    }

    public mutating func tick(dt: Double, bounds: PetBounds) {
        stateTime += dt
        if message != nil {
            messageLeft -= dt
            if messageLeft <= 0 { message = nil }
        }
        let rightLimit = max(bounds.minX, bounds.maxX - width)
        if let current = effect {
            effectTime += dt
            if effectTime >= current.duration && current != .farewell { effect = nil }
        }
        if isLeaving {
            y += 45 * dt            // the ghost drifts upward
            return
        }

        if state == .dragged { return }

        x = min(max(x, bounds.minX), rightLimit)
        if cling != nil {
            hold(dt: dt, bounds: bounds)
            return
        }

        if state == .falling {
            velocityY -= Self.gravity * dt
            y += velocityY * dt
            x += velocityX * dt
            if x < bounds.minX || x > rightLimit {             // bounce off the screen edge
                x = min(max(x, bounds.minX), rightLimit)
                velocityX = -velocityX * 0.6
                facingRight = velocityX >= 0
            }
            if y <= bounds.floor {
                y = bounds.floor
                let impact = -velocityY
                if isThrown && impact > 350 {
                    hitHard = hitHard || impact > 700
                    velocityY = impact * 0.45
                    velocityX *= 0.7
                } else {
                    (velocityX, velocityY, isThrown) = (0, 0, false)
                    goal = nil
                    enter(.landing, for: Self.landingTime)
                }
            }
            return
        }

        // The floor moved (Dock shown or hidden, screen changed).
        if y > bounds.floor + 0.5 {
            velocityY = 0
            enter(.falling, for: .infinity)
            return
        }
        y = bounds.floor

        if state == .walk {
            x += (facingRight ? 1 : -1) * Self.walkSpeed * pace * dt
            if let side = goal, side == .left ? x <= bounds.minX : x >= rightLimit {
                attach(side)
                return
            }
            if x >= rightLimit {
                x = rightLimit
                facingRight = false
            } else if x <= bounds.minX {
                x = bounds.minX
                facingRight = true
            }
        }

        guard stateTime >= stateDuration else { return }
        if state == .idle {
            facingRight = random() < 0.5
            enter(.walk, for: 3 + random() * 6)
        } else {
            settle()
        }
    }

    public mutating func handle(_ event: PetEvent) {
        switch event {
        case .lowBattery:
            guard !isLowBattery else { return }
            isLowBattery = true
            owesBatteryWarning = true
            if pending?.priority == 0 { pending = nil }        // unplugged again
            if isCalm { settle() }
        case .batteryOK:
            clearLowBattery()
        case .charging:
            clearLowBattery()
            guard !isAway else { return }
            react(Reaction(state: .happy, text: Self.chargingText, duration: Self.chargingTime,
                           textDuration: Self.chargingTime, priority: 0))
        case .userIdle:
            isAway = true
            if isCalm { settle() }
        case .userActive:
            isAway = false
            if state == .sleep { settle() }
        case .breakDue:
            guard !isAway else { return }                      // already on a break
            react(Reaction(state: .happy, text: Self.breakText, duration: Self.breakTime,
                           textDuration: Self.breakMessageTime, priority: 1))
        case .buildSucceeded:
            react(Reaction(state: .celebrate, text: Self.successText, duration: Self.celebrateTime,
                           textDuration: Self.messageTime, priority: 2))
        case .gitCommit, .gitMerge:
            react(Reaction(state: .celebrate, text: event == .gitCommit ? "Committed!" : "Merged!",
                           duration: 2.5, textDuration: 3, priority: 2))
        case .gitPush:
            react(Reaction(state: .happy, text: "Pushing!", duration: 2.5, textDuration: 3, priority: 2))
        case .claudeStart:
            react(Reaction(state: .happy, text: "Thinking...", duration: 1.5, textDuration: 3, priority: 2))
        case .claudeWaiting:
            react(Reaction(state: .happy, text: "Claude needs you!", duration: 4, textDuration: 10, priority: 2))
        case .claudeDone:
            react(Reaction(state: .celebrate, text: "Claude's done!", duration: 3, textDuration: 5, priority: 2))
        case .buildFailed:
            react(Reaction(state: .sulk, text: Self.failureText, duration: Self.sulkTime,
                           textDuration: Self.messageTime, priority: 2))
        }
    }

    /// On the ground and not busy with a reaction, so free to change mood.
    private var isCalm: Bool {
        switch state {
        case .idle, .walk, .worried: return true
        case .happy: return activePriority < 0
        case .sleep, .dragged, .falling, .landing, .celebrate, .sulk, .greet: return false
        }
    }

    private var isAirborne: Bool {
        state == .dragged || state == .falling || state == .landing
    }

    private mutating func clearLowBattery() {
        isLowBattery = false
        owesBatteryWarning = false
        if state == .worried { settle() }
    }

    private mutating func react(_ reaction: Reaction) {
        if isAirborne || reaction.priority < activePriority {
            if reaction.priority >= pending?.priority ?? 0 { pending = reaction }
            return
        }
        play(reaction)
    }

    private mutating func play(_ reaction: Reaction) {
        enter(reaction.state, for: reaction.duration)
        activePriority = reaction.priority
        say(reaction.text, for: reaction.textDuration)
    }

    private mutating func say(_ text: String, for duration: Double) {
        message = text
        messageLeft = duration
    }

    /// Picks what to do once the current state is over.
    private mutating func settle() {
        if hitHard {
            let wasBumped = isInteracting
            hitHard = false
            enter(.worried, for: Effect.dizzy.duration)
            start(.dizzy)
            isInteracting = wasBumped
            return
        }
        if mournWhenThere {
            mournWhenThere = false
            enter(.sulk, for: Effect.lonely.duration)
            start(.lonely)
            isInteracting = true
            say("I miss my friend…", for: Self.messageTime)
            return
        }
        if let next = pending {
            pending = nil
            if next.priority == 2 || !isAway {
                play(next)
                return
            }
        }
        if isAway {
            enter(.sleep, for: .infinity)
        } else if isLowBattery {
            enter(.worried, for: .infinity)
            if owesBatteryWarning {
                owesBatteryWarning = false
                say(Self.lowBatteryText, for: Self.messageTime)
            }
        } else {
            enter(.idle, for: 2 + random() * 5)
        }
    }

    public static let previewTime = 5.0

    /// Shows an animation on demand; it normally waits for its trigger.
    public mutating func preview(_ animation: PetState) {
        guard !isAirborne else { return }
        isAway = false
        enter(animation, for: Self.previewTime)
    }

    /// Free to meet another pet.
    public var isSociable: Bool {
        (state == .idle || state == .walk) && effect == nil && cling == nil && goal == nil
            && !isSeeking && !mournWhenThere
    }

    public mutating func walk(toward target: Double) {
        guard isSociable else { return }
        facingRight = target > x
        enter(.walk, for: abs(target - x) / Self.walkSpeed)
    }

    public mutating func join(_ part: Meeting.Part, at newX: Double) {
        guard isSociable else { return }
        x = newX
        enter(part.state, for: part.duration)
        facingRight = part.facingRight
        pace = part.pace
        isInteracting = true
        say(part.text, for: min(part.duration, 3))
    }

    public mutating func grab() {
        guard !isLeaving else { return }
        (velocityX, isThrown, hitHard, mournWhenThere) = (0, false, false, false)
        (cling, goal) = (nil, nil)
        velocityY = 0
        isAway = false
        enter(.dragged, for: .infinity)
    }

    public mutating func drag(toX newX: Double, y newY: Double) {
        guard state == .dragged else { return }
        x = newX
        y = newY
    }

    /// A fast release throws the pet; a gentle one just drops it.
    public mutating func release(velocityX vx: Double = 0, velocityY vy: Double = 0) {
        guard state == .dragged else { return }
        isThrown = (vx * vx + vy * vy).squareRoot() > 300
        velocityX = isThrown ? min(max(vx, -1500), 1500) : 0
        velocityY = isThrown ? min(max(vy, -1500), 1500) : 0
        enter(.falling, for: .infinity)
    }

    private mutating func start(_ newEffect: Effect) {
        effect = newEffect
        effectTime = 0
    }

    public mutating func appear() { start(.spawn) }

    /// Says goodbye; nothing else affects the pet afterwards.
    public mutating func leave() {
        start(.farewell)
        isLeaving = true
        isInteracting = true
        say("Bye…", for: 2)
    }

    public var hasLeft: Bool { isLeaving && effectTime >= Effect.farewell.duration }

    /// A friend was taken away: go to where they were, then be sad.
    public mutating func mourn(at spot: Double) {
        guard !isLeaving, !isAirborne, cling == nil else { return }
        isAway = false
        enter(.walk, for: min(abs(spot - x) / Self.walkSpeed, 5))
        facingRight = spot > x
        mournWhenThere = true
        isInteracting = true
        say("…?", for: 2)
    }

    public mutating func seek(snackAt target: Double) {
        guard isSociable else { return }
        enter(.walk, for: min(abs(target - x) / (Self.walkSpeed * 3), 12) + 0.5)
        facingRight = target > x
        pace = 3
        isSeeking = true
    }

    public mutating func eat() {
        enter(.happy, for: 2.5)
        isInteracting = true
        say("Yum!", for: 2.5)
    }

    /// Knocked backwards by a collision, then dizzy. `direction` is -1 or 1.
    public mutating func bump(direction: Double) {
        guard isSociable else { return }
        enter(.falling, for: .infinity)
        facingRight = direction < 0            // still looking at what it hit
        (velocityX, velocityY) = (260 * direction, 420)
        (isThrown, hitHard, isInteracting) = (true, true, true)
        if direction < 0 { start(.bump) }      // one burst, where they touched
        say(direction < 0 ? "Oof!" : "Ouch!", for: 2)
    }

    /// Walks to a side of the screen, to climb it.
    public mutating func go(to side: Cling, bounds: PetBounds) {
        guard isSociable else { return }
        let target = side == .left ? bounds.minX : bounds.maxX - width
        enter(.walk, for: abs(target - x) / (Self.walkSpeed * 3) + 1)
        facingRight = side == .right
        pace = 3
        goal = side
    }

    private mutating func attach(_ side: Cling) {
        (velocityX, velocityY, isThrown, goal) = (0, 0, false, nil)
        enter(.walk, for: 3 + random() * 3)
        cling = side
        clingLeft = 8 + random() * 12
        climbingUp = true
    }

    /// No gravity while holding on: climb up and down the side.
    private mutating func hold(dt: Double, bounds: PetBounds) {
        clingLeft -= dt
        if clingLeft <= 0 {
            velocityY = 0
            enter(.falling, for: .infinity)
            return
        }
        let step = state == .walk ? Self.walkSpeed * dt : 0
        // Turned a quarter, the pet is `height` across and `width` tall.
        x = cling == .left ? bounds.minX : bounds.maxX - height
        let highest = bounds.ceiling - width
        y += climbingUp ? step : -step
        if y >= highest { climbingUp = false }
        if y <= bounds.floor { climbingUp = true }
        y = min(max(y, bounds.floor), highest)
        facingRight = (cling == .right) == climbingUp
        guard stateTime >= stateDuration else { return }
        if state == .idle {
            enter(.walk, for: 3 + random() * 4)
        } else {
            settle()
        }
    }

    /// Carried along by the window underneath.
    public mutating func ride(dx: Double, dy: Double) {
        guard !isAirborne else { return }
        x += dx
        y += dy
    }

    public mutating func exclaim(_ text: String) {
        guard !isLeaving else { return }
        isInteracting = true
        say(text, for: 3)
    }

    /// The mouse was wiggled over the pet: it purrs, and gets dizzy if that goes on.
    public mutating func shaken() {
        guard !isAirborne, !isLeaving, cling == nil, effect != .dizzy else { return }
        isAway = false
        if state == .happy && message == Self.purrText {
            enter(.idle, for: Effect.dizzy.duration)
            start(.dizzy)
            say("Whoa…", for: 2)
        } else {
            enter(.happy, for: 2.5)
            say(Self.purrText, for: 2.5)
        }
        isInteracting = true
    }

    static let purrText = "Purr…"

    public mutating func pet() {
        guard !isAirborne, !isLeaving else { return }
        isAway = false          // a click also wakes a sleeping pet
        enter(.happy, for: Self.happyTime)
    }

    private mutating func enter(_ newState: PetState, for duration: Double) {
        state = newState
        if newState == .falling || newState == .dragged { cling = nil }
        stateTime = 0
        stateDuration = duration
        activePriority = -1
        pace = 1
        if newState != .landing { isInteracting = false }     // keep talking through a bounce
        isSeeking = false
        if effect != .spawn && effect != .farewell { effect = nil }
        // These have z's and other details that should not be drawn mirrored.
        if newState == .sleep || newState == .worried || newState == .celebrate || newState == .sulk {
            facingRight = true
        }
    }
}
