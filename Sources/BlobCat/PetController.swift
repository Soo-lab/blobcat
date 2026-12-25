import AppKit
import PetCore

/// Owns the window and drives the model from a timer.
final class PetController {
    /// Screen points per sprite pixel.
    private(set) var scale: CGFloat = {
        let saved = UserDefaults.standard.double(forKey: "scale")
        return saved >= 2 ? CGFloat(saved) : 4
    }()
    private(set) var isHidden = false
    /// True while the pet's display is showing something full screen.
    private var inFullScreen = false
    var isVisible: Bool { !isHidden && !inFullScreen }
    var isMuted = UserDefaults.standard.bool(forKey: "muted") {
        didSet { UserDefaults.standard.set(isMuted, forKey: "muted") }
    }
    private let skin: Skin
    /// Only the first pet speaks, so several pets do not repeat every message.
    private let isFirst: Bool
    let id = UUID()
    var onLeft: () -> Void = {}
    /// Recent drag positions, for working out how hard the pet was thrown.
    /// The window the pet is sitting on.
    private var perch: (platform: Platforms.Platform, frame: CGRect)?
    private var ledges: [Platforms.Window] = []
    private var platforms: [Platforms.Platform] = []
    /// Set while getting down, so the pet does not land straight back.
    private var leftWindow: UInt32?
    /// Where to go once down from a ledge. Ledges are ignored until then.
    private var afterClimbDown: Cling?
    private var nextMove = ProcessInfo.processInfo.systemUptime + Double.random(in: 15...40)
    private var heard: (effect: Effect?, state: PetState, message: String?) = (nil, .idle, nil)
    var isPerched: Bool { perch != nil }
    private var drawnCling: Cling?
    private var drawnOutfit: Outfit?
    private let badge = WeatherBadge()
    static var tryWeather: Weather?
    private var shownWeather: Weather? { Self.tryWeather ?? WeatherService.shared.latest?.weather }
    private var shake = ShakeDetector()
    /// Chosen in the menu to try one on; not saved.
    static var tryOutfit: Outfit?
    private static var dated: (at: Double, outfit: Outfit?) = (-.infinity, nil)

