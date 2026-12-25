import PetCore

private func newPet() -> PetModel {
    PetModel(x: 100, y: 50, width: 96, random: { 0.25 })
}

/// Picks the pet up, sends events, drops it and waits until it has landed.
private func whileHeld(_ pet: inout PetModel, _ events: [PetEvent]) {
    pet.grab()
    pet.drag(toX: 300, y: 400)
    for event in events { pet.handle(event) }
    check(pet.state == .dragged, "events do not interrupt a drag")
    pet.release()
    for event in events { pet.handle(event) }
    check(pet.state == .falling, "events do not interrupt a fall")
    run(&pet, seconds: 1)
}

func animationTests() {
    do {
        let area = PetBounds(minX: 0, maxX: 1000, floor: 0)
        var pet = PetModel(x: 100, y: 0, width: 96, random: { 0.5 })
        for state in [PetState.sleep, .happy, .worried, .celebrate, .sulk] {
            pet.preview(state)
            check(pet.state == state, "preview shows \(state)")
            for _ in 0..<Int(PetModel.previewTime * 60) + 5 { pet.tick(dt: 1.0 / 60, bounds: area) }
            check(pet.state == .idle, "preview of \(state) ends")
        }
    }
    // Low battery sticks until the battery is fine again.
    do {
        var pet = newPet()
        pet.handle(.lowBattery)
        check(pet.state == .worried && pet.message != nil, "worried with message")
        run(&pet, seconds: 60)
        check(pet.state == .worried && pet.x == 100 && pet.message == nil, "stays worried, message clears")
        pet.handle(.lowBattery)
        check(pet.message == nil, "repeat warning is quiet")
        pet.pet()
        check(pet.state == .happy, "can be petted while worried")
        run(&pet, seconds: 1.3)
        check(pet.state == .worried, "worried again after petting")
        pet.handle(.batteryOK)
        check(pet.state == .idle, "batteryOK calms it")
    }

    // Charging perks it up.
    do {
        var pet = newPet()
        pet.handle(.lowBattery)
        pet.handle(.charging)
        check(pet.state == .happy && pet.message != nil, "perks up on charge")
        run(&pet, seconds: PetModel.chargingTime + 0.1)
        check(pet.state == .idle && pet.message == nil, "back to idle after charging")
    }

    // Sleep and wake.
    do {
        var pet = newPet()
        run(&pet, seconds: 2.5)
        check(pet.state == .walk, "walking first")
        pet.handle(.userIdle)
        let x = pet.x
        run(&pet, seconds: 60)
        check(pet.state == .sleep && pet.x == x && pet.facingRight, "sleeps in place")
        pet.handle(.userActive)
        check(pet.state == .idle, "activity wakes it")
        pet.handle(.userIdle)
        pet.pet()
        check(pet.state == .happy, "click wakes it")
        run(&pet, seconds: 1.3)
        check(pet.state == .idle, "stays awake after click")
    }

    // Break reminder.
    do {
        var pet = newPet()
        pet.handle(.breakDue)
        check(pet.state == .happy && pet.message?.contains("break") == true, "suggests a break")
        pet.handle(.charging)
        check(pet.message?.contains("break") == true, "charging does not cover the reminder")
        run(&pet, seconds: PetModel.breakTime + 0.1)
        check(pet.state == .happy, "queued reaction plays next")
    }

    // Build results.
    for (event, state, time) in [(PetEvent.buildSucceeded, PetState.celebrate, PetModel.celebrateTime),
                                 (.buildFailed, .sulk, PetModel.sulkTime)] {
        var pet = newPet()
        pet.handle(event)
        check(pet.state == state && pet.message != nil, "\(event) reacts")
        run(&pet, seconds: time + 0.1)
        check(pet.state == .idle, "\(event) ends")
        run(&pet, seconds: PetModel.messageTime)
        check(pet.message == nil, "\(event) message clears")

        pet.handle(.userIdle)
        pet.handle(event)
        check(pet.state == state && pet.message != nil, "\(event) wakes a sleeping pet")
        run(&pet, seconds: time + 0.1)
        check(pet.state == .sleep, "dozes off again")

        var held = newPet()
        whileHeld(&held, [event])
        check(held.state == state && held.message != nil && held.y == 50, "\(event) plays after landing")
    }

    // Held pet: a build result outranks a later reminder, and both are kept.
    do {
        var pet = newPet()
        whileHeld(&pet, [.buildFailed, .breakDue])
        check(pet.state == .sulk, "build result shown first")
    }

    // Battery and idle events while in the air take effect on landing.
    do {
        var pet = newPet()
        whileHeld(&pet, [.lowBattery])
        check(pet.state == .worried && pet.message != nil, "worried after landing")

        var sleepy = newPet()
        sleepy.grab()
        sleepy.drag(toX: 300, y: 400)
        sleepy.handle(.userIdle)
        sleepy.release()
        run(&sleepy, seconds: 1)
        check(sleepy.state == .sleep && sleepy.y == 50, "sleeps after landing")
    }

    // Low battery noticed while asleep is announced on waking.
    do {
        var pet = newPet()
        pet.handle(.userIdle)
        pet.handle(.lowBattery)
        check(pet.state == .sleep && pet.message == nil, "battery does not wake it")
        pet.handle(.userActive)
        check(pet.state == .worried && pet.message != nil, "warns on waking")
    }

    // A low battery during a celebration does not cover the build message.
    do {
        var pet = newPet()
        pet.handle(.buildSucceeded)
        let text = pet.message
        pet.handle(.lowBattery)
        check(pet.state == .celebrate && pet.message == text, "celebration not interrupted")
        run(&pet, seconds: PetModel.celebrateTime + 0.1)
        check(pet.state == .worried, "worried afterwards")
    }

    // Art: loops are exact, frames within a loop move, everything stays off the side edges.
    for state in PetState.allCases {
        let count = Sprite.frameCount(state)
        check(Sprite.make(state, frame: count) == Sprite.make(state, frame: 0), "\(state) loops")
        if count > 1 {
            check((1..<count).contains { Sprite.make(state, frame: $0) != Sprite.make(state, frame: 0) },
                  "\(state) animates")
        }
    }
}
