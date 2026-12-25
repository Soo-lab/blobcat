import Foundation
import PetCore

func textArtTests() {
    check(TextArt.draw("") == nil, "empty prompt draws nothing")
    check(TextArt.draw("a the with and") == nil, "filler only draws nothing")
    check(TextArt.draw("zorble quux") == nil, "unknown only draws nothing")

    let names = ["cat", "dog", "bunny", "fox", "bear", "frog", "penguin", "panda", "mouse", "pig", "bird",
                 "ghost", "slime"]
    let images = names.compactMap { TextArt.draw($0)?.canvas }
    check(images.count == names.count, "every animal is understood")
    check(images.allSatisfy { $0.width == 24 && $0.height == 20 && $0.pixels.contains { $0 != 0 } },
          "every animal is a non-empty 24x20 frame")
    check(Set(images.map(\.pixels)).count == names.count, "every animal looks different")
    check(images.allSatisfy { image in (0..<48).allSatisfy { image.pixels[$0] == 0 } },
          "plain animals leave two empty rows on top")
    check(images.allSatisfy { image in (18 * 24..<20 * 24).contains { image.pixels[$0] != 0 } },
          "every animal reaches the ground")

    func pixels(_ prompt: String) -> [UInt32] { TextArt.draw(prompt)?.canvas.pixels ?? [] }
    check(pixels("rabbit") == pixels("bunny") && pixels("blob") == pixels("slime")
          && pixels("chick") == pixels("bird"), "synonyms match")
    check(pixels("A Grey CAT!") == pixels("gray cat"), "case, punctuation and spelling ignored")
    check(pixels("purple") == pixels("purple blob"), "a color alone draws a blob")

    let red: UInt32 = 0xF38BA8FF, white: UInt32 = 0xEFF1F5FF, black: UInt32 = 0x45475AFF
    let mixed = pixels("a black cat with a white belly and red scarf")
    check(mixed.filter { $0 == black }.count > 60, "color before the animal colors the body")
    check(mixed.filter { $0 == white }.count > 10 && mixed.contains(red), "color before a part colors it")
    check(!pixels("cat with red scarf").contains(black) && pixels("cat with red scarf").contains(0xCBA6F7FF),
          "a part color leaves the body alone")
    check(pixels("black and white cat") == pixels("black cat white belly"), "second loose color is the belly")

    for word in ["hat", "crown", "glasses", "bow", "scarf", "happy", "sleepy", "grumpy", "fat", "small", "tall"] {
        for name in names {
            check(pixels("\(word) \(name)") != pixels(name), "\(word) changes the \(name)")
        }
    }
    check(pixels("angry cat") == pixels("grumpy cat"), "angry is grumpy")

    let odd = TextArt.draw("a majestic cat with wings and wings")
    check(odd?.unknown == ["majestic", "wings"], "unknown words reported once, in order")
    check(pixels("fat tall small happy fox with hat scarf bow glasses")
          == pixels("fat tall small happy fox with hat scarf bow glasses"), "deterministic")
}
