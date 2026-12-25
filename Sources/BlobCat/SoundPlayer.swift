import AppKit
import PetCore

/// Off unless turned on in the menu.
enum SoundPlayer {
    static var isOn: Bool {
        get { UserDefaults.standard.bool(forKey: "sounds") }
        set { UserDefaults.standard.set(newValue, forKey: "sounds") }
    }
    private static var cache: [Tone: NSSound] = [:]
    private static var lastPlayed: [Tone: Double] = [:]

    static func play(_ tone: Tone) {
        let now = ProcessInfo.processInfo.systemUptime
        // Several pets reacting at once should sound like one.
        guard isOn, now - (lastPlayed[tone] ?? -1) > 0.4 else { return }
        lastPlayed[tone] = now
        let sound = cache[tone] ?? NSSound(data: tone.wav())
        cache[tone] = sound
        sound?.play()
    }
}
