import PetCore

func autoAnimatorTests() {
    for state in PetState.allCases {
        check(AutoAnimator.frames(for: state, from: PixelCanvas()).isEmpty, "empty drawing gives nothing")
    }
    for size in [1, 2] {
        var base = PixelCanvas(width: 24 * size, height: 20 * size)
        for y in 8 * size..<20 * size {
            for x in 6 * size..<18 * size { base[x, y] = 0xFF0000FF }
        }
        for state in PetState.allCases {
            let frames = AutoAnimator.frames(for: state, from: base)
            check(!frames.isEmpty, "\(state) has frames")
            check(frames.allSatisfy { $0.width == base.width && $0.height == base.height }, "\(state) size")
        }
        let idle = AutoAnimator.frames(for: .idle, from: base)
        check(idle.first == base && Set(idle.map(\.pixels)).count > 1, "idle starts as drawn and moves")
        check(idle.allSatisfy { frame in (0..<frame.width).contains { frame[$0, frame.height - 1] != 0 } },
              "feet stay on the floor")
    }
    // A drawing that fills the canvas must not be pushed off it.
    let full = PixelCanvas(width: 24, height: 20, pixels: Array(repeating: 0xFF, count: 480))
    for state in [PetState.walk, .happy] {
        check(AutoAnimator.frames(for: state, from: full).allSatisfy { frame in
            frame.pixels.filter { $0 != 0 }.count >= 400
        }, "\(state) keeps a full-size drawing visible")
    }
}
