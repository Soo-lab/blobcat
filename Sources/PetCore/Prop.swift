/// A toy that obeys gravity: it can be dragged, thrown, kicked and carried by a window.
public struct Prop {
    public private(set) var x, y: Double
    public private(set) var velocityX = 0.0, velocityY = 0.0
    public private(set) var isHeld = false
    public var width: Double
    /// Share of the speed kept by a bounce; 0 lands dead.
    public let bounciness: Double
    /// How quickly sliding or rolling stops.
    public let friction: Double

    public init(x: Double, y: Double, width: Double, bounciness: Double, friction: Double) {
        (self.x, self.y, self.width) = (x, y, width)
        (self.bounciness, self.friction) = (bounciness, friction)
    }

    public var centerX: Double { x + width / 2 }

    public func isResting(on floor: Double) -> Bool {
        !isHeld && velocityX == 0 && velocityY == 0 && abs(y - floor) < 0.5
    }

    public mutating func tick(dt: Double, bounds: PetBounds) {
        guard !isHeld else { return }
        if y > bounds.floor + 0.5 || velocityY > 0 {
            velocityY -= PetModel.gravity * dt
            y += velocityY * dt
        }
        if y <= bounds.floor && velocityY <= 0 {
            let impact = -velocityY
            y = bounds.floor
            velocityY = impact > 120 ? impact * bounciness : 0
            if y == bounds.floor && velocityY == 0 {          // rolling
                velocityX *= max(0, 1 - friction * dt)
                if abs(velocityX) < 8 { velocityX = 0 }
            }
        }
        x += velocityX * dt
        let limit = max(bounds.minX, bounds.maxX - width)
        if x < bounds.minX || x > limit {
            x = min(max(x, bounds.minX), limit)
            velocityX = -velocityX * max(bounciness, 0.2)
        }
    }

    public mutating func grab() {
        isHeld = true
        (velocityX, velocityY) = (0, 0)
    }

    public mutating func drag(toX newX: Double, y newY: Double) {
        guard isHeld else { return }
        (x, y) = (newX, newY)
    }

    public mutating func release(velocityX vx: Double, velocityY vy: Double) {
        isHeld = false
        kick(velocityX: vx, velocityY: vy)
    }

    public mutating func kick(velocityX vx: Double, velocityY vy: Double) {
        velocityX = min(max(vx, -1500), 1500)
        velocityY = min(max(vy, -1500), 1500)
    }

    /// Moved along with whatever it rests on, or set onto a ledge it was dropped beside.
    public mutating func carry(dx: Double, dy: Double) {
        x += dx
        y += dy
    }
}

public enum ToyKind: String, CaseIterable {
    case ball, bed

    public var title: String { self == .ball ? "Ball" : "Pet Bed" }

    public var art: PixelCanvas {
        let rows: [String]
        switch self {
        case .ball:
            rows = ["...oooo...", ".oowwrroo.", ".owwwrrro.", "owwwwrrrro", "owwwwrrrro",
                    "obbbbyyyyo", "obbbbyyyyo", ".obbbyyyo.", ".oobbyyoo.", "...oooo..."]
        case .bed:
            rows = [".oooo......................oooo.", "ollllo....................ollllo",
                    "olmmmlooooooooooooooooooooolmmmlo", "olmmmlccccccccccccccccccccclmmmlo",
                    "olmmmlccccccccccccccccccccclmmmlo", "olmmmmllllllllllllllllllllllmmmmlo",
                    "ommmmmmmmmmmmmmmmmmmmmmmmmmmmmmo", ".oooooooooooooooooooooooooooooo."]
        }
        let inks: [Character: UInt32] = [
            "o": 0x11111BFF, "w": 0xCDD6F4FF, "r": 0xF38BA8FF, "b": 0x89B4FAFF, "y": 0xF9E2AFFF,
            "l": 0xB4BEFEFF, "m": 0xCBA6F7FF, "c": 0xF5E0DCFF,
        ]
        let width = rows.map(\.count).max()!
        return PixelCanvas(width: width, height: rows.count, pixels: rows.flatMap { row in
            (row + String(repeating: ".", count: width - row.count)).map { inks[$0] ?? 0 }
        })
    }
}
