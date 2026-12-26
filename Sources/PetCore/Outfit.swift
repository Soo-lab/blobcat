import Foundation

/// Something the pet wears on holidays and weekends, drawn on top of any art.
public enum Outfit: String, CaseIterable {
    case newYear, lunarNewYear, valentines, stPatricks, aprilFools, easter, eid, earthDay
    case cincoDeMayo, pride, independenceDay, halloween, diwali, thanksgiving, hanukkah
    case christmas, weekend

    public var title: String {
        switch self {
        case .newYear: return "New Year"
        case .lunarNewYear: return "Lunar New Year"
        case .valentines: return "Valentine's Day"
        case .stPatricks: return "St Patrick's Day"
        case .aprilFools: return "April Fools"
        case .easter: return "Easter"
        case .eid: return "Eid al-Fitr"
        case .earthDay: return "Earth Day"
        case .cincoDeMayo: return "Cinco de Mayo"
        case .pride: return "Pride Month"
        case .independenceDay: return "Fourth of July"
        case .halloween: return "Halloween"
        case .diwali: return "Diwali"
        case .thanksgiving: return "Thanksgiving"
        case .hanukkah: return "Hanukkah"
        case .christmas: return "Christmas"
        case .weekend: return "Weekend"
        }
    }

    /// Diwali follows the Hindu lunar calendar, which Foundation lacks.
    private static let diwaliDates = [(2026, 11, 8), (2027, 10, 29), (2028, 10, 17), (2029, 11, 5), (2030, 10, 26)]

    /// What to wear on `date`; nil on an ordinary day. A holiday beats the weekend.
    public static func on(_ date: Date, timeZone: TimeZone = .current) -> Outfit? {
        func calendar(_ identifier: Calendar.Identifier) -> Calendar {
            var calendar = Calendar(identifier: identifier)
            calendar.timeZone = timeZone
            return calendar
        }
        let gregorian = calendar(.gregorian)
        let c = gregorian.dateComponents([.year, .month, .day, .weekday], from: date)
        let (year, month, day, weekday) = (c.year!, c.month!, c.day!, c.weekday!)

        switch (month, day) {
        case (12, 31), (1, 1): return .newYear
        case (2, 14): return .valentines
        case (3, 17): return .stPatricks
        case (4, 1): return .aprilFools
        case (4, 22): return .earthDay
        case (5, 5): return .cincoDeMayo
        case (7, 4): return .independenceDay
        case (10, 25...31): return .halloween
        case (12, 18...26): return .christmas
        default: break
        }
        if month == 11 && weekday == 5 && (22...28).contains(day) { return .thanksgiving }
        if diwaliDates.contains(where: { $0 == (year, month, day) }) { return .diwali }

        // Good Friday through Easter Monday.
        let easter = easterSunday(year)
        if let sunday = gregorian.date(from: DateComponents(year: year, month: easter.month, day: easter.day, hour: 12)),
           let today = gregorian.date(from: DateComponents(year: year, month: month, day: day, hour: 12)),
           let offset = gregorian.dateComponents([.day], from: sunday, to: today).day,
           (-2...1).contains(offset) {
            return .easter
        }
        let chinese = calendar(.chinese).dateComponents([.month, .day], from: date)
        if chinese.month == 1 && chinese.day! <= 3 { return .lunarNewYear }
        let islamic = calendar(.islamicUmmAlQura).dateComponents([.month, .day], from: date)
        if islamic.month == 10 && islamic.day! <= 3 { return .eid }
        let hebrew = calendar(.hebrew)
        for back in 0..<8 {
            guard let start = gregorian.date(byAdding: .day, value: -back, to: date) else { continue }
            let h = hebrew.dateComponents([.month, .day], from: start)
            if h.month == 3 && h.day == 25 { return .hanukkah }     // 25 Kislev
        }
        if month == 6 { return .pride }
        return weekday == 1 || weekday == 7 ? .weekend : nil
    }

    /// Anonymous Gregorian computus.
    static func easterSunday(_ year: Int) -> (month: Int, day: Int) {
        let a = year % 19, b = year / 100, c = year % 100
        let h = (19 * a + b - b / 4 - (b - (b + 8) / 25 + 1) / 3 + 15) % 30
        let l = (32 + 2 * (b % 4) + 2 * (c / 4) - h - c % 4) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let n = h + l - 7 * m + 114
        return (n / 31, n % 31 + 1)
    }

