import SwiftUI

/// A color as hue, saturation and brightness, each 0...1.
struct HSB: Equatable {
    var h: Double, s: Double, b: Double

    var rgba: UInt32 {
        let i = Int(h * 6) % 6, f = h * 6 - (h * 6).rounded(.down)
        let p = b * (1 - s), q = b * (1 - f * s), t = b * (1 - (1 - f) * s)
        let (r, g, bl) = [(b, t, p), (q, b, p), (p, b, t), (p, q, b), (t, p, b), (b, p, q)][i]
        func byte(_ v: Double) -> UInt32 { UInt32((v * 255).rounded()) }
        return byte(r) << 24 | byte(g) << 16 | byte(bl) << 8 | 0xFF
    }

    init(h: Double, s: Double, b: Double) { (self.h, self.s, self.b) = (h, s, b) }

    init(rgba: UInt32) {
        let r = Double(rgba >> 24 & 0xFF) / 255
        let g = Double(rgba >> 16 & 0xFF) / 255
        let bl = Double(rgba >> 8 & 0xFF) / 255
        let high = max(r, g, bl), delta = high - min(r, g, bl)
        var hue = 0.0
        if delta > 0 {
            if high == r { hue = (g - bl) / delta }
            else if high == g { hue = (bl - r) / delta + 2 }
            else { hue = (r - g) / delta + 4 }
        }
        h = (hue / 6 + 1).truncatingRemainder(dividingBy: 1)
        s = high > 0 ? delta / high : 0
        b = high
    }
}

extension Color {
    init(rgba: UInt32) {
        self.init(.sRGB, red: Double(rgba >> 24 & 0xFF) / 255, green: Double(rgba >> 16 & 0xFF) / 255,
                  blue: Double(rgba >> 8 & 0xFF) / 255, opacity: Double(rgba & 0xFF) / 255)
    }
}

/// Hue around the circle, saturation from the center out; brightness is the slider below.
struct ColorWheel: View {
    @Binding var color: HSB
    private let diameter = 160.0

    private static let disc: CGImage = {
        let n = 320
        var bytes = [UInt8](repeating: 0, count: n * n * 4)
        for y in 0..<n {
            for x in 0..<n {
                let dx = (Double(x) + 0.5) / Double(n) * 2 - 1
                let dy = (Double(y) + 0.5) / Double(n) * 2 - 1
                let radius = hypot(dx, dy)
                guard radius <= 1 else { continue }
                let hue = (atan2(dy, dx) / (2 * .pi) + 1).truncatingRemainder(dividingBy: 1)
                let value = HSB(h: hue, s: radius, b: 1).rgba
                for c in 0..<4 { bytes[(y * n + x) * 4 + c] = UInt8(value >> (24 - 8 * c) & 0xFF) }
            }
        }
        return CGImage(
            width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: CGDataProvider(data: Data(bytes) as CFData)!,
            decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }()

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Image(decorative: Self.disc, scale: 2)
                    .resizable()
                    .frame(width: diameter, height: diameter)
                Circle().fill(.black.opacity(1 - color.b))
                Circle()
                    .strokeBorder(color.b > 0.5 ? Color.black : .white, lineWidth: 2)
                    .frame(width: 12, height: 12)
                    .offset(x: cos(color.h * 2 * .pi) * color.s * diameter / 2,
                            y: sin(color.h * 2 * .pi) * color.s * diameter / 2)
            }
            .frame(width: diameter, height: diameter)
            .contentShape(Circle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let dx = drag.location.x - diameter / 2, dy = drag.location.y - diameter / 2
                color.h = (atan2(dy, dx) / (2 * .pi) + 1).truncatingRemainder(dividingBy: 1)
                color.s = min(1, hypot(dx, dy) / (diameter / 2))
                if color.b < 0.05 { color.b = 1 }     // picking on a black wheel should show
            })
            HStack {
                Slider(value: $color.b, in: 0...1) { Text("Brightness") }
                    .labelsHidden()
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(rgba: color.rgba))
                    .frame(width: 28, height: 20)
            }
            .frame(width: diameter)
        }
    }
}
