import Foundation
import PetCore

func platformTests() {
    func window(_ id: UInt32, _ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Platforms.Window {
        Platforms.Window(id: id, x: x, y: y, width: w, height: h)
    }
    func tops(_ windows: [Platforms.Window]) -> [Platforms.Platform] {
        Platforms.visible(windows, floor: 0, ceiling: 1000, petWidth: 96, petHeight: 80)
    }
    let back = window(2, 100, 100, 600, 300)
    check(tops([back]) == [.init(id: 2, minX: 100, maxX: 700, top: 400)], "window top is a platform")
    let cut = tops([window(1, 300, 200, 200, 400), back]).filter { $0.id == 2 }
    check(cut.map(\.minX) == [100, 500] && cut.map(\.maxX) == [300, 700], "front window hides part of it")
    check(tops([window(1, 0, 0, 800, 990)]).map(\.top) == [870], "tall window: stand under its tabs")
    check(Platforms.visible([window(1, 0, 0, 800, 990)], floor: 0, ceiling: 1000, petWidth: 96,
                            petHeight: 80, underTabs: false).isEmpty, "unless switched off")

    let platforms = tops([back])
    check(Platforms.below(platforms, centerX: 200, feet: 500)?.id == 2, "lands from above")
    check(Platforms.below(platforms, centerX: 200, feet: 300) == nil, "cannot land from below")

    let ledge = PetBounds(minX: 0, maxX: 1000, floor: 300)
    var pet = PetModel(x: 100, y: 300, width: 96, random: { 0.5 })
    let x = pet.x
    pet.ride(dx: 10, dy: 20)
    check(pet.x == x + 10 && pet.y == 320, "rides along with its window")
    pet.tick(dt: 1.0 / 60, bounds: ledge)
    check(pet.state == .falling, "falls if the ledge is lower")

    for tone in Tone.allCases {
        let data = tone.wav()
        check(data.count > 500 && data.starts(with: Array("RIFF".utf8)), "\(tone) is a WAV")
    }
    for (event, text) in [(PetEvent.gitCommit, "Committed!"), (.gitPush, "Pushing!"), (.gitMerge, "Merged!")] {
        var cat = PetModel(x: 0, y: 0, width: 96, random: { 0.5 })
        cat.handle(event)
        check(cat.message == text && PixelText.missing(in: text).isEmpty, "reacts to \(event)")
    }
}
