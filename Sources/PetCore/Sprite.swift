import Foundation

/// Pixel art for the blob-cat, generated in code. Row 0 is the top.
public struct Sprite: Equatable {
    public static let width = 24
    public static let height = 20

    /// Catppuccin Mocha colors, 0xRRGGBB.
    public enum Ink: UInt32 {
        case outline = 0x11111B   // crust
        case heart = 0xF38BA8     // red
        case fur = 0xCBA6F7       // mauve
        case shade = 0xB4BEFE     // lavender
        case belly = 0xF5E0DC     // rosewater
        case eye = 0x1E1E2E       // base
        case blush = 0xF5C2E7     // pink
        case glint = 0xCDD6F4     // text
        case water = 0x89DCEB     // sky
        case spark = 0xF9E2AF     // yellow
        case cloud = 0x9399B2     // overlay2
        case snore = 0x89B4FA     // blue
    }

    public private(set) var pixels = [Ink?](repeating: nil, count: width * height)

    public subscript(x: Int, y: Int) -> Ink? {
        get {
            guard (0..<Self.width).contains(x), (0..<Self.height).contains(y) else { return nil }
            return pixels[y * Self.width + x]
        }
        set {
            guard (0..<Self.width).contains(x), (0..<Self.height).contains(y) else { return }
            pixels[y * Self.width + x] = newValue
        }
    }

    public func mirrored() -> Sprite {
        var out = Sprite()
        for y in 0..<Self.height {
            for x in 0..<Self.width { out[x, y] = self[Self.width - 1 - x, y] }
        }
        return out
    }

    /// Number of distinct animation frames per second for a state.
    public static func framesPerSecond(_ state: PetState) -> Double {
        switch state {
        case .walk: return 8
        case .dragged, .happy, .greet, .celebrate: return 6
        case .worried: return 4
        case .idle, .sleep, .sulk: return 2
        case .falling, .landing: return 1
        }
    }

    /// Frames in one full loop of the built-in animation.
    public static func frameCount(_ state: PetState) -> Int {
        switch state {
        case .idle: return 20
        case .sleep: return 6
        case .walk, .worried, .celebrate, .sulk: return 4
        case .dragged, .falling, .happy, .greet: return 2
        case .landing: return 1
        }
    }

