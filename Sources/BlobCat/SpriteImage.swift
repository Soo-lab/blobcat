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
