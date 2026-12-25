/// Turns a large picture into a 24x20 frame, or a whole multiple of it.
public enum Pixelator {
    private static let outline: UInt32 = 0x11111BFF
    /// How far (per channel) a pixel may be from the edge color and still count as background.
    private static let tolerance = 40
    /// Share of a cell the subject must cover to get a pixel.
    private static let coverage = 0.4

    private typealias RGB = (r: Int, g: Int, b: Int)

    /// nil if nothing but background is left.
    public static func pixelate(_ image: PixelCanvas, scale resolution: Int = 1) -> PixelCanvas? {
        // The subject fits this box; the rest is room for hops and the outline.
        let maxWidth = Sprite.width * resolution - 2, maxHeight = 17 * resolution
        // Like the built-in sprite, the last row is left for the outline.
        let bottomRow = Sprite.height * resolution - 2
        let width = image.width, height = image.height, pixels = image.pixels
        let subject = subjectMask(image)

        var minX = width, minY = height, maxX = -1, maxY = -1
        for i in pixels.indices where subject[i] {
            minX = min(minX, i % width); maxX = max(maxX, i % width)
            minY = min(minY, i / width); maxY = max(maxY, i / width)
        }
        guard maxX >= 0 else { return nil }

        let cropWidth = maxX - minX + 1, cropHeight = maxY - minY + 1
        let scale = min(1, Double(maxWidth) / Double(cropWidth), Double(maxHeight) / Double(cropHeight))
        let w = max(1, Int((Double(cropWidth) * scale).rounded()))
        let h = max(1, Int((Double(cropHeight) * scale).rounded()))

        // Area average over the subject pixels of each cell.
        var cells: [(share: Double, color: RGB)] = []
        for cy in 0..<h {
            for cx in 0..<w {
                let x0 = cx * cropWidth / w, x1 = max(x0 + 1, (cx + 1) * cropWidth / w)
                let y0 = cy * cropHeight / h, y1 = max(y0 + 1, (cy + 1) * cropHeight / h)
                var sum: RGB = (0, 0, 0), count = 0
                for y in y0..<y1 {
                    for x in x0..<x1 {
                        let i = (minY + y) * width + minX + x
                        guard subject[i] else { continue }
                        let c = rgb(pixels[i])
                        sum = (sum.r + c.r, sum.g + c.g, sum.b + c.b)
                        count += 1
                    }
                }
                let n = max(count, 1)
                cells.append((Double(count) / Double((x1 - x0) * (y1 - y0)),
                              (sum.r / n, sum.g / n, sum.b / n)))
            }
        }
        // A very thin subject may cover no cell well; keep its best cells rather than nothing.
        let threshold = min(coverage, cells.map(\.share).max() ?? 0)
        let filled = cells.indices.filter { cells[$0].share >= threshold }
        let colors = limitPalette(filled.map { cells[$0].color }, to: 8 * resolution)

        var out = PixelCanvas(width: Sprite.width * resolution, height: Sprite.height * resolution)
        let left = (out.width - w) / 2, top = bottomRow - h + 1
        for (cell, c) in zip(filled, colors) {
            out[left + cell % w, top + cell / w] = UInt32(c.r) << 24 | UInt32(c.g) << 16 | UInt32(c.b) << 8 | 0xFF
        }

        let body = out
        for y in 0..<out.height {
            for x in 0..<out.width where body[x, y] == 0 {
                let touches = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
                    .contains { body[$0.0, $0.1] != 0 }
                if touches { out[x, y] = outline }
            }
        }
        return out
    }

    private static func rgb(_ p: UInt32) -> RGB {
        (Int(p >> 24 & 0xFF), Int(p >> 16 & 0xFF), Int(p >> 8 & 0xFF))
    }

