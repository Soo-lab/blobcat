import Foundation

/// Short animations drawn on top of whatever art the pet uses, so custom art gets them too.
public enum Effect: Equatable, CaseIterable {
    case spawn, farewell, lonely, dizzy, bump

    public var duration: Double {
        switch self {
        case .spawn: return 0.9
        case .farewell: return 2.5
        case .lonely: return 8
        case .dizzy: return 3
        case .bump: return 0.4
        }
    }

    /// `time` is seconds since the effect began.
    public func apply(to frame: PixelCanvas, time: Double) -> PixelCanvas {
        let progress = min(max(time / duration, 0), 1)
        let unit = max(1, frame.height / Sprite.height)
        guard let box = Box(frame) else { return frame }
        var out = frame
        /// Only fills empty pixels unless `over`.
        func dot(_ x: Int, _ y: Int, _ color: UInt32, over: Bool = false) {
            for dy in 0..<unit {
                for dx in 0..<unit where over || out[x + dx, y + dy] == 0 { out[x + dx, y + dy] = color }
            }
        }
        func star(_ x: Int, _ y: Int, _ color: UInt32) {
            for (dx, dy) in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)] { dot(x + dx * unit, y + dy * unit, color) }
        }

        switch self {
        case .spawn:
            // Grows from the feet with a little overshoot.
            let size = max(0.08, progress < 0.7 ? progress / 0.7 * 1.15 : 1.15 - (progress - 0.7) / 2)
            out = PixelCanvas(width: frame.width, height: frame.height)
            for y in 0..<frame.height {
                for x in 0..<frame.width {
                    let sx = box.midX + Int((Double(x - box.midX) / size).rounded())
                    let sy = box.bottom + Int((Double(y - box.bottom) / size).rounded())
                    if frame.contains(sx, sy) { out[x, y] = frame[sx, sy] }
                }
            }
            if progress < 0.85 {
                for i in 0..<6 {
                    let angle = Double(i) / 6 * 2 * .pi + progress * 2
                    let reach = (0.2 + progress) * Double(frame.width) / 2.4
                    star(box.midX + Int(cos(angle) * reach),
                         frame.height / 2 + Int(sin(angle) * reach * 0.7), 0xF9E2AFFF)
                }
            }
        case .farewell:
            // Turns pale and see-through, gets a halo, then fades out.
            let ghost = min(1, progress / 0.35)
            let fade = progress < 0.5 ? 1 : 1 - (progress - 0.5) / 0.5
            func faded(_ p: UInt32) -> UInt32 {
                guard p != 0 else { return 0 }
                func mix(_ shift: UInt32, _ target: Double) -> UInt32 {
                    UInt32(Double(p >> shift & 0xFF) * (1 - ghost * 0.8) + target * ghost * 0.8)
                }
                let alpha = UInt32(Double(p & 0xFF) * fade)
                return alpha == 0 ? 0 : mix(24, 205) << 24 | mix(16, 214) << 16 | mix(8, 244) << 8 | alpha
            }
            let halo = max(0, box.top - 3 * unit)
            for dx in -3...3 {
                dot(box.midX + dx * unit, halo + (abs(dx) == 3 ? unit : 0), 0xF9E2AFFF)
                if abs(dx) < 3 { dot(box.midX + dx * unit, halo + 2 * unit, 0xF9E2AFFF) }
            }
            out = PixelCanvas(width: out.width, height: out.height, pixels: out.pixels.map(faded))
        case .lonely:
            // Two tears that keep falling from about eye height.
            let eyes = box.top + (box.bottom - box.top) * 2 / 5
            for (i, x) in [box.midX - 4 * unit, box.midX + 3 * unit].enumerated() {
                let drop = Int(time * 6 + Double(i) * 2.5) % 5
                dot(x, eyes + drop * unit, 0x89B4FAFF, over: true)
                dot(x, eyes + (drop + 1) * unit, 0x89DCEBFF, over: true)
            }
        case .bump:
            // A burst of spikes on the side that hit.
            var right = box.midX
            for y in 0..<frame.height {
                for x in box.midX..<frame.width where frame[x, y] != 0 { right = max(right, x) }
            }
            let cx = min(right, frame.width - 3 * unit), cy = (box.top + box.bottom) / 2
            let reach = 2 + Int(progress * 4)
            for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)] {
                for step in max(1, reach - 2)...reach {
                    dot(cx + dx * step * unit, cy + dy * step * unit,
                        step == reach ? 0xF9E2AFFF : 0xCDD6F4FF, over: true)
                }
            }
        case .dizzy:
            for i in 0..<3 {
                let angle = time * 5 + Double(i) * 2 * .pi / 3
                star(box.midX + Int(cos(angle) * 7 * Double(unit)),
                     max(unit, box.top - unit) + Int(sin(angle) * 2 * Double(unit)), 0xF9E2AFFF)
            }
        }
        return out
    }

    private struct Box {
        let top: Int, bottom: Int, midX: Int

        init?(_ canvas: PixelCanvas) {
            var left = canvas.width, right = -1, top = canvas.height, bottom = -1
            for y in 0..<canvas.height {
                for x in 0..<canvas.width where canvas[x, y] != 0 {
                    left = min(left, x); right = max(right, x); top = min(top, y); bottom = max(bottom, y)
                }
            }
            guard right >= 0 else { return nil }
            (self.top, self.bottom, midX) = (top, bottom, (left + right) / 2)
        }
    }
}

/// The treat pets race for.
public enum Snack {
    public static let cookie: PixelCanvas = {
        let rows = ["...oooo...", ".oobbbboo.", ".obcbbbbo.", "obbbbbcbbo",
                    "obbcbbbbbo", "obbbbbbcbo", ".obbcbbbo.", ".oobbbboo.", "...oooo..."]
        let inks: [Character: UInt32] = ["o": 0x11111BFF, "b": 0xFAB387FF, "c": 0x6C3F2AFF]
        return PixelCanvas(width: 10, height: rows.count,
                           pixels: rows.joined().map { inks[$0] ?? 0 })
    }()
}