    static func outfit(now: Double) -> Outfit? {
        if let tryOutfit { return tryOutfit }
        guard habit("outfits") else { return nil }
        if now - dated.at >= 60 { dated = (now, Outfit.on(Date())) }
        return dated.outfit
    }
    private var ground = PetBounds(minX: 0, maxX: 0, floor: 0)
    var sitsOnWindows = UserDefaults.standard.object(forKey: "sitOnWindows") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(sitsOnWindows, forKey: "sitOnWindows")
            fullScreenCheckedAt = -.infinity
            if !sitsOnWindows { perch = nil }
        }
    }

    /// On unless switched off in the menu.
    static func habit(_ key: String) -> Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }

    /// The panel is turned on its side while the pet climbs.
    private var panelSize: NSSize {
        model.cling == .left || model.cling == .right ? NSSize(width: size.height, height: size.width) : size
    }
    private var trail: [(time: Double, origin: NSPoint)] = []
    private var spaceObserver: NSObjectProtocol?
    private let bubble = Bubble()
    private let panel: PetPanel
    private let view: PetView
    private var model: PetModel
    private var timer: Timer?
    private var timerInterval = 0.0
    private var lastTick = ProcessInfo.processInfo.systemUptime
    private var animationTime = 0.0
    private var drawn: (state: PetState, frame: Int, right: Bool)?
    private var current: Frame?
    /// Asking AppKit for screen geometry on every tick is wasteful, so cache it.
    private var screens: [(frame: NSRect, visible: NSRect)] = []
    private var screensReadAt = -Double.infinity
    private var fullScreenCheckedAt = -Double.infinity

    private var size: NSSize {
        NSSize(width: CGFloat(Sprite.width) * scale, height: CGFloat(Sprite.height) * scale)
    }

    init(skin: Skin, isFirst: Bool) {
        self.skin = skin
        self.isFirst = isFirst
        let saved = UserDefaults.standard.double(forKey: "scale")
        let initial = saved >= 2 ? CGFloat(saved) : 4
        let size = NSSize(width: CGFloat(Sprite.width) * initial, height: CGFloat(Sprite.height) * initial)
        panel = PetPanel(size: size)
        view = PetView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view

        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        // Extra pets drop in somewhere along the screen.
        let x = isFirst ? screen.midX - size.width / 2
            : Double.random(in: screen.minX...max(screen.minX, screen.maxX - size.width))
        model = PetModel(x: x, y: screen.minY + (isFirst ? 0 : 160), width: size.width)
        model.appear()

        view.onGrab = { [unowned self] in model.grab(); tick() }
        view.onDrag = { [unowned self] origin in
            model.drag(toX: origin.x, y: origin.y)
            panel.setFrameOrigin(origin)
            let now = ProcessInfo.processInfo.systemUptime
            trail = trail.filter { now - $0.time < 0.12 } + [(now, origin)]
        }
        view.onRelease = { [unowned self] in
            let now = ProcessInfo.processInfo.systemUptime
            let recent = trail.filter { now - $0.time < 0.12 }
            trail = []
            fullScreenCheckedAt = -.infinity      // see where the windows are now
            if let first = recent.first, let last = recent.last, last.time - first.time > 0.01 {
                let dt = last.time - first.time
                model.release(velocityX: (last.origin.x - first.origin.x) / dt,
                              velocityY: (last.origin.y - first.origin.y) / dt)
            } else {
                model.release()
            }
            tick()
        }
        view.onHover = { [unowned self] in
            guard shake.add(x: NSEvent.mouseLocation.x, time: ProcessInfo.processInfo.systemUptime) else { return }
            model.shaken()
            SoundPlayer.play(.squeak)
            tick()
        }
        view.onClick = { [unowned self] in model.pet(); SoundPlayer.play(.squeak); tick() }
    }

    func start() {
        tick()
        updateVisibility()
        // Check at once on a space change instead of waiting for the next refresh.
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [unowned self] _ in
            fullScreenCheckedAt = -.infinity
            tick()
        }
    }

    func leave() {
        model.leave()
        tick()
    }

    func mourn(at x: Double) {
        model.mourn(at: x)
        tick()
    }

    func seek(snackAt x: Double) {
        model.seek(snackAt: x - size.width / 2)
        tick()
    }

    func eat() {
        model.eat()
        tick()
    }

    func exclaim(_ text: String) {
        model.exclaim(text)
        tick()
    }

    var isSeeking: Bool { model.isSeeking }
    var width: Double { size.width }
    var isFree: Bool { isVisible && model.isSociable }

    var centerX: Double { model.x + size.width / 2 }
    var floorY: Double { model.y }

    func close() {
        timer?.invalidate()
        if let spaceObserver { NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver) }
        bubble.update(text: nil, above: panel.frame)
        badge.update(nil, phase: 0, pixel: 1, beside: panel.frame)
        panel.orderOut(nil)
    }

    var peer: Social.Peer {
        Social.Peer(x: model.x, y: model.y, width: size.width, isFree: isVisible && model.isSociable,
                    heading: model.state == .walk ? (model.facingRight ? 1 : -1) : 0)
    }

    func bump(direction: Double) {
        model.bump(direction: direction)
        tick()
    }

    func join(_ part: Meeting.Part, at x: Double) {
        model.join(part, at: x)
        tick()
    }

    func walk(toward x: Double) {
        model.walk(toward: x)
        tick()
    }

    func handle(_ event: PetEvent) {
        model.handle(event)
        tick()
    }

    func preview(_ animation: PetState) {
        model.preview(animation)
        tick()
    }

    func setScale(_ newScale: CGFloat) {
        scale = newScale
        UserDefaults.standard.set(Double(newScale), forKey: "scale")
        model.width = size.width
        panel.setContentSize(size)
        view.frame = NSRect(origin: .zero, size: size)
        tick()
    }

    func setHidden(_ hidden: Bool) {
        isHidden = hidden
        updateVisibility()
        tick()
    }

    private func updateVisibility() {
        if isVisible {
            panel.orderFrontRegardless()
        } else {
            panel.orderOut(nil)
            bubble.update(text: nil, above: panel.frame)
            badge.update(nil, phase: 0, pixel: 1, beside: panel.frame)
        }
    }

    private static var listed: (at: Double, windows: [NSDictionary])?

    /// One window list serves every pet.
    private static func windowList(fresh: Bool) -> [NSDictionary]? {
        let now = ProcessInfo.processInfo.systemUptime
        if !fresh, let listed, now - listed.at < 2 { return listed.windows }
        // NSArray avoids converting every entry of every window into Swift values.
        guard let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as NSArray?
                as? [NSDictionary]
        else { return nil }
        listed = (now, windows)
        return windows
    }

    /// Needs no permission: owner, layer and bounds are public, window titles are not read.
    private func detectFullScreen(fresh: Bool) {
        let center = NSPoint(x: model.x + size.width / 2, y: model.y + size.height / 2)
        guard let primary = NSScreen.screens.first,
              let frame = (screens.first { $0.frame.contains(center) } ?? screens.first)?.frame,
              let list = Self.windowList(fresh: fresh)
        else { return }
        let own = ProcessInfo.processInfo.processIdentifier
        let windows: [FullScreen.Window] = list.compactMap { info in
            guard let layer = info[kCGWindowLayer] as? Int else { return nil }
            // Only ordinary windows and the wallpaper affect the answer.
            let owner = info[kCGWindowOwnerName] as? String ?? ""
            guard layer == 0 || owner == "Wallpaper",
                  info[kCGWindowOwnerPID] as? Int32 != own,
                  let dictionary = info[kCGWindowBounds] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dictionary)
            else { return nil }
            return FullScreen.Window(
                owner: owner, layer: layer,
                x: bounds.minX, y: bounds.minY, width: bounds.width, height: bounds.height)
        }
        ledges = Self.ledges(in: list, primaryTop: primary.frame.maxY)
        let active = FullScreen.isActive(
            screenX: frame.minX, screenY: primary.frame.maxY - frame.maxY,
            width: frame.width, height: frame.height, windows: windows)
        if active != inFullScreen {
            inFullScreen = active
            updateVisibility()
        }
    }

    /// After the shared art changed.
    func redraw() {
        drawn = nil
        tick()
    }

    /// The screen under the pet, else the main one.
    private func currentBounds(now: Double) -> PetBounds {
        if now - screensReadAt >= 1 {        // picks up Dock and display changes
            screensReadAt = now
            screens = NSScreen.screens.map { ($0.frame, $0.visibleFrame) }
        }
        let center = NSPoint(x: model.x + size.width / 2, y: model.y + size.height / 2)
        let area = (screens.first { $0.frame.contains(center) } ?? screens.first)?.visible ?? .zero
        ground = PetBounds(minX: area.minX, maxX: area.maxX, floor: area.minY, ceiling: area.maxY)
        // Listing windows is the costliest thing done while walking, so do it less often.
        // Ledges and the settings behind them only need working out as often.
        if now - fullScreenCheckedAt >= 2.5 {
            // Minus infinity means something just changed, so the shared list is too old.
            let forced = fullScreenCheckedAt == -.infinity
            fullScreenCheckedAt = now
            detectFullScreen(fresh: forced)
            platforms = Platforms.visible(ledges, floor: area.minY, ceiling: area.maxY,
                                          petWidth: size.width, petHeight: size.height,
                                          underTabs: Self.habit("underTabs"), onTop: sitsOnWindows)
        }
        if model.state == .dragged || model.state == .falling { perch = nil }
        followPerch()
        if let perch {
            return PetBounds(minX: perch.platform.minX, maxX: perch.platform.maxX,
                             floor: perch.platform.top, ceiling: area.maxY)
        }
        guard model.state == .falling, afterClimbDown == nil,
              let target = Platforms.below(platforms.filter { $0.id != leftWindow },
                                           // A pet let go a little below a ledge still catches it.
                                           centerX: centerX, feet: model.y + 40)
        else { return ground }
        return PetBounds(minX: area.minX, maxX: area.maxX, floor: target.top, ceiling: area.maxY)
    }

    /// Moves with the window underneath, and lets go if it closes or gets covered.
    private func followPerch() {
        guard var current = perch else { return }
        guard let frame = Self.frame(of: current.platform.id) else {
            perch = nil
            fullScreenCheckedAt = -.infinity
            return
        }
        // Window coordinates point down, the pet's point up.
        let dx = frame.minX - current.frame.minX, dy = current.frame.minY - frame.minY
        if dx != 0 || dy != 0 {
            model.ride(dx: dx, dy: dy)
            current.platform.minX += dx
            current.platform.maxX += dx
            current.platform.top += dy
            current.frame = frame
            perch = current
            fullScreenCheckedAt = -.infinity
        } else if !platforms.contains(where: {
            $0.id == current.platform.id && $0.minX <= centerX && centerX <= $0.maxX }) {
            perch = nil
        }
    }

    /// Other apps' ordinary windows, front to back, with y pointing up.
    private static func ledges(in list: [NSDictionary], primaryTop: Double) -> [Platforms.Window] {
        let own = ProcessInfo.processInfo.processIdentifier
        return list.compactMap { info in
            guard info[kCGWindowLayer] as? Int == 0, info[kCGWindowOwnerPID] as? Int32 != own,
                  info[kCGWindowAlpha] as? Double ?? 1 > 0.1,
                  let id = info[kCGWindowNumber] as? UInt32,
                  let dictionary = info[kCGWindowBounds] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dictionary)
            else { return nil }
            return Platforms.Window(id: id, x: bounds.minX, y: primaryTop - bounds.maxY,
                                    width: bounds.width, height: bounds.height)
        }
    }

    static func frame(of id: UInt32) -> CGRect? {
        guard let info = (CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as NSArray?
                as? [NSDictionary])?.first,
              info[kCGWindowIsOnscreen] as? Bool == true,
              let dictionary = info[kCGWindowBounds] as? NSDictionary
        else { return nil }
        return CGRect(dictionaryRepresentation: dictionary)
    }

    /// After a tick: take a seat on landing, and now and then get down or go climbing.
    private func updatePerch(now: Double) {
        if model.state == .dragged { afterClimbDown = nil }
        if model.state == .landing && afterClimbDown == nil {
            leftWindow = nil
            if perch == nil,
               let under = Platforms.below(platforms, centerX: centerX, feet: model.y),
               abs(under.top - model.y) < 1, let frame = Self.frame(of: under.id) {
                perch = (under, frame)
            }
        }
        if let side = afterClimbDown, model.y <= ground.floor + 0.5, model.isSociable {
            afterClimbDown = nil
            model.go(to: side, bounds: ground)
        }
        guard isVisible, now >= nextMove, model.isSociable, afterClimbDown == nil else { return }
        nextMove = now + Double.random(in: 20...60)
        if let current = perch {
            leftWindow = current.platform.id          // just lets itself drop
            perch = nil
        } else if Self.habit("climbEdges"), Double.random(in: 0..<1) < 0.25 {
            model.go(to: Bool.random() ? .left : .right, bounds: ground)
        }
    }

    /// From the menu: go and climb now.
    func go(to side: Cling) {
        guard model.isSociable else { return }
        if let current = perch {
            leftWindow = current.platform.id
            afterClimbDown = side
            perch = nil
        } else {
            model.go(to: side, bounds: ground)
        }
        tick()
    }

    private func makeSounds() {
        let now = (effect: model.effect, state: model.state, message: model.message)
        defer { heard = now }
        guard isVisible else { return }
        if now.effect != heard.effect {
            switch now.effect {
            case .spawn: SoundPlayer.play(.pop)
            case .farewell: SoundPlayer.play(.bye)
            case .bump: SoundPlayer.play(.thud)
            default: break
            }
        }
        if now.state != heard.state && !model.isLeaving {
            if now.state == .celebrate { SoundPlayer.play(.cheer) }
            if now.state == .sulk { SoundPlayer.play(.sad) }
        }
        if now.message == "Yum!" && heard.message != "Yum!" { SoundPlayer.play(.nom) }
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(now - lastTick, 0.25)     // no huge jump after system sleep
        lastTick = now

        let before = model.state
        model.tick(dt: dt, bounds: currentBounds(now: now))
        updatePerch(now: now)
        animationTime = model.state == before ? animationTime + dt : 0
        makeSounds()

        let frame = Int(animationTime * Sprite.framesPerSecond(model.state))
        let next = (state: model.state, frame: frame, right: model.facingRight)
        let outfit = Self.outfit(now: now)
        if let effect = model.effect {
            // Effects change every tick, so they are drawn afresh and not cached.
            let base = skin.frame(next.state, index: next.frame, facingRight: next.right)
            let canvas = ArtFile.canvas(base.image)
            let art = effect.apply(to: outfit?.dress(canvas) ?? canvas, time: model.effectTime)
            let frame = Frame(image: ArtFile.image(art), mirrored: false)
            current = frame
            view.layer?.contents = frame.image
            drawn = nil
        } else if drawn == nil || drawn! != next || drawnCling != model.cling || drawnOutfit != outfit {
            drawn = next
            var art = skin.frame(next.state, index: next.frame, facingRight: next.right)
            if let outfit {
                art = Frame(image: ArtFile.image(outfit.dress(ArtFile.canvas(art.image))), mirrored: false)
            }
            current = model.cling == nil ? art : turned(art)
            view.layer?.contents = current?.image
        }
        drawnCling = model.cling
        drawnOutfit = outfit
        if panel.frame.size != panelSize {
            panel.setContentSize(panelSize)
            view.frame = NSRect(origin: .zero, size: panelSize)
        }

        let origin = NSPoint(x: model.x.rounded(), y: model.y.rounded())
        if model.state != .dragged && panel.frame.origin != origin { panel.setFrameOrigin(origin) }

        let speaks = isFirst || model.isInteracting
        bubble.update(text: isMuted || !isVisible || !speaks ? nil : model.message, above: panel.frame)
        // Weather is the same for everyone, so only the first pet carries the card.
        let weather = isFirst && isVisible ? shownWeather : nil
        badge.update(weather, phase: weather?.isMoving == true ? Weather.phase(at: now) : 0,
                     pixel: max(2, (scale / 2).rounded()), beside: panel.frame)
        updateClickThrough()
        schedule()
        if model.hasLeft { onLeft() }
    }

    /// Feet towards whichever edge is being held.
    private func turned(_ frame: Frame) -> Frame {
        let art = ArtFile.canvas(frame.image)
        let out = art.rotated(clockwise: model.cling == .left)
        return Frame(image: ArtFile.image(out), mirrored: false)
    }

    /// Only opaque sprite pixels accept the mouse; everything else passes through.
    private func updateClickThrough() {
        if view.isPressed { panel.ignoresMouseEvents = false; return }
        let mouse = NSEvent.mouseLocation
        let u = (mouse.x - panel.frame.minX) / panel.frame.width
        let v = (panel.frame.maxY - mouse.y) / panel.frame.height
        let ignore = !(current?.isSolid(u: u, v: v) ?? false)
        if panel.ignoresMouseEvents != ignore { panel.ignoresMouseEvents = ignore }
    }

    /// 30 Hz in the air, 15 Hz walking, 10 Hz otherwise to stay cheap.
    private func schedule() {
        let interval: Double
        switch model.state {
        case _ where !isVisible: interval = 1.0 / 2
        case .falling, .dragged: interval = 1.0 / 30
        case _ where model.effect != nil: interval = 1.0 / 15
        case .walk: interval = 1.0 / 15
        case .sleep: interval = isFirst && shownWeather?.isMoving == true ? 1.0 / 10 : 1.0 / 5
        case .idle, .landing, .happy, .worried, .celebrate, .sulk, .greet: interval = 1.0 / 10
        }
        if interval == timerInterval { return }
        timerInterval = interval
        timer?.invalidate()
        let next = Timer(timeInterval: interval, repeats: true) { [unowned self] _ in tick() }
        next.tolerance = interval / 4
        RunLoop.main.add(next, forMode: .common)    // keep running while menus are open
        timer = next
    }
}
