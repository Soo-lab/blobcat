import AppKit
import PetCore

extension Sprite {
    /// One image pixel per sprite pixel; the layer scales it with nearest-neighbour.
    func cgImage() -> CGImage {
        var bytes = [UInt8](repeating: 0, count: Self.width * Self.height * 4)
        for (i, ink) in pixels.enumerated() {
            guard let rgb = ink?.rawValue else { continue }
            bytes[i * 4] = UInt8(rgb >> 16 & 0xFF)
            bytes[i * 4 + 1] = UInt8(rgb >> 8 & 0xFF)
            bytes[i * 4 + 2] = UInt8(rgb & 0xFF)
            bytes[i * 4 + 3] = 255
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        return CGImage(
            width: Self.width, height: Self.height,
            bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: Self.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }
}

/// Writes a sheet of every animation frame, for checking the art without the app running.
func writePreview(to path: String) throws {
    let states = PetState.allCases
    let columns = 4, zoom = 6
    let cellW = Sprite.width * zoom, cellH = Sprite.height * zoom
    let context = CGContext(
        data: nil, width: cellW * columns, height: cellH * states.count,
        bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(CGColor(red: 0.42, green: 0.44, blue: 0.52, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
    context.interpolationQuality = .none
    for (row, state) in states.enumerated() {
        for frame in 0..<columns {
            context.draw(Sprite.make(state, frame: frame).cgImage(), in: CGRect(
                x: frame * cellW, y: (states.count - 1 - row) * cellH, width: cellW, height: cellH))
        }
    }
    let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
    try png.write(to: URL(fileURLWithPath: path))
}

/// `--render-icon`: the app icon at every size macOS asks for, ready for `iconutil`.
func writeIconSet(to folder: String) throws {
    try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
    let cat = Sprite.make(.idle, frame: 0).cgImage()
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let size = points * scale
            let context = CGContext(
                data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            let side = CGFloat(size)
            // A rounded Mocha tile with the margin other macOS icons have.
            let tile = CGRect(x: 0, y: 0, width: side, height: side).insetBy(dx: side * 0.09, dy: side * 0.09)
            context.addPath(CGPath(roundedRect: tile, cornerWidth: side * 0.19, cornerHeight: side * 0.19,
                                   transform: nil))
            context.setFillColor(CGColor(srgbRed: 0.19, green: 0.2, blue: 0.27, alpha: 1))
            context.fillPath()
            context.interpolationQuality = .none
            let width = side * 0.7, height = width * CGFloat(Sprite.height) / CGFloat(Sprite.width)
            context.draw(cat, in: CGRect(x: (side - width) / 2, y: (side - height) / 2,
                                         width: width, height: height))
            let png = NSBitmapImageRep(cgImage: context.makeImage()!)
                .representation(using: .png, properties: [:])!
            let suffix = scale == 2 ? "@2x" : ""
            try png.write(to: URL(fileURLWithPath: "\(folder)/icon_\(points)x\(points)\(suffix).png"))
        }
    }
}
