import Foundation
import PetCore

func outfitTests() {
    let utc = TimeZone(identifier: "UTC")!
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = utc
    func on(_ year: Int, _ month: Int, _ day: Int) -> Outfit? {
        Outfit.on(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!, timeZone: utc)
    }
    check(on(2026, 12, 24) == .christmas, "Christmas")
    check(on(2026, 12, 31) == .newYear, "New Year's Eve")
    check(on(2026, 11, 26) == .thanksgiving, "Thanksgiving")
    check(on(2027, 3, 28) == .easter, "Easter Sunday")
    check(on(2027, 2, 6) == .lunarNewYear, "Lunar New Year")
    check(on(2027, 3, 10) == .eid, "Eid")
    check(on(2026, 12, 5) == .hanukkah, "Hanukkah")
    check(on(2026, 11, 8) == .diwali, "Diwali beats the weekend")
    check(on(2027, 1, 9) == .weekend, "Saturday")
    check(on(2027, 1, 12) == nil, "ordinary Tuesday")

    var body = PixelCanvas(width: 24, height: 20)
    for y in 8..<20 { for x in 6..<18 { body[x, y] = 0x123456FF } }
    for outfit in Outfit.allCases {
        check(outfit.dress(body) != body, "\(outfit) is visible")
    }
    var sleeper = body
    for x in 17..<23 { sleeper[x, 1] = 0x89B4FAFF }        // a z floating above
    let dressedSleeper = Outfit.christmas.dress(sleeper), dressedBody = Outfit.christmas.dress(body)
    check((0..<20).allSatisfy { y in (0..<16).allSatisfy { dressedSleeper[$0, y] == dressedBody[$0, y] } },
          "a floating z does not lift the hat")
    let empty = PixelCanvas(width: 24, height: 20)
    check(Outfit.christmas.dress(empty) == empty, "nothing to dress")

    var shake = ShakeDetector()
    var time = 0.0
    func feed(_ positions: [Double]) -> Bool {
        var seen = false
        for x in positions {
            time += 0.05
            if shake.add(x: x, time: time) { seen = true }
        }
        return seen
    }
    check(!feed([0, 20, 40, 60, 80, 100]), "a straight pass is not a shake")
    time += 1
    check(!feed([0, 2, 0, 2, 0, 2, 0, 2]), "a tremble is not a shake")
    time += 1
    check(feed([0, 30, 0, 30, 0, 30, 0]), "a wiggle is")

    var pet = PetModel(x: 400, y: 0, width: 96, random: { 0.5 })
    pet.shaken()
    check(pet.state == .happy && pet.message == "Purr…", "first shake purrs")
    pet.shaken()
    check(pet.effect == .dizzy, "shaking on makes it dizzy")
}