    private static let colors: [Character: UInt32] = [
        "r": 0xF38BA8FF, "R": 0xD20F39FF, "g": 0xA6E3A1FF, "b": 0x89B4FAFF, "y": 0xF9E2AFFF, "o": 0xFAB387FF,
        "p": 0xCBA6F7FF, "w": 0xFFFFFFFF, "k": 0x11111BFF, "n": 0x8B5E3CFF,
    ]

    /// Drawn for a 24x20 pet; "." is see-through.
    var art: [String] {
        switch self {
        case .newYear: return ["...y...", "...p...", "..pyp..", "..bbb..", ".pypyp.", ".bbbbb."]
        case .lunarNewYear: return ["....y....", "...rrr...", "..ryyyr..", ".rrrrrrr.", "yyyyyyyyy"]
        case .valentines: return [".rr.rr.....rr.rr.", "rrrrrrr...rrrrrrr", ".rrrrr.....rrrrr.", "..rrr.......rrr..", "...r.........r...", "....k.......k....", "....kkkkkkkkk...."]
        case .stPatricks: return ["..ggggg..", "..ggggg..", "..ggggg..", "..kkykk..", "ggggggggg"]
        case .aprilFools: return ["rrrr.bbbb", ".rr.y.bb.", "...ryg...", "..rrygg..", ".rrryggg.", "bbbbbbbbb"]
        case .easter: return [".ww...ww.", ".wr...rw.", ".wr...rw.", ".wr...rw.", ".ww...ww.", "..wwwww.."]
        case .eid: return ["....yyyy.....", "..yyyy.......", ".yyyy.....y..", ".yyy.....yyy.", ".yyyy.....y..", "..yyyy.......", "....yyyy....."]
        case .earthDay: return [".gg.....gg.", "gggg.r.gggg", "ggggryrgggg", ".gggwrwggg.", "...ggggg...", "....nnn...."]
        case .cincoDeMayo: return ["....yyy....", "....yyy....", "....rgr....", "yyyyyyyyyyy", ".y.......y."]
        case .pride: return ["rrrrrrrrr", "ooooooooo", "yyyyyyyyy", "ggggggggg", "bbbbbbbbb", "ppppppppp"]
        case .independenceDay: return [".bbbbb.", ".bwbwb.", ".rwrwr.", ".rwrwr.", "bbbbbbb"]
        case .halloween: return [".....k.....", "....kk.....", "....kkk....", "...kkkkk...", "...ooooo...", "kkkkkkkkkkk"]
        case .diwali: return ["....y....", "...yoy...", "..yooooy.", "...ooo...", "rrrrrrrrr", ".ryryryr.", "..nnnnn.."]
        case .thanksgiving: return ["..kkkkk..", "..kkkkk..", "..kkkkk..", "..nyyyn..", "kkkkkkkkk"]
        case .hanukkah: return ["y.y.y.y.y", "w.w.w.w.w", "b.b.b.b.b", "bbbbbbbbb", "....b....", "..bbbbb.."]
        case .christmas: return [".......ww", ".....RRww", "...RRRRR.", "..RRRRRR.", ".RRRRRRR.", "wwwwwwwww"]
        case .weekend: return ["kkkkkkkkkkk", "kwkkk.kwkkk", ".kkk...kkk."]
        }
    }

    /// Two rows of a repeating pattern round the neck: scarf, garland, beads.
    private var band: (String, String) {
        switch self {
        case .newYear: return ("yp", "py")
        case .lunarNewYear: return ("r", "yr")
        case .valentines: return ("rw", "r")
        case .stPatricks: return ("g", "gw")
        case .aprilFools: return ("rybg", "bgry")
        case .easter: return ("pygb", "w")
        case .eid: return ("g", "yg")
        case .earthDay: return ("gb", "bg")
        case .cincoDeMayo: return ("grw", "wgr")
        case .pride: return ("roygbp", "oygbpr")
        case .independenceDay: return ("rw", "b")
        case .halloween: return ("ok", "ko")
        case .diwali: return ("oy", "yr")
        case .thanksgiving: return ("w", "wwk")
        case .hanukkah: return ("bw", "wb")
        case .christmas: return ("RRgg", "ggRR")
        case .weekend: return ("b", "b")
        }
    }

