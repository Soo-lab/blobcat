import PetCore

func pixelTextTests() {
    let messages = ["Battery's low... plug me in?", "Charging! Yay!", "50 minutes! Time for a break?",
                    "Build passed! Woo!", "Build failed...", "I miss my friend…", "…?", "Good morning!", "Oof!", "Ouch!",
                    "Good afternoon!", "Good evening!", "Up late?", "Yum!", "Aww…", "Bye…"]
        + Meeting.allCases.flatMap { [$0.parts.left.text, $0.parts.right.text] }
    for message in messages {
        check(PixelText.missing(in: message).isEmpty, "font covers: \(message)")
        let art = PixelText.bubble(message)
        check(art.width <= 120 && art.pixels.contains { $0 != 0 }, "bubble draws: \(message)")
    }
}
