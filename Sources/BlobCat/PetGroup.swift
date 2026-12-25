import AppKit
import PetCore

/// All the pets on screen. They share one set of art and one set of settings.
final class PetGroup {
    static let maxCount = 4

    let skin = Skin()
    private var pets: [PetController] = []
    private var social = Social()
    private var timer: Timer?
    private static let step = 0.25
    /// Removed pets still playing their farewell.
    private var leaving: [PetController] = []
    /// Pairs of pets that have interacted.
    private var friendships: Set<Set<UUID>> = []
    private var toys: [ToyKind: ToyController] = [:]
    /// The pet on its way to, or lying in, the bed.
    private var napper: PetController?
    private var hasSlept = false
    private var untilNap = 30.0
    private var untilPlay = 20.0
    private var kickRest = 0.0
    private var snack: (panel: PetPanel, x: Double, age: Double)?

    var count: Int { pets.count }
    var isHidden: Bool { pets[0].isHidden }
    var scale: CGFloat { pets[0].scale }
    var sitsOnWindows: Bool {
        get { pets[0].sitsOnWindows }
        set { pets.forEach { $0.sitsOnWindows = newValue } }
    }
    var isMuted: Bool {
        get { pets[0].isMuted }
        set { pets.forEach { $0.isMuted = newValue } }
    }