    /// Small shapes floating around the pet, and their colors.
    private var sparkle: (shape: [String], colors: String) {
        let confetti = ["#.", ".#"], star = [".#.", "###", ".#."], heart = ["#.#", "###", ".#."]
        switch self {
        case .newYear, .aprilFools, .pride: return (confetti, "rygb")
        case .lunarNewYear: return (["###", "###", ".y."], "r")
        case .valentines: return (heart, "rp")
        case .stPatricks: return ([".#.", "###", ".#.", "#.."], "g")
        case .easter: return ([".#.", "###", "###", ".#."], "pyb")
        case .eid: return (star, "y")
        case .earthDay: return (["##.", "###", ".##"], "g")
        case .cincoDeMayo: return (confetti, "gwr")
        case .independenceDay: return (star, "rwb")
        case .halloween: return (["#...#", "#####", ".#.#."], "kp")
        case .diwali: return ([".y.", "###", ".n."], "or")
        case .thanksgiving: return (["##.", "###", ".#n"], "on")
        case .hanukkah: return (star, "by")
        case .christmas: return ([".y.", "###", "###", ".#."], "Rg")     // baubles, not snowflakes
        case .weekend: return (["..##", "..#.", "###.", "###."], "by")
        }
    }

    /// Which pixels belong to the largest connected shape.
    private static func body(of frame: PixelCanvas) -> [Bool] {
        let width = frame.width
        var seen = [Bool](repeating: false, count: frame.pixels.count)
        var largest: [Int] = []
        for start in frame.pixels.indices where !seen[start] && frame.pixels[start] != 0 {
            var shape = [start]
            seen[start] = true
            var next = 0
            while next < shape.count {
                let i = shape[next]
                next += 1
                let x = i % width
                for j in [x > 0 ? i - 1 : -1, x < width - 1 ? i + 1 : -1, i - width, i + width]
                where frame.pixels.indices.contains(j) && !seen[j] && frame.pixels[j] != 0 {
                    seen[j] = true
                    shape.append(j)
                }
            }
            if shape.count > largest.count { largest = shape }
        }
        var mask = [Bool](repeating: false, count: frame.pixels.count)
        largest.forEach { mask[$0] = true }
        return mask
    }

    /// The frame with the outfit on: hats on top of the head, sunglasses over the eyes.
    public func dress(_ frame: PixelCanvas) -> PixelCanvas {
        let unit = max(1, frame.height / Sprite.height)
        // Measure the body alone, so z's and sparkles are not taken for the head.
        let body = Self.body(of: frame)
        let rows = (0..<frame.height).filter { y in
            (0..<frame.width).filter { body[y * frame.width + $0] }.count >= 4 * unit
        }
        guard let top = rows.first, let bottom = rows.last else { return frame }
        var sum = 0, count = 0
        for y in top...min(bottom, top + (bottom - top) / 3) {
            for x in 0..<frame.width where body[y * frame.width + x] {
                sum += x
                count += 1
            }
        }
        let lines = art.map(Array.init)
        let width = lines[0].count * unit, height = lines.count * unit
        let left = sum / max(count, 1) - width / 2
        let y0 = self == .weekend
            ? top + (bottom - top) / 2 - height / 2
            : max(0, top + 2 * unit - height)          // stays on screen when there is no headroom
        var out = frame
        /// Only fills empty pixels, so nothing covers the face.
        func scatter(_ x: Int, _ y: Int, _ color: Character) {
            // Skipped altogether where something is already there, such as a z or a cloud.
            let w = sparkle.shape[0].count * unit, h = sparkle.shape.count * unit
            guard (y..<y + h).allSatisfy({ py in (x..<x + w).allSatisfy { frame[$0, py] == 0 } }) else { return }
            for (dy, row) in sparkle.shape.enumerated() {
                for (dx, mark) in row.enumerated() where mark != "." {
                    let ink = Self.colors[mark] ?? Self.colors[color]!
                    for py in 0..<unit {
                        for px in 0..<unit where out[x + dx * unit + px, y + dy * unit + py] == 0 {
                            out[x + dx * unit + px, y + dy * unit + py] = ink
                        }
                    }
                }
            }
        }
        // The neck band follows the body's outline, so it fits any art.
        let neck = top + (bottom - top) * 7 / 10
        for (row, pattern) in [band.0, band.1].enumerated() {
            let inks = pattern.map { Self.colors[$0]! }
            for y in neck + row * unit..<neck + (row + 1) * unit {
                for x in 0..<frame.width where frame[x, y] != 0 { out[x, y] = inks[x / unit % inks.count] }
            }
        }
        for y in 0..<height {
            for x in 0..<width {
                if let color = Self.colors[lines[y / unit][x / unit]] { out[left + x, y0 + y] = color }
            }
        }
        let spots = [(1, 2), (19, 1), (0, 10), (21, 9), (2, 16), (20, 15)]
        let inks = Array(sparkle.colors)
        for (i, spot) in spots.enumerated() {
            scatter(spot.0 * frame.width / Sprite.width, spot.1 * unit, inks[i % inks.count])
        }
        return out
    }
}
