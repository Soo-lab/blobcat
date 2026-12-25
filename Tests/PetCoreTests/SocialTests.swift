import PetCore

func socialTests() {
    do {
        let walking = [Social.Peer(x: 100, y: 0, width: 96, isFree: true, heading: 1),
                       Social.Peer(x: 180, y: 0, width: 96, isFree: true, heading: -1)]
        var lucky = Social(random: { 0 })
        check(lucky.step(dt: 0.25, peers: walking) == .bump(left: 0, right: 1), "head-on can collide")
        var unlucky = Social(random: { 0.9 })
        check(unlucky.step(dt: 0.25, peers: walking) != .bump(left: 0, right: 1), "usually does not")

        let area = PetBounds(minX: 0, maxX: 1000, floor: 0)
        var pet = PetModel(x: 400, y: 0, width: 96, random: { 0.5 })
        pet.bump(direction: -1)
        check(pet.effect == .bump && pet.message == "Oof!", "impact shows")
        var dizzy = false
        for _ in 0..<600 {
            pet.tick(dt: 1.0 / 60, bounds: area)
            if pet.effect == .dizzy { dizzy = true }
        }
        check(dizzy && pet.x < 400 && pet.y == 0, "knocked back, dizzy, back on the floor")
    }
    func peer(_ x: Double, free: Bool = true) -> Social.Peer {
        Social.Peer(x: x, y: 0, width: 96, isFree: free)
    }
    var social = Social()
    guard case let .meet(_, left, leftX, right, rightX)? = social.step(dt: 0.25, peers: [peer(150), peer(100)])
    else { return check(false, "neighbours greet") }
    check(left == 1 && right == 0, "ordered left to right")
    check(rightX - leftX >= 76, "not on top of each other")
    check(social.step(dt: 0.25, peers: [peer(100), peer(150)]) == nil, "rests after greeting")

    social = Social()
    check(social.step(dt: 0.25, peers: [peer(100), peer(150, free: false)]) == nil, "busy pets are left alone")
    check(social.step(dt: 0.25, peers: [peer(0)]) == nil, "one pet has nobody to meet")
    social.callTogether()
    check(social.step(dt: 0.25, peers: [peer(0), peer(800)]) == .visit(pet: 0, targetX: 800), "call starts a visit")

    let area = PetBounds(minX: 0, maxX: 1000, floor: 0)
    var pet = PetModel(x: 100, y: 0, width: 96, random: { 0.5 })
    pet.walk(toward: 500)
    check(pet.state == .walk && pet.facingRight, "walks toward the other pet")
    pet.join(Meeting.hello.parts.right, at: 200)
    check(pet.state == .greet && pet.x == 200 && !pet.facingRight && pet.isInteracting, "greets")
    for _ in 0..<200 { pet.tick(dt: 1.0 / 60, bounds: area) }
    check(pet.state == .idle && !pet.isInteracting, "greeting ends")
    for meeting in Meeting.allCases {
        var one = PetModel(x: 100, y: 0, width: 96, random: { 0.5 })
        one.join(meeting.parts.left, at: 100)
        check(one.message != nil && one.isInteracting, "\(meeting) starts")
        for _ in 0..<600 { one.tick(dt: 1.0 / 60, bounds: area) }
        check(!one.isInteracting, "\(meeting) ends")
    }
    var asked = Social(random: { 0 })
    asked.callTogether(.nap)
    if case let .meet(meeting, _, _, _, _)? = asked.step(dt: 0.25, peers: [peer(100), peer(150)]) {
        check(meeting == .nap, "asked-for meeting is played")
    } else { check(false, "asked-for meeting happens") }
    pet.grab()
    pet.join(Meeting.hello.parts.left, at: 0)
    check(pet.state == .dragged, "a held pet does not greet")
}