    /// True where the picture is not background. Background is what the edges reach: transparent
    /// pixels and pixels close to the most common edge color. Enclosed areas of that color stay.
    private static func subjectMask(_ image: PixelCanvas) -> [Bool] {
        let width = image.width, height = image.height, pixels = image.pixels
        guard width > 0, height > 0 else { return [] }
        var edges: [Int] = []
        for x in 0..<width { edges += [x, (height - 1) * width + x] }
        for y in 0..<height { edges += [y * width, y * width + width - 1] }

        // Coarse buckets, so slight noise in the background still counts as one color.
        var buckets: [UInt32: (count: Int, sample: UInt32)] = [:]
        for i in edges where pixels[i] & 0xFF >= 128 {
            let key = pixels[i] & 0xF0F0F000
            buckets[key, default: (0, pixels[i])].count += 1
        }
        let common = buckets.max { ($0.value.count, $0.key) < ($1.value.count, $1.key) }
        // With a mostly transparent border there is no background color to remove.
        let opaqueEdges = buckets.values.reduce(0) { $0 + $1.count }
        let back = opaqueEdges * 2 > edges.count ? common.map { rgb($0.value.sample) } : nil

        func isBackground(_ p: UInt32) -> Bool {
            if p & 0xFF < 128 { return true }
            guard let back else { return false }
            let c = rgb(p)
            return abs(c.r - back.r) <= tolerance && abs(c.g - back.g) <= tolerance
                && abs(c.b - back.b) <= tolerance
        }

        var subject = pixels.map { $0 & 0xFF >= 128 }
        var visited = [Bool](repeating: false, count: pixels.count)
        var stack = edges
        while let i = stack.popLast() {
            guard !visited[i] else { continue }
            visited[i] = true
            guard isBackground(pixels[i]) else { continue }
            subject[i] = false
            if i % width > 0 { stack.append(i - 1) }
            if i % width < width - 1 { stack.append(i + 1) }
            if i >= width { stack.append(i - width) }
            if i < pixels.count - width { stack.append(i + width) }
        }
        removeSpecks(&subject, width: width)
        return subject
    }

    /// Drops islands under 2% of the largest one, so a stray dot cannot widen the crop.
    private static func removeSpecks(_ subject: inout [Bool], width: Int) {
        var visited = [Bool](repeating: false, count: subject.count)
        var islands: [[Int]] = []
        for start in subject.indices where subject[start] && !visited[start] {
            visited[start] = true
            var island = [start], next = 0
            while next < island.count {
                let i = island[next]
                next += 1
                let x = i % width
                for j in [x > 0 ? i - 1 : -1, x < width - 1 ? i + 1 : -1, i - width, i + width]
                where subject.indices.contains(j) && subject[j] && !visited[j] {
                    visited[j] = true
                    island.append(j)
                }
            }
            islands.append(island)
        }
        let largest = islands.map(\.count).max() ?? 0
        for island in islands where island.count * 50 < largest {
            for i in island { subject[i] = false }
        }
    }

    /// At most `maxColors` colors (k-means). Seeding with the farthest color keeps small but
    /// distinct details such as eyes.
    private static func limitPalette(_ colors: [RGB], to maxColors: Int) -> [RGB] {
        func distance(_ a: RGB, _ b: RGB) -> Int {
            (a.r - b.r) * (a.r - b.r) + (a.g - b.g) * (a.g - b.g) + (a.b - b.b) * (a.b - b.b)
        }
        guard let first = colors.first else { return [] }
        var palette = [first]
        while palette.count < maxColors {
            let gaps = colors.map { c in palette.map { distance(c, $0) }.min()! }
            // Colors this close look the same; do not spend a palette entry on them.
            guard let widest = gaps.indices.max(by: { gaps[$0] < gaps[$1] }), gaps[widest] > 1200 else { break }
            palette.append(colors[widest])
        }
        func nearest(_ c: RGB) -> Int {
            palette.indices.min { distance(c, palette[$0]) < distance(c, palette[$1]) }!
        }
        for _ in 0..<5 {
            var sums = [(r: Int, g: Int, b: Int, n: Int)](repeating: (0, 0, 0, 0), count: palette.count)
            for c in colors {
                let k = nearest(c)
                sums[k] = (sums[k].r + c.r, sums[k].g + c.g, sums[k].b + c.b, sums[k].n + 1)
            }
            for (k, s) in sums.enumerated() where s.n > 0 { palette[k] = (s.r / s.n, s.g / s.n, s.b / s.n) }
        }
        return colors.map { palette[nearest($0)] }
    }
}
