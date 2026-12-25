/// Window tops that pets can stand on. Coordinates have y pointing up.
public enum Platforms {
    public struct Window: Equatable {
        public let id: UInt32
        public let x, y, width, height: Double

        public init(id: UInt32, x: Double, y: Double, width: Double, height: Double) {
            (self.id, self.x, self.y, self.width, self.height) = (id, x, y, width, height)
        }
    }

    public struct Platform: Equatable {
        public let id: UInt32
        public var minX, maxX, top: Double

        public init(id: UInt32, minX: Double, maxX: Double, top: Double) {
            (self.id, self.minX, self.maxX, self.top) = (id, minX, maxX, top)
        }
    }

    /// `windows` are ordered front to back. Parts of a top edge hidden by a window in
    /// front do not count, nor do edges without room above for the pet.
    /// Height of a browser's tab strip.
    public static let tabStrip = 40.0

    /// A window too tall to stand on gets a ledge inside it, just under its tabs.
    public static func visible(_ windows: [Window], floor: Double, ceiling: Double,
                               petWidth: Double, petHeight: Double, underTabs: Bool = true,
                               onTop: Bool = true) -> [Platform] {
        var out: [Platform] = []
        for (index, window) in windows.enumerated() {
            let top = window.y + window.height
            let fitsAbove = top + petHeight <= ceiling
            let ledge = fitsAbove ? top : top - tabStrip - petHeight
            guard fitsAbove ? onTop : underTabs, ledge > floor + 20 else { continue }
            var pieces = [(window.x, window.x + window.width)]
            for front in windows[..<index] where front.y < top && front.y + front.height >= top {
                pieces = pieces.flatMap { piece -> [(Double, Double)] in
                    [(piece.0, min(piece.1, front.x)), (max(piece.0, front.x + front.width), piece.1)]
                        .filter { $0.1 > $0.0 }
                }
            }
            out += pieces.filter { $0.1 - $0.0 >= petWidth }
                .map { Platform(id: window.id, minX: $0.0, maxX: $0.1, top: ledge) }
        }
        return out
    }

    /// The highest platform under `centerX` that is not above the feet.
    public static func below(_ platforms: [Platform], centerX: Double, feet: Double) -> Platform? {
        platforms.filter { $0.minX <= centerX && centerX <= $0.maxX && $0.top <= feet + 1 }
            .max { $0.top < $1.top }
    }
}
