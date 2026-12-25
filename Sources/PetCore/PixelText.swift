/// Speech bubbles drawn pixel by pixel, with a small hand-made 5x7 capital font.
public enum PixelText {
    private static let ink: UInt32 = 0xCDD6F4FF, fill: UInt32 = 0x1E1E2EFF
    private static let border: UInt32 = 0xCBA6F7FF, heart: UInt32 = 0xF38BA8FF

    /// Each row is five bits, leftmost pixel highest.
    static let glyphs: [Character: [Int]] = [
        "A": [14,17,17,31,17,17,17], "B": [30,17,17,30,17,17,30], "C": [14,17,16,16,16,17,14],
        "D": [30,17,17,17,17,17,30], "E": [31,16,16,30,16,16,31], "F": [31,16,16,30,16,16,16],
        "G": [14,17,16,23,17,17,15], "H": [17,17,17,31,17,17,17], "I": [14,4,4,4,4,4,14],
        "J": [7,2,2,2,2,18,12], "K": [17,18,20,24,20,18,17], "L": [16,16,16,16,16,16,31],
        "M": [17,27,21,21,17,17,17], "N": [17,25,21,19,17,17,17], "O": [14,17,17,17,17,17,14],
        "P": [30,17,17,30,16,16,16], "Q": [14,17,17,17,21,18,13], "R": [30,17,17,30,20,18,17],
        "S": [15,16,16,14,1,1,30], "T": [31,4,4,4,4,4,4], "U": [17,17,17,17,17,17,14],
        "V": [17,17,17,17,17,10,4], "W": [17,17,17,21,21,21,10], "X": [17,17,10,4,10,17,17],
        "Y": [17,17,10,4,4,4,4], "Z": [31,1,2,4,8,16,31],
        "0": [14,17,19,21,25,17,14], "1": [4,12,4,4,4,4,14], "2": [14,17,1,2,4,8,31],
        "3": [30,1,1,14,1,1,30], "4": [2,6,10,18,31,2,2], "5": [31,16,30,1,1,17,14],
        "6": [6,8,16,30,17,17,14], "7": [31,1,2,4,8,8,8], "8": [14,17,17,14,17,17,14],
        "9": [14,17,17,15,1,2,12],
        "!": [4,4,4,4,4,0,4], "?": [14,17,1,2,4,0,4], ".": [0,0,0,0,0,0,4], ",": [0,0,0,0,0,4,8],
        "'": [4,4,0,0,0,0,0], ":": [0,4,0,0,0,4,0], "-": [0,0,0,14,0,0,0], "…": [0,0,0,0,0,0,21],
        "♥": [0,10,31,31,14,4,0], "♪": [4,6,5,4,12,28,8], "♫": [15,9,9,9,11,27,24],
        " ": [0,0,0,0,0,0,0],
    ]

    /// Characters the font lacks, after capitalising.
    public static func missing(in text: String) -> [Character] {
        text.uppercased().filter { glyphs[$0] == nil }.map { $0 }
    }

    static func wrap(_ text: String, columns: Int) -> [String] {
        var lines: [String] = []
        for word in text.uppercased().split(separator: " ") {
            if let last = lines.last, last.count + word.count < columns {
                lines[lines.count - 1] = last + " " + word
            } else {
                lines.append(String(word))
            }
        }
        return lines
    }

    /// The tail points down at the pet, or up when the bubble has to sit below it.
    public static func bubble(_ text: String, tailUp: Bool = false) -> PixelCanvas {
        let lines = wrap(text, columns: 18)
        let longest = lines.map(\.count).max() ?? 0
        let width = max(longest * 6 - 1 + 8, 13), boxHeight = max(lines.count, 1) * 9 + 5, tail = 3
        var out = PixelCanvas(width: width, height: boxHeight + tail)
        let top = tailUp ? tail : 0

        for y in 0..<boxHeight {
            for x in 0..<width {
                let edgeX = x == 0 || x == width - 1, edgeY = y == 0 || y == boxHeight - 1
                if edgeX && edgeY { continue }          // notched corners
                let nearCorner = (x == 1 || x == width - 2) && (y == 1 || y == boxHeight - 2)
                out[x, top + y] = edgeX || edgeY || nearCorner ? border : fill
            }
        }
        for step in 0..<tail {
            let y = tailUp ? tail - step : boxHeight - 1 + step
            let half = tail - 1 - step
            for dx in -half...half { out[width / 2 + dx, y] = abs(dx) == half ? border : fill }
        }

        for (row, line) in lines.enumerated() {
            let left = (width - (line.count * 6 - 1)) / 2
            for (column, character) in line.enumerated() {
                for (dy, bits) in (glyphs[character] ?? glyphs[" "]!).enumerated() {
                    for dx in 0..<5 where bits & (16 >> dx) != 0 {
                        out[left + column * 6 + dx, top + 3 + row * 9 + dy] = character == "♥" ? heart : ink
                    }
                }
            }
        }
        return out
    }
}
