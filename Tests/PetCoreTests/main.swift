import Foundation
import PetCore

var failures = 0
func check(_ condition: Bool, _ name: String, line: Int = #line) {
    if condition { return }
    failures += 1
    print("FAIL line \(line): \(name)")
}

let bounds = PetBounds(minX: 0, maxX: 1000, floor: 50)

func run(_ pet: inout PetModel, seconds: Double, in area: PetBounds = bounds) {
    for _ in 0..<Int(seconds * 60) { pet.tick(dt: 1.0 / 60, bounds: area) }
}

// Idle turns into walking, and walking moves the pet along the floor.
do {
    var pet = PetModel(x: 100, y: 50, width: 96, random: { 0.25 })
    check(pet.state == .idle, "starts idle")
    run(&pet, seconds: 2.5)
    check(pet.state == .walk, "walks after idling")
    check(pet.x > 100 && pet.y == 50, "moves right on the floor")
}

// Never leaves the screen; turns around at the edge.
do {
    var pet = PetModel(x: 890, y: 50, width: 96, random: { 0.25 })
    run(&pet, seconds: 2.5)
    check(pet.x <= 904, "stays inside right edge")
    check(!pet.facingRight, "turns at right edge")
}

// Drag, drop, fall, land, recover.
do {
    var pet = PetModel(x: 100, y: 50, width: 96, random: { 0.25 })
    pet.grab()
    pet.drag(toX: 300, y: 600)
    run(&pet, seconds: 1)
    check(pet.state == .dragged && pet.y == 600, "stays where held")
    pet.release()
    check(pet.state == .falling, "falls when released")
    run(&pet, seconds: 0.2)
    check(pet.y < 600 && pet.y > 50, "is falling")
    var landed = false
    for _ in 0..<120 {
        pet.tick(dt: 1.0 / 60, bounds: bounds)
        if pet.state == .landing { landed = true; break }
    }
    check(landed && pet.y == 50, "lands on the floor")
    run(&pet, seconds: 0.4)
    check(pet.state == .idle, "recovers to idle")
}

// Petting.
do {
    var pet = PetModel(x: 100, y: 50, width: 96, random: { 0.25 })
    pet.pet()
    check(pet.state == .happy, "happy when petted")
    run(&pet, seconds: 1.3)
    check(pet.state == .idle, "happiness wears off")
    pet.grab()
    pet.pet()
    check(pet.state == .dragged, "petting ignored while held")
}

// Dock hidden: floor drops, pet falls. Dock shown: pet is lifted onto it.
do {
    var pet = PetModel(x: 100, y: 50, width: 96, random: { 0.25 })
    let lower = PetBounds(minX: 0, maxX: 1000, floor: 0)
    pet.tick(dt: 1.0 / 60, bounds: lower)
    check(pet.state == .falling, "falls when floor drops")
    run(&pet, seconds: 1, in: lower)
    check(pet.y == 0, "reaches lower floor")
    pet.tick(dt: 1.0 / 60, bounds: bounds)
    check(pet.y == 50, "lifted when floor rises")
}

// Art: every state draws, and mirroring twice is a no-op.
for state in PetState.allCases {
    for frame in 0..<Sprite.frameCount(state) {
        let sprite = Sprite.make(state, frame: frame)
        check(sprite.pixels.contains { $0 != nil }, "\(state) draws something")
        check(sprite.mirrored().mirrored() == sprite, "mirror round trip")
    }
}

// Custom art strip sizes.
check(SkinLayout.frames(width: 96, height: 20)?.count == 4, "four frames")
check(SkinLayout.frames(width: 96, height: 40)?.count == 2, "double size frames")
check(SkinLayout.frames(width: 100, height: 20) == nil, "ragged width rejected")
check(SkinLayout.frames(width: 24, height: 19) == nil, "wrong height rejected")

animationTests()
reactionTests()
commandTests()
canvasTests()
autoAnimatorTests()
fullScreenTests()
textArtTests()
pixelatorTests()
socialTests()
outfitTests()
weatherTests()
effectTests()
pixelTextTests()
platformTests()
clingTests()

print(failures == 0 ? "All tests passed" : "\(failures) failure(s)")
exit(failures == 0 ? 0 : 1)
