/// Builds every state's frames from one drawing. Fixed rules, not a model: it moves,
/// squashes and stretches the whole drawing and adds small effects. It cannot know
/// where the eyes or legs are, so it never redraws them.
public enum AutoAnimator {
    /// Empty if `base` has nothing drawn on it.
    public static func frames(for state: PetState, from base: PixelCanvas) -> [PixelCanvas] {
        guard let art = Art(base) else { return [] }
        /// `w` and `h` change the size in pixels, `dx` and `dy` move it (up is positive),
        /// `lean` slides the top sideways. All are in 1x pixels.
        func pose(w: Int = 0, h: Int = 0, dx: Int = 0, dy: Int = 0, lean: Int = 0) -> PixelCanvas {
            art.pose(w: w, h: h, dx: dx, dy: dy, lean: lean)
        }
        switch state {
        case .idle:
            return [pose(), pose(), pose(w: 1, h: -1), pose(w: 1, h: -1)]
        case .walk:
            return [pose(lean: 1), pose(dy: 1), pose(lean: -1), pose(dy: 1)]
        case .sleep:
            return (0..<4).map { i in
                var frame = pose(w: 2 + i / 2, h: -5 - i / 2)
                art.stamp(Glyph.z, on: &frame, right: 0, top: 3 - i)
                return frame
            }
        case .greet:
            return [pose(), pose(dy: 1)].enumerated().map { i, pose in
                var frame = pose
                art.stamp(Glyph.heart, on: &frame, right: 0, top: i)
                return frame
            }
        case .happy:
            return [pose(w: 1, h: -2), pose(dy: 2)]
        case .worried:
            return [0, 1].flatMap { i in
                [-1, 1].map { dx in
                    var frame = pose(dx: dx)
                    art.stamp(Glyph.drop, on: &frame, right: 0, top: 2 + i)
                    return frame
                }
            }
        case .dragged:
            return [pose(w: -3, h: 2, lean: 1), pose(w: -3, h: 2, lean: -1)]
        case .falling:
            return [pose(w: -3, h: 2), pose(w: -2, h: 1)]
        case .landing:
            return [pose(w: 3, h: -4)]
        case .celebrate:
            return [pose(w: 1, h: -2), pose(dy: 2), pose(h: 1, dy: 3), pose(dy: 2)].enumerated().map { i, pose in
                var frame = pose
                art.stamp(Glyph.spark, on: &frame, left: 0, top: i % 2 * 3)
                art.stamp(Glyph.spark, on: &frame, right: 0, top: 3 - i % 2 * 3)
                return frame
            }
        case .sulk:
            return (0..<4).map { i in
                var frame = pose(w: 1, h: -4)
                art.stamp(Glyph.cloud, on: &frame, left: 8, top: 0)
                art.stamp(Glyph.rain, on: &frame, left: 8 + i % 2, top: 3)
                return frame
            }
        }
    }

    /// Small effect drawings; "#" is a pixel.
    private struct Glyph {
        let rows: [String]
        let color: UInt32

        static let heart = Glyph(rows: [".#.#.", "#####", ".###.", "..#.."], color: 0xF38BA8FF)
        static let z = Glyph(rows: ["####", "..#.", ".#..", "####"], color: 0x89B4FAFF)
        static let drop = Glyph(rows: [".#.", "###", "###", ".#."], color: 0x89DCEBFF)
        static let spark = Glyph(rows: [".#.", "###", ".#."], color: 0xF9E2AFFF)
        static let cloud = Glyph(rows: ["..####..", "########", ".######."], color: 0x7F849CFF)
        static let rain = Glyph(rows: ["#..#..#"], color: 0x89DCEBFF)
    }

    private struct Art {
        let base: PixelCanvas
        let left: Int, right: Int, top: Int, bottom: Int
        /// Larger canvases move proportionally more.
        let unit: Int

        init?(_ base: PixelCanvas) {
            var xs: [Int] = [], ys: [Int] = []
            for y in 0..<base.height {
                for x in 0..<base.width where base[x, y] != 0 {
                    xs.append(x)
                    ys.append(y)
                }
            }
            guard let l = xs.min(), let r = xs.max(), let t = ys.min(), let b = ys.max() else { return nil }
            self.base = base
            (left, right, top, bottom) = (l, r, t, b)
            unit = max(1, base.height / Sprite.height)
        }

        /// Resamples the drawing, keeping its feet in place and everything on the canvas.
        func pose(w: Int, h: Int, dx: Int, dy: Int, lean: Int) -> PixelCanvas {
            let oldWidth = right - left + 1, oldHeight = bottom - top + 1
            let width = min(base.width, max(1, oldWidth + w * unit))
            let height = min(bottom + 1, max(1, oldHeight + h * unit))
            let x0 = min(max(left - (width - oldWidth) / 2 + dx * unit, 0), base.width - width)
            let y0 = min(max(bottom - height + 1 - dy * unit, 0), base.height - height)
            var out = PixelCanvas(width: base.width, height: base.height)
            for y in 0..<height {
                let shift = y < height / 2 ? lean * unit : 0
                let slide = min(max(shift, -x0), base.width - width - x0)
                for x in 0..<width {
                    let ink = base[left + x * oldWidth / width, top + y * oldHeight / height]
                    if ink != 0 { out[x0 + x + slide, y0 + y] = ink }
                }
            }
            return out
        }

        /// Effects only fill empty pixels, so they never cover the drawing.
        func stamp(_ glyph: Glyph, on canvas: inout PixelCanvas,
                   left: Int? = nil, right: Int? = nil, top: Int) {
            let x0 = left.map { $0 * unit } ?? canvas.width - (glyph.rows[0].count + (right ?? 0)) * unit
            for (row, line) in glyph.rows.enumerated() {
                for (column, mark) in line.enumerated() where mark == "#" {
                    for sy in 0..<unit {
                        for sx in 0..<unit {
                            let x = x0 + column * unit + sx, y = (top + row) * unit + sy
                            if canvas[x, y] == 0 { canvas[x, y] = glyph.color }
                        }
                    }
                }
            }
        }
    }
}
