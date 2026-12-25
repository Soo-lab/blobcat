/// Draws a pet from a short description using fixed word rules.
public enum TextArt {
    public struct Result {
        /// A 24x20 frame, facing right.
        public let canvas: PixelCanvas
        /// Words that were not understood, for telling the user.
        public let unknown: [String]
    }

    /// nil if no word was understood.
    public static func draw(_ prompt: String) -> Result? {
        let request = parse(prompt)
        guard request.understood else { return nil }
        return Result(canvas: render(request), unknown: request.unknown)
    }

    // MARK: - Words

    private enum Animal { case cat, dog, bunny, fox, bear, frog, penguin, panda, mouse, pig, bird, ghost, slime }
    private enum Part { case body, belly, ears, tail, feet, eyes, nose, hat, crown, glasses, bow, scarf }
    private enum Accessory { case hat, crown, glasses, bow, scarf }
    private enum Mood { case neutral, happy, sleepy, grumpy }

    private struct Request {
        var animal = Animal.slime
        var colors: [Part: UInt32] = [:]
        var accessories: Set<Accessory> = []
        var mood = Mood.neutral
        var fat = false, small = false, tall = false
        var understood = false
        var unknown: [String] = []
    }

    private static func table<Value>(_ entries: [(String, Value)]) -> [String: Value] {
        var out: [String: Value] = [:]
        for (words, value) in entries {
            for word in words.split(separator: " ") { out[String(word)] = value }
        }
        return out
    }

    private static let animals: [String: Animal] = table([
        ("cat cats kitty kitten", .cat), ("dog dogs puppy pup doggy doggo", .dog),
        ("bunny bunnies rabbit hare", .bunny), ("fox", .fox), ("bear teddy", .bear),
        ("frog froggy toad", .frog), ("penguin", .penguin), ("panda", .panda),
        ("mouse mice rat", .mouse), ("pig piggy piglet", .pig), ("bird birdie chick chicken", .bird),
        ("ghost ghosty", .ghost), ("slime blob", .slime),
    ])

    private static let palette: [String: UInt32] = table([
        ("black", 0x45475A), ("white", 0xEFF1F5), ("gray grey silver", 0x9399B2), ("brown", 0xA6755A),
        ("orange peach ginger", 0xFAB387), ("yellow", 0xF9E2AF), ("gold golden", 0xE5C076),
        ("green", 0xA6E3A1), ("teal", 0x94E2D5), ("sky cyan", 0x89DCEB), ("sapphire", 0x74C7EC),
        ("blue", 0x89B4FA), ("lavender", 0xB4BEFE), ("purple mauve violet", 0xCBA6F7),
        ("pink", 0xF5C2E7), ("flamingo", 0xF2CDCD), ("rosewater cream", 0xF5E0DC), ("tan beige", 0xD9B99B),
        ("red", 0xF38BA8), ("maroon", 0xEBA0AC),
    ])

    private static let parts: [String: Part] = table([
        ("body fur skin", .body), ("belly tummy stomach chest muzzle", .belly), ("ear ears", .ears),
        ("tail", .tail), ("feet foot paws paw", .feet), ("eye eyes", .eyes), ("nose beak snout", .nose),
        ("hat cap", .hat), ("crown", .crown), ("glasses spectacles", .glasses),
        ("bow bowtie ribbon", .bow), ("scarf", .scarf),
    ])

    private static let moods: [String: Mood] = table([
        ("happy cheerful smiling joyful", .happy), ("sleepy tired sleeping asleep", .sleepy),
        ("grumpy angry mad cross", .grumpy),
    ])

    private static let filler: Set<String> = [
        "a", "an", "the", "with", "and", "or", "of", "in", "on", "is", "has", "having", "wearing", "wears",
        "my", "me", "i", "it", "its", "his", "her", "their", "some", "very", "pet", "please", "draw",
        "make", "create", "want", "that", "who", "colored", "coloured", "looking", "tie",
    ]

