/// What the pet is doing. Positions are in screen points, y pointing up (AppKit).
public enum PetState: Equatable, CaseIterable {
    case idle, walk, sleep, happy, worried, dragged, falling, landing, celebrate, sulk
}

/// The walkable area: `floor` is the y the pet's feet rest on.
public struct PetBounds: Equatable {
    public var minX: Double
    public var maxX: Double
    public var floor: Double

    public init(minX: Double, maxX: Double, floor: Double) {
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

        if state == .dragged { return }

        x = min(max(x, bounds.minX), rightLimit)

        if state == .falling {
            velocityY -= Self.gravity * dt
            y += velocityY * dt
            if y <= bounds.floor {
                y = bounds.floor
                velocityY = 0
                enter(.landing, for: Self.landingTime)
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
            x += (facingRight ? 1 : -1) * Self.walkSpeed * dt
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
        case .sleep, .dragged, .falling, .landing, .celebrate, .sulk: return false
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

    public mutating func grab() {
        velocityY = 0
        isAway = false
        enter(.dragged, for: .infinity)
    }

    public mutating func drag(toX newX: Double, y newY: Double) {
        guard state == .dragged else { return }
        x = newX
        y = newY
    }

    public mutating func release() {
        guard state == .dragged else { return }
        velocityY = 0
        enter(.falling, for: .infinity)
    }

    public mutating func pet() {
        guard !isAirborne else { return }
        isAway = false          // a click also wakes a sleeping pet
        enter(.happy, for: Self.happyTime)
    }

    private mutating func enter(_ newState: PetState, for duration: Double) {
        state = newState
        stateTime = 0
        stateDuration = duration
        activePriority = -1
        // These have z's and other details that should not be drawn mirrored.
        if newState == .sleep || newState == .worried || newState == .celebrate || newState == .sulk {
            facingRight = true
        }
    }
}
