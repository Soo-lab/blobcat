import PetCore

func clingTests() {
    let area = PetBounds(minX: 0, maxX: 1000, floor: 0, ceiling: 800)
    func run(_ pet: inout PetModel, _ seconds: Double) {
        for _ in 0..<Int(seconds * 60) { pet.tick(dt: 1.0 / 60, bounds: area) }
    }
    for side in [Cling.left, .right] {
        var pet = PetModel(x: 400, y: 0, width: 96, random: { 0.5 })
        pet.go(to: side, bounds: area)
        run(&pet, 6)
        check(pet.cling == side && pet.y > 0, "\(side): walks over and climbs")
        check(pet.x == (side == .left ? 0 : 920), "\(side): flat against the edge")
        check(!pet.isSociable, "\(side): busy")
        run(&pet, 30)
        check(pet.cling == nil && pet.y == 0, "\(side): lets go and lands")
    }
    var pet = PetModel(x: 400, y: 0, width: 96, random: { 0.5 })
    pet.go(to: .left, bounds: area)
    run(&pet, 6)
    pet.grab()
    check(pet.cling == nil && pet.state == .dragged, "can be pulled off")

    var canvas = PixelCanvas(width: 3, height: 2)
    canvas[0, 1] = 1                                   // bottom left
    check(canvas.rotated(clockwise: true)[0, 0] == 1, "feet go to the left wall")
    check(canvas.rotated(clockwise: false)[1, 2] == 1, "feet go to the right wall")
}
