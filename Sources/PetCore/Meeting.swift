/// The ways two pets can interact. They reuse the pet's animations, so any art works.
public enum Meeting: String, CaseIterable {
    case hello, chat, dance, highFive, squabble, nap, tag

    public struct Part: Equatable {
        public let state: PetState
        public let text: String
        public let facingRight: Bool
        public let duration: Double
        /// Walking speed multiplier.
        public let pace: Double
    }

    public var title: String { self == .highFive ? "High Five" : rawValue.capitalized }

    /// What the left and right pet each do.
    public var parts: (left: Part, right: Part) {
        func pair(_ state: PetState, _ left: String, _ right: String, _ duration: Double) -> (Part, Part) {
            (Part(state: state, text: left, facingRight: true, duration: duration, pace: 1),
             Part(state: state, text: right, facingRight: false, duration: duration, pace: 1))
        }
        switch self {
        case .hello: return pair(.greet, "♥", "♥", 2.5)
        case .chat: return pair(.idle, "Psst…", "Ooh!", 3.5)
        case .dance: return pair(.happy, "♪", "♫", 4)
        case .highFive: return pair(.celebrate, "High five!", "Yeah!", 2.5)
        case .squabble: return pair(.sulk, "Hmph!", "Humph!", 3)
        case .nap: return pair(.sleep, "zzz", "zzz", 7)
        case .tag:
            // Both run the same way; the one in front flees.
            return (Part(state: .walk, text: "Tag!", facingRight: true, duration: 4, pace: 2),
                    Part(state: .walk, text: "Eek!", facingRight: true, duration: 4, pace: 2.6))
        }
    }
}
