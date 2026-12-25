/// Spots the mouse being wiggled from side to side.
public struct ShakeDetector {
    private static let swing = 8.0          // points a swing must cover to count
    private static let window = 1.2         // seconds in which the turns must happen
    private static let turnsNeeded = 4

    private var last: (x: Double, time: Double)?
    private var direction = 0.0
    private var travelled = 0.0
    private var turns: [Double] = []

    public init() {}

    /// Feed mouse positions; true once per completed shake.
    public mutating func add(x: Double, time: Double) -> Bool {
        defer { last = (x, time) }
        guard let last, time - last.time < 0.4 else {
            (direction, travelled, turns) = (0, 0, [])
            return false
        }
        let dx = x - last.x
        guard dx != 0 else { return false }
        if dx * direction < 0 {
            if travelled >= Self.swing { turns.append(time) }
            travelled = 0
        }
        direction = dx
        travelled += abs(dx)
        turns.removeAll { time - $0 > Self.window }
        guard turns.count >= Self.turnsNeeded else { return false }
        turns = []
        return true
    }
}