    private static func parse(_ prompt: String) -> Request {
        var request = Request()
        let words = prompt.lowercased().split { !$0.isLetter }.map(String.init)
        var pending: UInt32?            // a color waiting to see whether a part word follows
        var loose: [UInt32] = []        // colors not tied to a part: body first, then belly

        for word in words {
            if let color = palette[word] {
                if let earlier = pending { loose.append(earlier) }
                pending = color
                request.understood = true
                continue
            }
            let part = parts[word]
            if let color = pending {
                if let part { request.colors[part] = color } else { loose.append(color) }
                pending = nil
            }
            var known = true
            if let animal = animals[word] {
                request.animal = animal
            } else if let part {
                switch part {
                case .hat: request.accessories.insert(.hat)
                case .crown: request.accessories.insert(.crown)
                case .glasses: request.accessories.insert(.glasses)
                case .bow: request.accessories.insert(.bow)
                case .scarf: request.accessories.insert(.scarf)
                default: break
                }
            } else if let mood = moods[word] {
                request.mood = mood
            } else if ["fat", "chubby", "chunky", "big", "round"].contains(word) {
                request.fat = true
            } else if ["small", "tiny", "little", "baby", "short"].contains(word) {
                request.small = true
            } else if word == "tall" {
                request.tall = true
            } else {
                known = false
                if !filler.contains(word) && !request.unknown.contains(word) { request.unknown.append(word) }
            }
            if known { request.understood = true }
        }
        if let color = pending { loose.append(color) }
        if let first = loose.first, request.colors[.body] == nil {
            request.colors[.body] = first
            loose.removeFirst()
        }
        if let next = loose.first, request.colors[.belly] == nil { request.colors[.belly] = next }
        return request
    }

    // MARK: - Shapes

    // Template letters: B fur, S shaded fur, A ear, I inner ear, W belly and muzzle,
    // T tail, U tail tip, F feet, N nose or beak, H highlight. The last row stands on the ground.
    private struct Shape {
        let rows: [String]
        /// Left column of each 2x2 eye, and their top row.
        let eyes: (left: Int, right: Int, row: Int)
        /// Row of the top of the skull, where hats sit, and of the neck.
        let head: Int, neck: Int
        /// Mouth row below the eyes, or nil when the template's beak serves.
        var mouth: Int? = 3
        var fur: UInt32
        var belly: UInt32 = 0xF5E0DC
        var ear: UInt32? = nil
        var tail: UInt32? = nil
        var feet: UInt32? = nil
        var nose: UInt32 = 0x11111B
    }

