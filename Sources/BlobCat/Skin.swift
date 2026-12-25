import AppKit
import PetCore

/// One drawable frame plus the mask used for click-through hit testing.
struct Frame {
    let image: CGImage
    let width: Int
    let height: Int
    /// Row 0 is the top. True where the pet is solid.
    let mask: [Bool]

    /// `u` and `v` run 0..<1 from the top left.
    func isSolid(u: Double, v: Double) -> Bool {
        guard (0..<1).contains(u), (0..<1).contains(v) else { return false }
        return mask[Int(v * Double(height)) * width + Int(u * Double(width))]
    }

    init(image: CGImage, mirrored: Bool) {
        width = image.width
        height = image.height
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        if mirrored {
            context.translateBy(x: CGFloat(width), y: 0)
            context.scaleBy(x: -1, y: 1)
        }
        context.interpolationQuality = .none
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        self.image = context.makeImage()!
        let bytes = context.data!.bindMemory(to: UInt8.self, capacity: width * height * 4)
        mask = (0..<width * height).map { bytes[$0 * 4 + 3] > 25 }
    }
}

/// The user's own art, falling back to the built-in cat state by state.
final class Skin {
    static let folder = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("BlobCat/Skin", isDirectory: true)

    private var strips: [PetState: [CGImage]] = [:]
    private var cache: [String: Frame] = [:]
    /// Names of PNG files that exist but have the wrong size or cannot be read.
    private(set) var rejected: [String] = []

    init() { reload() }

    func reload() {
        strips = [:]
        cache = [:]
        rejected = []
        for state in PetState.allCases {
            let url = Self.folder.appendingPathComponent("\(state).png")
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            guard let data = try? Data(contentsOf: url),
                  let strip = NSBitmapImageRep(data: data)?.cgImage,
                  let layout = SkinLayout.frames(width: strip.width, height: strip.height)
            else {
                rejected.append(url.lastPathComponent)
                continue
            }
            strips[state] = (0..<layout.count).compactMap {
                strip.cropping(to: CGRect(x: $0 * layout.width, y: 0,
                                          width: layout.width, height: layout.height))
            }
        }
    }

    func frame(_ state: PetState, index: Int, facingRight: Bool) -> Frame {
        let custom = SkinLayout.candidates(for: state).first { strips[$0] != nil }
        let count = custom.map { strips[$0]!.count } ?? Sprite.frameCount(state)
        let i = index % count
        let key = "\(state) \(i) \(facingRight)"
        if let hit = cache[key] { return hit }
        let image = custom.map { strips[$0]![i] } ?? Sprite.make(state, frame: i).cgImage()
        let frame = Frame(image: image, mirrored: !facingRight)
        cache[key] = frame
        return frame
    }

    /// Writes the built-in art as editable strips. Existing files are kept.
    static func exportTemplates() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for state in PetState.allCases {
            let url = folder.appendingPathComponent("\(state).png")
            if FileManager.default.fileExists(atPath: url.path) { continue }
            let count = Sprite.frameCount(state)
            let context = CGContext(
                data: nil, width: Sprite.width * count, height: Sprite.height, bitsPerComponent: 8,
                bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            for i in 0..<count {
                context.draw(Sprite.make(state, frame: i).cgImage(), in: CGRect(
                    x: i * Sprite.width, y: 0, width: Sprite.width, height: Sprite.height))
            }
            let png = NSBitmapImageRep(cgImage: context.makeImage()!)
                .representation(using: .png, properties: [:])!
            try png.write(to: url)
        }
    }
}
