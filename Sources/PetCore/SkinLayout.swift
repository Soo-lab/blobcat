/// Custom art is one horizontal PNG strip per state. Each frame is 24x20 pixels,
/// or a whole multiple of that (48x40, 72x60, ...).
public enum SkinLayout {
    /// Frame size and count for a strip of this size, or nil if it does not fit.
    public static func frames(width: Int, height: Int) -> (width: Int, height: Int, count: Int)? {
        guard height > 0, height % Sprite.height == 0 else { return nil }
        let frameWidth = height / Sprite.height * Sprite.width
        guard width > 0, width % frameWidth == 0 else { return nil }
        return (frameWidth, height, width / frameWidth)
    }

    /// States to try in order when a skin lacks a file for `state`.
    public static func candidates(for state: PetState) -> [PetState] {
        switch state {
        case .idle: return [.idle]
        case .falling, .landing: return [state, .dragged, .idle]
        case .celebrate: return [state, .happy, .idle]
        case .sulk: return [state, .worried, .idle]
        case .walk, .sleep, .happy, .worried, .dragged: return [state, .idle]
        }
    }
}
