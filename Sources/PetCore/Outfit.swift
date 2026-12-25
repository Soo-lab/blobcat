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
        "r": 0xF38BA8FF, "g": 0xA6E3A1FF, "b": 0x89B4FAFF, "y": 0xF9E2AFFF, "o": 0xFAB387FF,
        "p": 0xCBA6F7FF, "w": 0xFFFFFFFF, "k": 0x11111BFF, "n": 0x8B5E3CFF,
    ]

    /// Drawn for a 24x20 pet; "." is see-through.
    var art: [String] {
        switch self {
        case .newYear: return ["...y...", "...p...", "..pyp..", "..bbb..", ".pypyp.", ".bbbbb."]
        case .lunarNewYear: return ["....y....", "...rrr...", "..ryyyr..", ".rrrrrrr.", "yyyyyyyyy"]
        case .valentines: return ["rr.rr...rr.rr", "rrrrr...rrrrr", ".rrr.....rrr.", "..r.......r..", "...k.....k...", "...kkkkkkk..."]
        case .stPatricks: return ["..ggggg..", "..ggggg..", "..ggggg..", "..kkykk..", "ggggggggg"]
        case .aprilFools: return ["rrr.bbb", "...y...", "..rgb..", ".rrggb.", "rrgggbb"]
        case .easter: return [".ww...ww.", ".wr...rw.", ".wr...rw.", ".wr...rw.", ".ww...ww.", "..wwwww.."]
        case .eid: return ["...yyy...", "..yy.....", "..yy...y.", "..yy.....", "...yyy..."]
        case .earthDay: return ["gg...gg", "ggg.ggg", ".ggggg.", "...g...", "...n..."]
        case .cincoDeMayo: return ["....yyy....", "....yyy....", "....rgr....", "yyyyyyyyyyy", ".y.......y."]
        case .pride: return ["rrrrrrrrr", "ooooooooo", "yyyyyyyyy", "ggggggggg", "bbbbbbbbb", "ppppppppp"]
        case .independenceDay: return [".bbbbb.", ".bwbwb.", ".rwrwr.", ".rwrwr.", "bbbbbbb"]
        case .halloween: return [".....k.....", "....kk.....", "....kkk....", "...kkkkk...", "...ooooo...", "kkkkkkkkkkk"]
        case .diwali: return ["...y...", "..yoy..", "..ooo..", "rrrrrrr", ".nnnnn."]
        case .thanksgiving: return ["..kkkkk..", "..kkkkk..", "..kkkkk..", "..nyyyn..", "kkkkkkkkk"]
        case .hanukkah: return ["y.y.y.y.y", "w.w.w.w.w", "b.b.b.b.b", "bbbbbbbbb", "....b....", "..bbbbb.."]
        case .christmas: return [".......ww", ".....rrww", "...rrrrr.", "..rrrrrr.", ".rrrrrrr.", "wwwwwwwww"]
        case .weekend: return ["kkkkkkkkkkk", "kwkkk.kwkkk", ".kkk...kkk."]
        }
    }

    /// The frame with the outfit on: hats on top of the head, sunglasses over the eyes.
    public func dress(_ frame: PixelCanvas) -> PixelCanvas {
        let unit = max(1, frame.height / Sprite.height)
        // Rows with only a few pixels are z's and sparkles, not the head.
        let rows = (0..<frame.height).filter { y in
            (0..<frame.width).filter { frame[$0, y] != 0 }.count >= 4 * unit
        }
        guard let top = rows.first, let bottom = rows.last else { return frame }
        var sum = 0, count = 0
        for y in top...min(bottom, top + (bottom - top) / 3) {
            for x in 0..<frame.width where frame[x, y] != 0 {
                sum += x
                count += 1
            }
        }
        let lines = art.map(Array.init)
        let width = lines[0].count * unit, height = lines.count * unit
        let left = sum / max(count, 1) - width / 2
        let y0 = self == .weekend
            ? top + (bottom - top) * 2 / 5 - height / 2
            : max(0, top + 2 * unit - height)          // stays on screen when there is no headroom
        var out = frame
        for y in 0..<height {
            for x in 0..<width {
                if let color = Self.colors[lines[y / unit][x / unit]] { out[left + x, y0 + y] = color }
            }
        }
        return out
    }
}
