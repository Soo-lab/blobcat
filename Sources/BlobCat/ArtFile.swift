import AppKit
import PetCore

/// Converts between PNG strips on disk and editable frames.
enum ArtFile {
    struct BadSize: LocalizedError {
        let width: Int, height: Int
        var errorDescription: String? {
            "The image is \(width)x\(height). Height must be \(Sprite.height) or a whole multiple, "
                + "and width a whole number of \(Sprite.width)x\(Sprite.height) frames at that multiple."
        }
    }

    static func read(_ url: URL) throws -> [PixelCanvas] {
        let data = try Data(contentsOf: url)
        guard let image = NSBitmapImageRep(data: data)?.cgImage else {
            throw CocoaError(.fileReadCorruptFile)
        }
        guard let layout = SkinLayout.frames(width: image.width, height: image.height) else {
            throw BadSize(width: image.width, height: image.height)
        }
        return canvas(image).split(into: layout.count)
    }

    /// Accepts a picture of any size. One that already is a frame or a strip is used
    /// as it is; anything else becomes a single frame, with its background removed.
    static func importImage(_ url: URL) throws -> (frames: [PixelCanvas], converted: Bool) {
        let data = try Data(contentsOf: url)
        guard let image = NSBitmapImageRep(data: data)?.cgImage else {
            throw CocoaError(.fileReadCorruptFile)
        }
        if let layout = SkinLayout.frames(width: image.width, height: image.height),
           layout.height <= Sprite.height * SkinLayout.maxResolution {
            return (canvas(image).split(into: layout.count), false)
        }
        // Very large pictures are shrunk first so that converting stays quick.
        var source = canvas(image)
        let longest = max(source.width, source.height)
        if longest > 1024 {
            source = source.resized(width: max(1, source.width * 1024 / longest),
                                    height: max(1, source.height * 1024 / longest))
        }
        let scale = SkinLayout.resolution(holding: source.width, source.height)
        guard let frame = Pixelator.pixelate(source, scale: scale) else { throw NothingFound() }
        return ([frame], true)
    }

    struct NothingFound: LocalizedError {
        var errorDescription: String? { "Only background was found in this picture." }
    }

    static func write(_ frames: [PixelCanvas], to url: URL) throws {
        let image = self.image(PixelCanvas.strip(frames))
        guard let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else { throw CocoaError(.fileWriteUnknown) }
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: url, options: .atomic)
    }

    static func canvas(_ image: CGImage) -> PixelCanvas {
        let w = image.width, h = image.height
        let context = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let bytes = context.data!.bindMemory(to: UInt8.self, capacity: w * h * 4)
        let pixels: [UInt32] = (0..<w * h).map { i in
            let a = UInt32(bytes[i * 4 + 3])
            if a == 0 { return 0 }
            func straight(_ c: Int) -> UInt32 { min(255, (UInt32(bytes[i * 4 + c]) * 255 + a / 2) / a) }
            return straight(0) << 24 | straight(1) << 16 | straight(2) << 8 | a
        }
        return PixelCanvas(width: w, height: h, pixels: pixels)
    }

    static func image(_ canvas: PixelCanvas) -> CGImage {
        let bytes = canvas.pixels.flatMap { p in
            [UInt8(p >> 24 & 0xFF), UInt8(p >> 16 & 0xFF), UInt8(p >> 8 & 0xFF), UInt8(p & 0xFF)]
        }
        return CGImage(
            width: canvas.width, height: canvas.height,
            bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: canvas.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: CGDataProvider(data: Data(bytes) as CFData)!,
            decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }

    static func url(for state: PetState, in folder: URL = Skin.folder) -> URL {
        folder.appendingPathComponent("\(state).png")
    }

    /// The art the pet currently shows for `state`, and which file it came from (nil: built in).
    static func effective(_ state: PetState) -> (frames: [PixelCanvas], source: PetState?) {
        for candidate in SkinLayout.candidates(for: state) {
            if let frames = try? read(url(for: candidate)) { return (frames, candidate) }
        }
        return (builtIn(state), nil)
    }

    static func builtIn(_ state: PetState) -> [PixelCanvas] {
        (0..<Sprite.frameCount(state)).map { canvas(Sprite.make(state, frame: $0).cgImage()) }
    }

    /// Used by `--self-test`: a save followed by a load must give the same pixels.
    static func selfTest(in folder: URL) throws -> Bool {
        for state in PetState.allCases {
            let frames = builtIn(state)
            try write(frames, to: url(for: state, in: folder))
            if try read(url(for: state, in: folder)) != frames { return false }
        }
        return true
    }
}