    private static func shape(_ animal: Animal) -> Shape {
        switch animal {
        case .cat:
            return Shape(rows: [
                "......A.........A",
                "......AA.......AA",
                "......AIA.....AIA",
                "......AIIBBBBBIIA",
                ".....BBBBBBBBBBBBBB",
                "..TT.BBBBBBBBBBBBBB",
                ".TT..BBBBBBBBBBBBBB",
                ".TT..BBBBBBBBBBBBBB",
                ".TT..BBBBBBBBBBBBBB",
                ".TT..BBBBBWWWWWBBBB",
                "..TT.BBBBWWWWWWWBBB",
                "...TTSBBBWWWWWWWBBS",
                "....TSSBBWWWWWWWBSS",
                "......FFF.....FFF",
            ], eyes: (9, 15, 6), head: 4, neck: 10, fur: 0xCBA6F7)
        case .dog:
            return Shape(rows: [
                "........BBBBBBBB",
                "......BBBBBBBBBBBB",
                "....AABBBBBBBBBBBBAA",
                "...AAABBBBBBBBBBBBAAA",
                "...AAABBBBBBBBBBBBAAA",
                "...AAABBBBWWWWWBBBAAA",
                "...AAABBBWWNNNWWBBAAA",
                "....AABBBWWWWWWWBBAA",
                "..T...BBBWWWWWWWBB",
                "..TT..BBBBWWWWWBBB",
                "...TTBBBBBBWWWBBBB",
                "....TSBBBBBBBBBBBS",
                ".....SSBBBBBBBBBSS",
                "......FFF.....FFF",
            ], eyes: (9, 15, 3), head: 1, neck: 8, mouth: 4, fur: 0xD9B99B, ear: 0xA6755A)
        case .bunny:
            return Shape(rows: [
                "........AA....AA",
                ".......AIIA..AIIA",
                ".......AIIA..AIIA",
                ".......AIIA..AIIA",
                ".......AIIA..AIIA",
                ".......AIIABBAIIA",
                "......BBBBBBBBBBBB",
                ".....BBBBBBBBBBBBBB",
                ".....BBBBBBBBBBBBBB",
                ".....BBBBBBBBBBBBBB",
                ".....BBBBBBBNNBBBBB",
                "..UU.BBBBBWWWWWBBB",
                ".UUUUBBBBWWWWWWWBB",
                ".UUUUSBBBWWWWWWWBS",
                "..UU.SSBBWWWWWWWSS",
                "......FFFF...FFFF",
            ], eyes: (9, 15, 8), head: 6, neck: 12, fur: 0xEFF1F5, belly: 0xF5E0DC, nose: 0xF38BA8)
        case .fox:
            return Shape(rows: [
                ".....N............N",
                ".....NN..........NN",
                ".....AAA........AAA",
                ".....AIIA......AIIA",
                ".....AIIABBBBBBAIIA",
                ".....BBBBBBBBBBBBBB",
                ".....BBBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                ".UU.BBBBBBBBBBBBBBBB",
                "UUUU.WWWWWBBNBBWWWW",
                "UUTT..WWWWWWWWWWWW",
                "TTTTT.BBBWWWWWWBB",
                ".TTTTTBBBBWWWWBBB",
                "..TTTTSBBBWWWWBBS",
                "....TTSSBBBBBBBSS",
                "......FFF.....FFF",
            ], eyes: (8, 15, 6), head: 4, neck: 11, fur: 0xF5975C, belly: 0xEFF1F5, feet: 0x585B70)
        case .bear:
            return Shape(rows: [
                "....AAA..........AAA",
                "...AAAAA........AAAAA",
                "...AAIAABBBBBBBBAAIAA",
                "....AABBBBBBBBBBBBAA",
                ".....BBBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                "....BBBBBBWWWWWBBBBB",
                "....BBBBBWWNNNWWBBBB",
                ".....BBBBWWWWWWWBBB",
                "....BBBBBBWWWWWBBBB",
                "...BBBBBBBBBBBBBBBBB",
                "...SSBBBBWWWWWBBBBSS",
                "....SSBBBWWWWWBBBSS",
                "....FFFFF....FFFFF",
            ], eyes: (8, 15, 5), head: 2, neck: 10, mouth: 4, fur: 0xA6755A, belly: 0xD9B99B)
        case .frog:
            return Shape(rows: [
                "......BBBB....BBBB",
                ".....BBBBBB..BBBBBB",
                ".....BBBBBB..BBBBBB",
                ".....BBBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                ".....BBBWWWWWWWWBBB",
                "...SSSBWWWWWWWWWWBSSS",
                "..SSSSBWWWWWWWWWWBSSSS",
                "..FFFFFF.WWWWWW.FFFFFF",
            ], eyes: (7, 15, 1), head: 0, neck: 7, mouth: 4, fur: 0xA6E3A1, belly: 0xF9E2AF)
        case .penguin:
            return Shape(rows: [
                ".........BBBBBB",
                ".......BBBBBBBBBB",
                "......BBBBBBBBBBBB",
                "......BBWWWBBWWWBB",
                ".....BBWWWWWWWWWWBB",
                ".....BBWWWWWWWWWWBB",
                ".....BBWWWWNNNWWWBB",
                ".....BBBWWWWNWWWBBB",
                "....SBBWWWWWWWWWWBBS",
                "...SSBBWWWWWWWWWWBBSS",
                "...SSBBWWWWWWWWWWBBSS",
                "...S.BBWWWWWWWWWWBB.S",
                ".....BBWWWWWWWWWWBB",
                "......BBWWWWWWWWBB",
                ".......BBWWWWWWBB",
                "......FFFF...FFFF",
            ], eyes: (8, 15, 4), head: 0, neck: 8, mouth: nil, fur: 0x585B70, belly: 0xEFF1F5,
               feet: 0xFAB387, nose: 0xFAB387)
        case .panda:                       // markings take the body color, the white takes the belly color
            return Shape(rows: [
                "....AAA..........AAA",
                "...AAAAA........AAAAA",
                "...AAAAAWWWWWWWWAAAAA",
                "....AAWWWWWWWWWWWWAA",
                ".....WWWWWWWWWWWWWW",
                "....WWBBBBWWWWBBBBWW",
                "....WBBBBWWWWWWBBBBW",
                "....WBBBWWWWWWWWBBBW",
                "....WWWWWWWNNNWWWWWW",
                ".....WWWWWWWWWWWWWW",
                "....BBBBBBBBBBBBBBBB",
                "...BBBBBBWWWWWWBBBBBB",
                "...BBBWWWWWWWWWWWWBBB",
                "....BBWWWWWWWWWWWWBB",
                "....FFFFF....FFFFF",
            ], eyes: (8, 15, 5), head: 2, neck: 10, mouth: 4, fur: 0x45475A, belly: 0xEFF1F5)
        case .mouse:
            return Shape(rows: [
                "....AAAA........AAAA",
                "...AAIIAA......AAIIAA",
                "..AAIIIIAA....AAIIIIAA",
                "..AAIIIIAA....AAIIIIAA",
                "...AAIIAABBBBBBAAIIAA",
                "....AAAABBBBBBBBAAAA",
                "......BBBBBBBBBBBB",
                "......BBBBBBBBBBBBB",
                "......BBBBBBBBBBBBB",
                ".T.....BBBBBBNNBBB",
                "T.......BBWWWWWBB",
                "T......BBWWWWWWWBB",
                "T......SBWWWWWWWBS",
                ".TTTTTTSSWWWWWWWSS",
                "........FFF...FFF",
            ], eyes: (9, 14, 6), head: 4, neck: 10, fur: 0x9399B2, tail: 0xF5C2E7, feet: 0xF5C2E7,
               nose: 0xF38BA8)
        case .pig:
            return Shape(rows: [
                ".....AAA........AAA",
                ".....AIIA......AIIA",
                "......AIBBBBBBBBIA",
                ".....BBBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                ".T..BBBBBBIIIIIIBBBB",
                "T.T.BBBBBIINIINIIBBB",
                "T...BBBBBIINIINIIBBB",
                ".TTTBBBBBBIIIIIIBBBB",
                "....SBBBBBBBBBBBBBBS",
                ".....SSBBBBBBBBBBSS",
                "......FFF......FFF",
            ], eyes: (8, 16, 4), head: 2, neck: 11, mouth: nil, fur: 0xF5C2E7, feet: 0xEBA0AC,
               nose: 0x8C5A6B)
        case .bird:
            return Shape(rows: [
                "...........A.A",
                "............A",
                ".........BBBBBB",
                ".......BBBBBBBBBB",
                "......BBBBBBBBBBBB",
                ".....BBBBBBBBBBBBBB",
                ".....BBBBBBBBBBBBBB",
                "..TT.BBBBBBBBBBBBBNNN",
                "..TTTBSSSSBBBBBBBBNN",
                "...TTSSSSSSBBWWWBBB",
                ".....BSSSSSBWWWWWBB",
                "......BSSSBWWWWWBB",
                ".......BBBBBBBBBB",
                ".........F....F",
                "........FFF..FFF",
            ], eyes: (10, 15, 5), head: 2, neck: 9, mouth: nil, fur: 0xF9E2AF, feet: 0xFAB387,
               nose: 0xFAB387)
        case .ghost:
            return Shape(rows: [
                "..........BBBB",
                "........BBBBBBBB",
                "......BBHHBBBBBBBB",
                "......BHBBBBBBBBBB",
                ".....BHBBBBBBBBBBBB",
                ".....BBBBBBBBBBBBBB",
                ".....BBBBBBBBBBBBBB",
                "...BBBBBBBBBBBBBBBBBB",
                "...BB.BBBBBBBBBBBB.BB",
                ".....BBBBBBBBBBBBBB",
                ".....BBBBBBBBBBBBBB",
                ".....SBBBBBBBBBBBBS",
                ".....SBBBSBBBBSBBBS",
                ".....SBB..SBBS..BBS",
                "......S....SS....S",
                "",
            ], eyes: (9, 15, 4), head: 0, neck: 9, fur: 0xDCE0E8)
        case .slime:
            return Shape(rows: [
                "...........B",
                "..........BB",
                ".........BBBBBB",
                ".......BHHBBBBBBB",
                "......BHHBBBBBBBBB",
                ".....BHBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                "....BBBBBBBBBBBBBBBB",
                "...BBBBBBBBBBBBBBBBBB",
                "...BBBBBBBBBBBBBBBBBB",
                "..SBBBBBBBBBBBBBBBBBBS",
                "..SSSBBBBBBBBBBBBBBSSS",
                "...SSSSSSSSSSSSSSSSSS",
            ], eyes: (8, 15, 6), head: 2, neck: 9, fur: 0x94E2D5)
        }
    }

