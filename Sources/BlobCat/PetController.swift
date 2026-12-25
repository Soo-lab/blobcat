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
    private var isVisible: Bool { !isHidden && !inFullScreen }
    var isMuted = UserDefaults.standard.bool(forKey: "muted") {
        didSet { UserDefaults.standard.set(isMuted, forKey: "muted") }
    }
    private let skin: Skin
    /// Only the first pet speaks, so several pets do not repeat every message.
    private let isFirst: Bool
    let id = UUID()
    var onLeft: () -> Void = {}
    /// Recent drag positions, for working out how hard the pet was thrown.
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
            if let first = recent.first, let last = recent.last, last.time - first.time > 0.01 {
                let dt = last.time - first.time
                model.release(velocityX: (last.origin.x - first.origin.x) / dt,
                              velocityY: (last.origin.y - first.origin.y) / dt)
            } else {
                model.release()
            }
            tick()
        }
        view.onClick = { [unowned self] in model.pet(); tick() }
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
    var centerX: Double { model.x + size.width / 2 }
    var floorY: Double { model.y }

    func close() {
        timer?.invalidate()
        if let spaceObserver { NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver) }
        bubble.update(text: nil, above: panel.frame)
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
        }
    }

    /// Needs no permission: owner, layer and bounds are public, window titles are not read.
    private func detectFullScreen() {
        let center = NSPoint(x: model.x + size.width / 2, y: model.y + size.height / 2)
        guard let primary = NSScreen.screens.first,
              let frame = (screens.first { $0.frame.contains(center) } ?? screens.first)?.frame,
              // NSArray avoids converting every entry of every window into Swift values.
              let list = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as NSArray?
                  as? [NSDictionary]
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
        // Listing windows is the costliest thing done while walking, so do it less often.
        if now - fullScreenCheckedAt >= 2.5 {
            fullScreenCheckedAt = now
            detectFullScreen()
        }
        let center = NSPoint(x: model.x + size.width / 2, y: model.y + size.height / 2)
        let area = (screens.first { $0.frame.contains(center) } ?? screens.first)?.visible ?? .zero
        return PetBounds(minX: area.minX, maxX: area.maxX, floor: area.minY)
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(now - lastTick, 0.25)     // no huge jump after system sleep
        lastTick = now

        let before = model.state
        model.tick(dt: dt, bounds: currentBounds(now: now))
        animationTime = model.state == before ? animationTime + dt : 0

        let frame = Int(animationTime * Sprite.framesPerSecond(model.state))
        let next = (state: model.state, frame: frame, right: model.facingRight)
        if let effect = model.effect {
            // Effects change every tick, so they are drawn afresh and not cached.
            let base = skin.frame(next.state, index: next.frame, facingRight: next.right)
            let art = effect.apply(to: ArtFile.canvas(base.image), time: model.effectTime)
            let frame = Frame(image: ArtFile.image(art), mirrored: false)
            current = frame
            view.layer?.contents = frame.image
            drawn = nil
        } else if drawn == nil || drawn! != next {
            drawn = next
            let art = skin.frame(next.state, index: next.frame, facingRight: next.right)
            current = art
            view.layer?.contents = art.image
        }

        let origin = NSPoint(x: model.x.rounded(), y: model.y.rounded())
        if model.state != .dragged && panel.frame.origin != origin { panel.setFrameOrigin(origin) }

        let speaks = isFirst || model.isInteracting
        bubble.update(text: isMuted || !isVisible || !speaks ? nil : model.message, above: panel.frame)
        updateClickThrough()
        schedule()
        if model.hasLeft { onLeft() }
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
        case .sleep: interval = 1.0 / 5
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
