import PetCore

func effectTests() {
    let area = PetBounds(minX: 0, maxX: 1000, floor: 0)
    func run(_ pet: inout PetModel, _ seconds: Double) {
        for _ in 0..<Int(seconds * 60) { pet.tick(dt: 1.0 / 60, bounds: area) }
    }
    func pet() -> PetModel { PetModel(x: 400, y: 0, width: 96, random: { 0.5 }) }

    let art = Effect.spawn.apply(to: PixelCanvas.strip([Snack.cookie]), time: 5)
    check(art.pixels.contains { $0 != 0 }, "spawn ends visible")
    for effect in Effect.allCases {
        for step in 0...10 {
            let out = effect.apply(to: Snack.cookie, time: effect.duration * Double(step) / 10)
            check(out.width == 10 && out.height == 9, "\(effect) keeps the size")
        }
    }
    check(Effect.farewell.apply(to: Snack.cookie, time: 2.5).pixels.allSatisfy { $0 == 0 }, "farewell fades out")

    var new = pet()
    new.appear()
    check(new.effect == .spawn && !new.isSociable, "appearing")
    run(&new, 1)
    check(new.effect == nil, "spawn ends")

    var gone = pet()
    gone.leave()
    run(&gone, 1)
    gone.grab()
    gone.pet()
    check(gone.effect == .farewell && gone.state != .dragged && gone.y > 0, "leaving pet floats and ignores clicks")
    run(&gone, 2)
    check(gone.hasLeft, "gone")

    var friend = pet()
    friend.mourn(at: 600)
    check(friend.state == .walk && friend.facingRight, "goes to look")
    run(&friend, 6)
    check(friend.effect == .lonely && friend.message != nil, "then feels lonely")
    run(&friend, 9)
    check(friend.effect == nil, "gets over it")

    var thrown = pet()
    thrown.grab()
    thrown.drag(toX: 400, y: 300)
    thrown.release(velocityX: 900, velocityY: 700)
    var bounces = 0, dizzy = false, wasRising = true
    for _ in 0..<600 {
        let before = thrown.y
        thrown.tick(dt: 1.0 / 60, bounds: area)
        if thrown.y > before && !wasRising { bounces += 1 }
        wasRising = thrown.y > before
        check(thrown.x >= 0 && thrown.x <= 904 && thrown.y >= 0, "stays on screen")
        if thrown.effect == .dizzy { dizzy = true }
    }
    check(bounces >= 1 && dizzy, "bounces and ends up dizzy")

    var hungry = pet()
    hungry.seek(snackAt: 700)
    check(hungry.state == .walk && hungry.isSeeking, "runs for the snack")
    hungry.eat()
    check(hungry.state == .happy && !hungry.isSeeking, "eats")
}