    /// The sprite for a state at a given frame counter, drawn facing right.
    public static func make(_ state: PetState, frame counter: Int) -> Sprite {
        let frame = counter % frameCount(state)
        var halfWidth = 8.5, halfHeight = 6.5, lift = 0
        var feet = [(x: 6, dy: 0), (x: 15, dy: 0)]
        var tail = Tail.up

        switch state {
        case .idle:
            if frame % 4 >= 2 { halfHeight = 6.0; halfWidth = 9 }      // breathing
            if frame / 5 % 2 == 1 { tail = .down }
        case .walk:
            lift = frame % 2                                              // bob
            feet = [(x: 6, dy: frame == 1 ? 1 : 0), (x: 15, dy: frame == 3 ? 1 : 0)]
            if frame >= 2 { tail = .down }
        case .dragged, .falling:
            halfWidth = 7.5; halfHeight = 7.5; lift = 1                     // stretched
            feet = [(x: 7, dy: -(frame % 2)), (x: 14, dy: (frame % 2) - 1)]
            tail = .down
        case .landing:
            halfWidth = 10; halfHeight = 4.5                              // squashed
            feet = [(x: 4, dy: 0), (x: 17, dy: 0)]
        case .sleep:
            halfWidth = 9.5; halfHeight = frame < 3 ? 4.5 : 5              // slow breathing
            feet = []
            tail = .curled
        case .worried:
            halfWidth = 8; halfHeight = 6
            tail = .down
        case .celebrate:
            lift = [0, 1, 2, 1][frame]                                    // jump
        case .sulk:
            halfWidth = 9.5; halfHeight = 5.5                             // slumped
            tail = .flat
        case .happy:
            lift = frame * 2                                              // hop
        case .greet:
            lift = frame % 2                                              // little bounce
        }

        var s = Sprite()
        let cx = 11.5
        let bottom = Double(height - 2 - lift)
        let cy = bottom - halfHeight
        let top = Int((cy - halfHeight).rounded())

        // Tail, behind the body, on the left since the cat faces right.
        let tailX = Int(cx - halfWidth)
        let tailBase = Int(cy) + 2
        let tailShape: [(Int, Int)]
        switch tail {
        case .up: tailShape = [(0, 0), (-1, 0), (-2, -1), (-2, -2), (-2, -3), (-1, -4)]
        case .down: tailShape = [(0, 1), (-1, 1), (-2, 1), (-3, 0), (-3, -1)]
        case .flat: tailShape = [(0, 2), (0, 3), (-1, 3)]
        case .curled: tailShape = []
        }
        for (dx, dy) in tailShape { s[tailX + dx, tailBase + dy] = .shade }

        // Body: a slightly flattened-bottom blob.
        for y in 0..<height {
            for x in 0..<width {
                let nx = (Double(x) - cx) / halfWidth
                let ny = (Double(y) + 0.5 - cy) / halfHeight
                let power = ny > 0 ? 3.0 : 2.0
                if abs(nx * nx) + abs(pow(ny, power)) <= 1 {
                    s[x, y] = ny > 0.55 ? .shade : .fur
                }
            }
        }

        // Ears: pricked, or drooping out to the sides when asleep or sulking.
        if state == .sleep || state == .sulk {
            for (dy, xs) in [(-1, 4...5), (0, 4...7), (1, 4...7)] {
                for x in xs {
                    s[x, top + dy] = .fur
                    s[width - 1 - x, top + dy] = .fur
                }
            }
            s[5, top] = .blush
            s[18, top] = .blush
        } else {
            let first = state == .worried ? 1 : 0                          // a bit flattened
            for row in first..<4 {
                for i in 0...row {
                    s[6 + i - row / 2, top - 2 + row] = .fur
                    s[17 - i + row / 2, top - 2 + row] = .fur
                }
            }
            s[6, top] = .blush
            s[17, top] = .blush
        }

        // Belly.
        for x in 9...15 {
            for y in Int(cy) + 2...Int(bottom) - 1 where s[x, y] != nil {
                if (x != 9 && x != 15) || y > Int(cy) + 2 { s[x, y] = .belly }
            }
        }

        for foot in feet {
            for i in 0..<3 { s[foot.x + i, Int(bottom) - foot.dy] = .belly }
        }

        if state == .celebrate {                                          // paws up
            for x in [2, 3, 20, 21] {
                s[x, Int(cy) - 1] = .belly
                s[x, Int(cy)] = .fur
            }
        }

        outline(&s)

        if tail == .curled {                        // wrapped round the front
            for x in 2...12 {
                s[x, Int(bottom) - 1] = .outline
                s[x, Int(bottom)] = .shade
                s[x, Int(bottom) + 1] = .outline
            }
            s[1, Int(bottom)] = .outline
            s[13, Int(bottom)] = .outline
        }

        // Face, shifted right to show which way it looks.
        let eyeY = Int(cy) - 1
        let blinking = state == .idle && frame % 10 == 9
        for ex in [10, 16] {
            switch state {
            case .happy, .celebrate, .greet:               // ^ ^
                s[ex - 1, eyeY + 1] = .eye
                s[ex, eyeY] = .eye
                s[ex + 1, eyeY + 1] = .eye
            case .sleep:                                   // closed, curved down
                s[ex - 1, eyeY] = .eye
                s[ex, eyeY + 1] = .eye
                s[ex + 1, eyeY] = .eye
            case .sulk:                                    // heavy lids
                for dx in -1...1 { s[ex + dx, eyeY] = .outline }
                s[ex, eyeY + 1] = .eye
            default:
                if blinking || state == .landing {
                    s[ex, eyeY + 1] = .eye
                    s[ex + 1, eyeY + 1] = .eye
                } else {
                    s[ex, eyeY] = .glint
                    s[ex + 1, eyeY] = .eye
                    s[ex, eyeY + 1] = .eye
                    s[ex + 1, eyeY + 1] = .eye
                }
            }
        }
        switch state {
        case .worried:                                     // raised brows, wobbly mouth
            for (x, dy) in [(9, -2), (10, -2), (11, -3), (16, -3), (17, -2), (18, -2), (12, 3), (13, 2), (14, 3), (15, 2)] {
                s[x, eyeY + dy] = .eye
            }
        case .sulk:                                        // frown
            for (x, dy) in [(12, 3), (13, 2), (14, 2), (15, 3)] { s[x, eyeY + dy] = .eye }
        case .celebrate:                                   // open grin
            for x in 12...14 { s[x, eyeY + 2] = .eye }
            s[13, eyeY + 3] = .blush
        default:
            s[13, eyeY + 2] = .eye
            if state == .dragged || state == .falling { s[13, eyeY + 3] = .eye }   // "o" mouth
        }
        s[8, eyeY + 2] = .blush
        s[18, eyeY + 2] = .blush

        // Extras around the cat.
        switch state {
        case .sleep:                                       // z's drifting up, no outline
            let rise = frame % 3
            z(&s, x: 19, y: 4 - rise, size: 4)
            if frame >= 3 { z(&s, x: 14, y: 5 - rise, size: 3) }
            return s
        case .worried:                                     // sweat drop sliding down
            let y = top - 2 + frame
            s[21, y] = .water
            s[21, y + 1] = .water
            s[22, y + 1] = .water
        case .celebrate:                                   // twinkling sparkles
            for (x, y) in frame % 2 == 0 ? [(2, 3), (21, 6)] : [(3, 7), (21, 2)] {
                for (dx, dy) in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)] { s[x + dx, y + dy] = .spark }
            }
        case .sulk:                                        // personal rain cloud
            for (y, xs) in [(0, 10...13), (1, 8...15), (2, 7...16)] {
                for x in xs { s[x, y] = .cloud }
            }
            for (i, x) in [8, 11, 14].enumerated() { s[x, 4 + (frame + i) % 2] = .water }
        case .greet:                                       // a heart over the head
            let y = frame / 2
            for (dy, row) in [".#.#.", "#####", ".###.", "..#.."].enumerated() {
                for (dx, mark) in row.enumerated() where mark == "#" { s[18 + dx, y + dy] = .heart }
            }
        default:
            return s
        }
        outline(&s)

        if state == .worried && frame % 2 == 1 {           // tremble
            var shaken = Sprite()
            for y in 0..<height {
                for x in 0..<width { shaken[x, y] = s[x - 1, y] }
            }
            return shaken
        }
        return s
    }

    private enum Tail { case up, down, flat, curled }

    private static func z(_ s: inout Sprite, x: Int, y: Int, size: Int) {
        for i in 0..<size {
            s[x + i, y] = .snore
            s[x + size - 1 - i, y + i] = .snore
            s[x + i, y + size - 1] = .snore
        }
    }

    private static func outline(_ s: inout Sprite) {
        let source = s
        for y in 0..<height {
            for x in 0..<width where source[x, y] == nil {
                let touches = [(1, 0), (-1, 0), (0, 1), (0, -1)].contains {
                    let ink = source[x + $0.0, y + $0.1]
                    return ink != nil && ink != .outline
                }
                if touches { s[x, y] = .outline }
            }
        }
    }
}
