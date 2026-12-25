/// Decides when pets meet. Pure: the app feeds it positions and applies the answers.
public struct Social {
    public struct Peer: Equatable {
        /// Left edge, feet and width, in screen points.
        public let x, y, width: Double
        /// Standing or strolling, with nothing more important going on.
        public let isFree: Bool
        /// Walking left (-1), right (1) or not at all (0).
        public let heading: Int

        public init(x: Double, y: Double, width: Double, isFree: Bool, heading: Int = 0) {
            (self.x, self.y, self.width, self.isFree) = (x, y, width, isFree)
            self.heading = heading
        }
    }

    public enum Action: Equatable {
        /// Move the two to these positions and play the meeting.
        case meet(Meeting, left: Int, leftX: Double, right: Int, rightX: Double)
        case visit(pet: Int, targetX: Double)
        case bump(left: Int, right: Int)
    }

    /// Seconds between greetings.
    public static let rest = 20.0
    /// Seconds after the rest before one pet goes looking for another.
    public static let patience = 10.0

    /// How often pets walking into each other actually collide.
    public static let bumpChance = 0.15

    /// Pairs already in contact, so each encounter gets only one roll.
    private var touching: Set<[Int]> = []
    private var bumpRequested = false
    private var waited = 0.0
    private var cooldown = 0.0

    private var requested: Meeting?
    private var last: Meeting?
    private let random: () -> Double

    public init(random: @escaping () -> Double = { Double.random(in: 0..<1) }) {
        self.random = random
    }

    /// Lets the next step start a visit at once.
    public mutating func callTogether(_ meeting: Meeting? = nil) {
        requested = meeting
        cooldown = 0
        waited = Self.patience
    }

    /// Sends one pet over and makes them collide.
    public mutating func forceBump() {
        callTogether()
        bumpRequested = true
    }

    private mutating func collision(_ peers: [Peer]) -> Action? {
        let free = peers.indices.filter { peers[$0].isFree }.sorted { peers[$0].x < peers[$1].x }
        var nowTouching: Set<[Int]> = []
        var hit: Action?
        for (a, b) in zip(free, free.dropFirst()) {
            let left = peers[a], right = peers[b]
            guard abs(left.y - right.y) < 2, right.x - left.x <= max(left.width, right.width) else { continue }
            nowTouching.insert([a, b])
            let closing = left.heading - right.heading > 0
            if hit == nil && (bumpRequested || closing && !touching.contains([a, b]) && random() < Self.bumpChance) {
                hit = .bump(left: a, right: b)
            }
        }
        touching = nowTouching
        return hit
    }

    public mutating func step(dt: Double, peers: [Peer]) -> Action? {
        if let hit = collision(peers) {
            (bumpRequested, cooldown, waited) = (false, Self.rest, 0)
            return hit
        }
        if cooldown > 0 {
            cooldown -= dt
            return nil
        }
        let free = peers.indices.filter { peers[$0].isFree }.sorted { peers[$0].x < peers[$1].x }
        guard free.count >= 2 else { return nil }

        for (a, b) in zip(free, free.dropFirst()) {
            let left = peers[a], right = peers[b]
            let width = max(left.width, right.width)
            guard abs(left.y - right.y) < 2, right.x - left.x <= width else { continue }
            // Side by side, not on top of each other.
            let gap = max(right.x - left.x, width * 0.8)
            let middle = (left.x + right.x) / 2
            cooldown = Self.rest
            waited = 0
            return .meet(next(), left: a, leftX: middle - gap / 2, right: b, rightX: middle + gap / 2)
        }

        waited += dt
        guard waited >= Self.patience else { return nil }
        waited = 0
        return .visit(pet: free[0], targetX: peers[free[1]].x)
    }

    /// The one asked for, else a random one that differs from last time.
    private mutating func next() -> Meeting {
        let choices = Meeting.allCases.filter { $0 != last }
        let meeting = requested ?? choices[min(Int(random() * Double(choices.count)), choices.count - 1)]
        requested = nil
        last = meeting
        return meeting
    }
}