    // MARK: - Drawing

    private static let width = Sprite.width, height = Sprite.height
    private static let line: UInt32 = 0x11111B

    private static func opaque(_ rgb: UInt32) -> UInt32 { rgb << 8 | 0xFF }

    private static func darker(_ rgb: UInt32) -> UInt32 {
        [16, 8, 0].reduce(0) { $0 | ((rgb >> $1 & 0xFF) * 4 / 5) << $1 }
    }

    private static func isDark(_ rgba: UInt32) -> Bool {
        let r = rgba >> 24 & 0xFF, g = rgba >> 16 & 0xFF, b = rgba >> 8 & 0xFF
        return (r * 3 + g * 6 + b) / 10 < 125
    }

    /// Repeats or removes template columns and rows to change the size. Eyes move with them.
    private static func resize(_ shape: Shape, _ request: Request) -> (grid: [[Character]], left: Int, right: Int) {
        var grid = shape.rows.map { row -> [Character] in
            let cells = Array(row)
            return cells + Array(repeating: ".", count: width - cells.count)
        }
        var left = shape.eyes.left, right = shape.eyes.right

        if request.tall {                                   // a longer body, below the face
            let row = grid.count - 3
            grid.insert(contentsOf: [grid[row], grid[row]], at: row)
        }
        if request.small {
            for row in [grid.count - 3, grid.count - 5] { grid.remove(at: row) }
            for x in [18, 12, 7] {                          // right to left keeps indices valid
                for y in grid.indices { grid[y].remove(at: x); grid[y].append(".") }
                if left > x { left -= 1 }
                if right > x { right -= 1 }
            }
            for y in grid.indices { grid[y] = [".", "."] + grid[y].dropLast(2) }
            left += 2
            right += 2
        }
        if request.fat {
            for x in [17, 7] {
                for y in grid.indices { grid[y].insert(grid[y][x], at: x); grid[y].removeLast() }
                if left > x { left += 1 }
                if right > x { right += 1 }
            }
            for y in grid.indices { grid[y] = Array(grid[y].dropFirst()) + ["."] }
            left -= 1
            right -= 1
        }
        return (grid, left, right)
    }

