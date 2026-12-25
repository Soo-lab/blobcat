import PetCore

private let white: UInt32 = 0xFFFFFFFF, red: UInt32 = 0xFF0000FF, dark: UInt32 = 0x11111BFF

private func picture(_ width: Int, _ height: Int, background: UInt32 = white) -> PixelCanvas {
    PixelCanvas(width: width, height: height, pixels: [UInt32](repeating: background, count: width * height))
}

private func paint(_ image: inout PixelCanvas, _ xs: Range<Int>, _ ys: Range<Int>, _ color: UInt32) {
    for y in ys { for x in xs { image[x, y] = color } }
}

/// Bounding box of everything but empty pixels and outline.
private func content(_ c: PixelCanvas) -> (x: ClosedRange<Int>, y: ClosedRange<Int>)? {
    var xs: [Int] = [], ys: [Int] = []
    for y in 0..<c.height {
        for x in 0..<c.width where c[x, y] != 0 && c[x, y] != dark { xs.append(x); ys.append(y) }
    }
    guard !xs.isEmpty else { return nil }
    return (xs.min()!...xs.max()!, ys.min()!...ys.max()!)
}

func pixelatorTests() {
    check(SkinLayout.resolution(holding: 10, 15) == 1, "small picture stays 24x20")
    check(SkinLayout.resolution(holding: 40, 30) == 2, "bigger picture gets a bigger frame")
    check(SkinLayout.resolution(holding: 554, 554) == SkinLayout.maxResolution, "large picture is capped")
    do {
        var picture = PixelCanvas(width: 200, height: 200)
        for y in 40..<160 { for x in 50..<150 { picture[x, y] = 0xFF8800FF } }
        let art = Pixelator.pixelate(picture, scale: 2)
        check(art?.width == 48 && art?.height == 40, "double resolution size")
        check((0..<48).contains { art?[$0, 38] ?? 0 != 0 }, "double resolution stands on the floor")
    }
    check(Pixelator.pixelate(picture(100, 100)) == nil, "plain background gives nil")
    check(Pixelator.pixelate(PixelCanvas(width: 50, height: 50)) == nil, "transparent image gives nil")

    // A red square with a white belly, off center.
    var image = picture(200, 200)
    paint(&image, 20..<120, 30..<130, red)
    paint(&image, 45..<95, 55..<105, white)
    guard let out = Pixelator.pixelate(image), let box = content(out) else {
        check(false, "square is found")
        return
    }
    check(out.width == 24 && out.height == 20, "frame size")
    check(box.x == 3...19 || box.x == 4...20, "square keeps aspect and is centered: \(box.x)")
    check(box.y == 2...18, "fills the height and sits on row 18: \(box.y)")
    check(out[12, 10] == white, "enclosed background color is kept")
    check(out[0, 0] == 0, "background is removed")
    check(out[box.x.lowerBound - 1, 10] == dark && out[12, 19] == dark && out[12, 1] == dark, "outlined")

    // Wide subject on a slightly noisy background, plus a stray dot.
    var wide = picture(440, 300)
    for i in 0..<440 { wide[i, i % 3] = 0xF4F6F2FF }
    paint(&wide, 0..<440, 100..<200, red)
    paint(&wide, 5..<7, 280..<282, red)
    let wideBox = Pixelator.pixelate(wide).flatMap(content)
    check(wideBox?.x == 1...22, "wide subject uses 22 columns")
    check(wideBox?.y == 14...18, "bottom anchored, speck ignored")

    // Transparent background.
    var clear = picture(64, 64, background: 0)
    paint(&clear, 10..<50, 10..<50, red)
    check(Pixelator.pixelate(clear)?[12, 10] == red, "transparent background keeps the color")

    // A gradient must come out with few colors.
    var gradient = picture(220, 170, background: 0)
    for y in 5..<165 {
        for x in 5..<215 { gradient[x, y] = UInt32(x) << 24 | UInt32(y) << 16 | 0x40FF }
    }
    let colors = Set(Pixelator.pixelate(gradient)?.pixels ?? []).subtracting([0, dark])
    check(colors.count > 1 && colors.count <= 8, "palette is limited: \(colors.count)")
}
