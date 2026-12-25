import PetCore

func propTests() {
    let area = PetBounds(minX: 0, maxX: 1000, floor: 0)
    func run(_ prop: inout Prop, _ seconds: Double, _ bounds: PetBounds = PetBounds(minX: 0, maxX: 1000, floor: 0)) {
        for _ in 0..<Int(seconds * 60) { prop.tick(dt: 1.0 / 60, bounds: bounds) }
    }
    var ball = Prop(x: 100, y: 400, width: 40, bounciness: 0.65, friction: 0.8)
    var bounced = false
    for _ in 0..<600 {
        ball.tick(dt: 1.0 / 60, bounds: area)
        if ball.velocityY > 0 { bounced = true }
    }
    check(bounced && ball.isResting(on: 0), "ball bounces then rests")
    ball.kick(velocityX: 900, velocityY: 300)
    run(&ball, 10)
    check(ball.x >= 0 && ball.x <= 960 && ball.isResting(on: 0), "kicked ball stays on screen and stops")

    var bed = Prop(x: 100, y: 500, width: 128, bounciness: 0, friction: 12)
    run(&bed, 2, PetBounds(minX: 0, maxX: 1000, floor: 300))
    check(bed.isResting(on: 300), "bed lands on a ledge without bouncing")
    bed.carry(dx: 30, dy: 0)
    check(bed.x == 130, "carried by its window")
    run(&bed, 2)
    check(bed.isResting(on: 0), "falls when the ledge goes")

    for kind in ToyKind.allCases {
        check(kind.art.pixels.contains { $0 != 0 }, "\(kind) has art")
    }
    var pet = PetModel(x: 0, y: 0, width: 96, random: { 0.5 })
    pet.nap(for: 5)
    check(pet.state == .sleep, "naps")
    for _ in 0..<360 { pet.tick(dt: 1.0 / 60, bounds: area) }
    check(pet.state != .sleep, "wakes")
}