    private static func render(_ request: Request) -> PixelCanvas {
        let shape = shape(request.animal)
        let (grid, left, right) = resize(shape, request)
        let top = height - 1 - grid.count                   // row 19 is left for the outline
        let colors = request.colors

        let fur = colors[.body] ?? shape.fur
        let belly = colors[.belly] ?? shape.belly
        let inks: [Character: UInt32] = [
            "B": fur,
            "S": darker(fur),
            "A": colors[.ears] ?? (colors[.body] == nil ? shape.ear ?? fur : darker(fur)),
            "I": 0xEBA0AC,
            "W": belly,
            "T": colors[.tail] ?? shape.tail ?? fur,
            "U": colors[.tail] ?? 0xEFF1F5,
            "F": colors[.feet] ?? shape.feet ?? belly,
            "N": colors[.nose] ?? shape.nose,
            "H": 0xFFFFFF,
        ]
        // Animals whose ears are all one with the head only differ when asked.
        let dogEars = request.animal == .dog && colors[.ears] == nil

        var canvas = PixelCanvas()
        for (y, row) in grid.enumerated() {
            for (x, cell) in row.enumerated() {
                guard var rgb = inks[cell] else { continue }
                if cell == "A" && dogEars && colors[.body] == nil { rgb = 0xA6755A }
                canvas[x, top + y] = opaque(rgb)
            }
        }
        outline(&canvas)
        face(&canvas, shape, request, left: left, right: right, top: top)
        accessories(&canvas, shape, request, left: left, right: right, top: top)
        return canvas
    }