    init() {
        let saved = UserDefaults.standard.integer(forKey: "petCount")
        for _ in 0..<min(max(saved, 1), Self.maxCount) { spawn() }
        for kind in ToyKind.allCases where UserDefaults.standard.bool(forKey: "toy.\(kind.rawValue)") {
            toys[kind] = makeToy(kind)
        }
        updateTimer()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.pets.first?.exclaim(Self.hello()) }
    }

    func hasToy(_ kind: ToyKind) -> Bool { toys[kind] != nil }

    func toggle(_ kind: ToyKind) {
        if let toy = toys.removeValue(forKey: kind) {
            toy.close()
            if kind == .bed { leaveBed() }
        } else {
            toys[kind] = makeToy(kind)
        }
        UserDefaults.standard.set(toys[kind] != nil, forKey: "toy.\(kind.rawValue)")
        updateTimer()
    }

    private func makeToy(_ kind: ToyKind) -> ToyController {
        let toy = ToyController(kind: kind, scale: pets[0].scale)
        if kind == .bed { toy.onClick = { [unowned self] in napTime() } }
        return toy
    }

    /// Sends the nearest free pet on the bed's level to it.
    func napTime() {
        guard let bed = toys[.bed], napper == nil else { return }
        napper = pets.filter { $0.isFree && abs($0.floorY - bed.floorY) < 6 }
            .min { abs($0.centerX - bed.centerX) < abs($1.centerX - bed.centerX) }
        // Nobody free: try again shortly.
        if napper == nil { untilNap = 5 }
    }

    private func useToys() {
        let hidden = !pets[0].isVisible
        toys.values.forEach { $0.setHidden(hidden) }
        guard !hidden else { return }
        useBed()
        useBall()
    }

    private func useBed() {
        guard let bed = toys[.bed], bed.isSettled else { return leaveBed() }
        guard let pet = napper else {
            untilNap -= Self.step
            if untilNap <= 0 { napTime() }
            return
        }
        // Removed, or on another level than the bed.
        if !pets.contains(where: { $0 === pet }) || abs(pet.floorY - bed.floorY) >= 6 {
            leaveBed()
        } else if pet.isAsleep {
            hasSlept = true
        } else if hasSlept || !pet.isFree {
            leaveBed()                                  // woke up, or something else came up
        } else if abs(pet.centerX - bed.centerX) < 12 {
            pet.nap()
        } else {
            pet.walk(toward: bed.centerX - pet.width / 2)
        }
    }

    private func leaveBed() {
        if napper != nil { untilNap = Double.random(in: 45...100) }
        napper = nil
        hasSlept = false
    }

    private func useBall() {
        kickRest -= Self.step
        untilPlay -= Self.step
        guard let ball = toys[.ball] else { return }
        // Pets chase it for a while after you play with it, and now and then otherwise.
        let keen = ball.isFresh || untilPlay <= 0
        if untilPlay <= -8 { untilPlay = Double.random(in: 30...70) }
        for pet in pets where pet !== napper && pet.isFree && abs(pet.floorY - ball.floorY) < 12 {
            if abs(pet.centerX - ball.centerX) < pet.width * 0.45 {
                guard kickRest <= 0, keen else { continue }
                let away: Double = ball.centerX >= pet.centerX ? 1 : -1
                ball.kick(velocityX: away * .random(in: 250...450), velocityY: .random(in: 180...380))
                kickRest = 1.5
            } else if keen {
                pet.walk(toward: ball.centerX - pet.width / 2)
            }
        }
    }

    private static func hello() -> String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: return "Good morning!"
        case 12..<18: return "Good afternoon!"
        case 18..<23: return "Good evening!"
        default: return "Up late?"
        }
    }

    private func spawn() {
        let pet = PetController(skin: skin, isFirst: pets.isEmpty)
        if let first = pets.first, first.isHidden { pet.setHidden(true) }
        pets.append(pet)
        pet.start()
    }

    func add() {
        guard count < Self.maxCount else { return }
        spawn()
        changed()
    }

    func remove() {
        guard count > 1 || snack != nil || !toys.isEmpty else { return }
        let gone = pets.removeLast()
        leaving.append(gone)
        gone.onLeft = { [unowned self, unowned gone] in
            gone.close()
            // Released on the next turn: this is called from inside the pet's own tick.
            DispatchQueue.main.async { self.leaving.removeAll { $0 === gone } }
            gone.onLeft = {}
        }
        for friend in pets where friendships.contains([friend.id, gone.id]) { friend.mourn(at: gone.centerX) }
        friendships = friendships.filter { !$0.contains(gone.id) }
        gone.leave()
        changed()
    }

    /// Drops a cookie that free pets race for.
    func giveSnack() {
        guard snack == nil, !isHidden, let screen = NSScreen.main?.visibleFrame else { return }
        let size = NSSize(width: CGFloat(Snack.cookie.width) * scale, height: CGFloat(Snack.cookie.height) * scale)
        let panel = PetPanel(size: size)
        let view = NSView(frame: NSRect(origin: .zero, size: size))
        view.wantsLayer = true
        view.layer?.magnificationFilter = .nearest
        view.layer?.contents = ArtFile.image(Snack.cookie)
        panel.contentView = view
        let x = Double.random(in: screen.minX + 40...max(screen.minX + 40, screen.maxX - size.width - 40))
        panel.setFrameOrigin(NSPoint(x: x, y: screen.minY + 220))
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.6
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(NSRect(origin: NSPoint(x: x, y: screen.minY), size: size), display: true)
        }
        snack = (panel, x + size.width / 2, 0)
        updateTimer()
    }

    private func removeSnack() {
        snack?.panel.orderOut(nil)
        snack = nil
        updateTimer()
    }

    /// Returns true while there is a snack, which takes priority over meetings.
    private func feed() -> Bool {
        guard var current = snack else { return false }
        current.age += Self.step
        snack = current
        if current.age > 20 || isHidden {
            removeSnack()
            return false
        }
        guard current.age >= 0.75 else { return true }       // still falling
        if let winner = pets.first(where: { $0.isSeeking && abs($0.centerX - current.x) < 30 * Double(scale) / 4 }) {
            winner.eat()
            pets.filter { $0 !== winner && $0.isSeeking }.forEach { $0.exclaim("Aww…") }
            removeSnack()
            return false
        }
        pets.filter { !$0.isSeeking && !$0.isPerched }.forEach { $0.seek(snackAt: current.x) }
        return true
    }

    private func changed() {
        UserDefaults.standard.set(count, forKey: "petCount")
        social = Social()
        updateTimer()
    }

    func callTogether(_ meeting: Meeting? = nil) { social.callTogether(meeting) }

    func forceBump() { social.forceBump() }

    func go(to side: Cling) { pets.forEach { $0.go(to: side) } }

    func handle(_ event: PetEvent) { pets.forEach { $0.handle(event) } }
    func preview(_ animation: PetState) { pets.forEach { $0.preview(animation) } }
    func setScale(_ scale: CGFloat) {
        pets.forEach { $0.setScale(scale) }
        toys.values.forEach { $0.setScale(scale) }
    }
    func setHidden(_ hidden: Bool) {
        pets.forEach { $0.setHidden(hidden) }
        toys.values.forEach { $0.setHidden(hidden) }
    }

    func reloadSkin() {
        skin.reload()
        pets.forEach { $0.redraw() }
    }

    /// Only runs when there is someone to meet.
    private func updateTimer() {
        timer?.invalidate()
        timer = nil
        guard count > 1 else { return }
        let next = Timer(timeInterval: Self.step, repeats: true) { [unowned self] _ in meet() }
        next.tolerance = Self.step / 4
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    private func meet() {
        if feed() { return }
        useToys()
        if count < 2 { return }
        switch social.step(dt: Self.step, peers: pets.map(\.peer)) {
        case let .meet(meeting, left, leftX, right, rightX):
            pets[left].join(meeting.parts.left, at: leftX)
            pets[right].join(meeting.parts.right, at: rightX)
            friendships.insert([pets[left].id, pets[right].id])
        case let .bump(left, right):
            pets[left].bump(direction: -1)
            pets[right].bump(direction: 1)
            friendships.insert([pets[left].id, pets[right].id])
        case let .visit(pet, targetX):
            pets[pet].walk(toward: targetX)
        case nil:
            break
        }
    }
}
