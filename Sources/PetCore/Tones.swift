import Foundation

/// Small chiptune effects, synthesised so there are no audio files to ship.
public enum Tone: CaseIterable {
    case squeak, thud, pop, nom, cheer, sad, bye

    /// (start Hz, end Hz, seconds) for each note.
    private var notes: [(Double, Double, Double)] {
        switch self {
        case .squeak: return [(700, 1150, 0.09)]
        case .thud: return [(180, 60, 0.16)]
        case .pop: return [(300, 900, 0.07)]
        case .nom: return [(420, 300, 0.06), (0, 0, 0.04), (420, 300, 0.06)]
        case .cheer: return [(523, 523, 0.08), (659, 659, 0.08), (784, 784, 0.14)]
        case .sad: return [(440, 420, 0.14), (330, 260, 0.24)]
        case .bye: return [(700, 250, 0.4)]
        }
    }

    /// A 16-bit mono WAV file.
    public func wav(rate: Int = 22050) -> Data {
        var samples: [Int16] = []
        for (from, to, seconds) in notes {
            let count = Int(seconds * Double(rate))
            var phase = 0.0
            for i in 0..<count {
                let progress = Double(i) / Double(count)
                phase += (from + (to - from) * progress) / Double(rate)
                let square = from == 0 ? 0.0 : (phase.truncatingRemainder(dividingBy: 1) < 0.5 ? 1.0 : -1.0)
                // Quick attack and a tail that fades, so notes do not click.
                let envelope = min(1, Double(i) / 100) * (1 - progress)
                samples.append(Int16(square * envelope * 5000))
            }
        }
        var data = Data()
        func text(_ s: String) { data.append(contentsOf: Array(s.utf8)) }
        func number<T: FixedWidthInteger>(_ v: T) {
            withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) }
        }
        text("RIFF"); number(UInt32(36 + samples.count * 2)); text("WAVEfmt ")
        number(UInt32(16)); number(UInt16(1)); number(UInt16(1))
        number(UInt32(rate)); number(UInt32(rate * 2)); number(UInt16(2)); number(UInt16(16))
        text("data"); number(UInt32(samples.count * 2))
        samples.forEach { number($0) }
        return data
    }
}