    private static func outline(_ canvas: inout PixelCanvas) {
        let source = canvas
        for y in 0..<height {
            for x in 0..<width where source[x, y] == 0 {
                let touches = [(1, 0), (-1, 0), (0, 1), (0, -1)].contains { source[x + $0.0, y + $0.1] != 0 }
                if touches { canvas[x, y] = opaque(line) }
            }
        }
    }

    private static func face(_ canvas: inout PixelCanvas, _ shape: Shape, _ request: Request,
                             left: Int, right: Int, top: Int) {
        let y = top + shape.eyes.row
        let dark = isDark(canvas[left, y])
        let ink = opaque(dark ? 0xEFF1F5 : line)

        for (i, x) in [left, right].enumerated() {
            let iris = request.colors[.eyes]
            switch request.mood {
            case .happy:                                    // ^ ^
                let color = iris.map(opaque) ?? ink
                canvas[x - 1, y + 1] = color
                canvas[x, y] = color
                canvas[x + 1, y] = color
                canvas[x + 2, y + 1] = color
            case .sleepy:                                   // closed lids
                let color = iris.map(opaque) ?? ink
                canvas[x - 1, y] = color
                canvas[x, y + 1] = color
                canvas[x + 1, y + 1] = color
                canvas[x + 2, y] = color
            case .neutral, .grumpy:
                let color = opaque(iris ?? (dark ? 0xF9E2AF : 0x1E1E2E))
                for (dx, dy) in [(0, 0), (1, 0), (0, 1), (1, 1)] { canvas[x + dx, y + dy] = color }
                canvas[x, y] = opaque(0xFFFFFF)
                if dark && iris == nil { canvas[x + 1, y + 1] = opaque(line) }
                if request.mood == .grumpy {                // brows slanting down to the middle
                    let inward = i == 0 ? 1 : -1
                    let outer = i == 0 ? x - 1 : x + 2
                    canvas[outer, y - 2] = ink
                    canvas[outer + inward, y - 2] = ink
                    canvas[outer + inward * 2, y - 1] = ink
                    canvas[outer + inward * 3, y - 1] = ink
                }
            }
        }

        for x in [left - 2, right + 3] where canvas[x, y + 2] != 0 && canvas[x, y + 2] != opaque(line) {
            canvas[x, y + 2] = opaque(request.colors[.body] == palette["pink"] || shape.fur == palette["pink"]
                                      ? 0xF38BA8 : 0xF5C2E7)
        }

        if let drop = shape.mouth {
            let middle = (left + right + 1) / 2
            let my = y + drop
            let color = opaque(isDark(canvas[middle, my]) ? 0xEFF1F5 : line)
            var mouth: [(Int, Int)]
            switch request.mood {
            case .happy: mouth = [(-1, 0), (0, 1), (1, 0), (0, 0)]
            case .grumpy: mouth = [(-1, 1), (0, 0), (1, 1)]
            default: mouth = [(0, 0)]
            }
            // The frog's mouth is a wide line.
            if request.animal == .frog && request.mood != .grumpy {
                mouth = [(-3, -1), (-2, 0), (-1, 0), (0, 0), (1, 0), (2, 0), (3, -1)]
                if request.mood == .happy { mouth += [(-1, 1), (0, 1), (1, 1)] }
            }
            for (dx, dy) in mouth { canvas[middle + dx, my + dy] = color }
        }

        if request.mood == .sleepy {                        // a small z
            for (x, y) in [(20, 0), (21, 0), (22, 0), (21, 1), (20, 2), (21, 2), (22, 2)] {
                canvas[x, y] = opaque(0x89B4FA)
            }
        }
    }

    private static func accessories(_ canvas: inout PixelCanvas, _ shape: Shape, _ request: Request,
                                    left: Int, right: Int, top: Int) {
        let middle = (left + right + 1) / 2
        let colors = request.colors
        let head = top + shape.head, neck = top + shape.neck
        var layer = PixelCanvas()

        func put(_ x: Int, _ y: Int, _ rgb: UInt32) { layer[x, y] = opaque(rgb) }

        if request.accessories.contains(.scarf) {
            let color = colors[.scarf] ?? 0xF38BA8
            var span: [Int] = []
            for x in 0..<width where canvas[x, neck] != 0 && canvas[x, neck] != opaque(line)
                && abs(x - middle) <= 7 { span.append(x) }
            for x in span {
                put(x, neck, color)
                let below = canvas[x, neck + 1]
                if below != 0 && below != opaque(line) { put(x, neck + 1, darker(color)) }
            }
            for x in [left - 1, left] { put(x, neck + 2, color) }    // the loose end
        }
        if request.accessories.contains(.bow) {
            let color = colors[.bow] ?? 0xF38BA8
            // On the neck, or by the ear when a scarf is already there.
            let atEar = request.accessories.contains(.scarf)
            let x = atEar ? left - 1 : middle, y = atEar ? max(head, 2) : neck
            for dy in -1...1 {
                for dx in [-2, 2] { put(x + dx, y + dy, color) }
            }
            for dx in [-1, 1] { put(x + dx, y, color) }
            put(x, y, darker(color))
        }
        // A hat wins over a crown: they share the same spot.
        let brim = max(head - 1, 3)
        if request.accessories.contains(.hat) {
            let color = colors[.hat] ?? 0x89B4FA
            for x in middle - 4...middle + 4 { put(x, brim, color) }
            for y in brim - 3..<brim {
                for x in middle - 2...middle + 2 { put(x, y, y == brim - 1 ? darker(color) : color) }
            }
        } else if request.accessories.contains(.crown) {
            let color = colors[.crown] ?? 0xF9E2AF
            for x in middle - 3...middle + 3 {
                put(x, brim, darker(color))
                put(x, brim - 1, color)
            }
            for x in [middle - 3, middle, middle + 3] { put(x, brim - 2, color) }
            put(middle, brim, 0xF38BA8)
        }

        let drawn = layer
        outline(&layer)
        for y in 0..<height {
            for x in 0..<width {
                // Around the scarf the outline would swallow the chin, so only edge other things.
                if drawn[x, y] != 0 || (layer[x, y] != 0 && y < neck - 1) { canvas[x, y] = layer[x, y] }
            }
        }

        if request.accessories.contains(.glasses) {         // thin frames around the eyes
            let y = top + shape.eyes.row
            let color = opaque(colors[.glasses] ?? (isDark(canvas[left, y + 2]) ? 0xF9E2AF : 0x45475A))
            for x in [left, right] {
                for dx in 0...1 {
                    canvas[x + dx, y - 1] = color
                    canvas[x + dx, y + 2] = color
                }
                for dy in 0...1 {
                    canvas[x - 1, y + dy] = color
                    canvas[x + 2, y + dy] = color
                }
            }
            for x in left + 3..<right - 1 { canvas[x, y] = color }
        }
    }
}
