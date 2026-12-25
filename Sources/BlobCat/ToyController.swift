import AppKit
import PetCore

/// A ball or a bed: its own small window, which can rest on the ground or on window tops.
final class ToyController {
    let kind: ToyKind
    private let panel: PetPanel
    private let view: PetView
    private var prop: Prop
    private let art: PixelCanvas
    private var turns: [Frame]
    private var rolled = 0.0
    private var scale: CGFloat
    private var timer: Timer?
    private var timerInterval = 0.0
    private var lastTick = ProcessInfo.processInfo.systemUptime
    private var trail: [(time: Double, origin: NSPoint)] = []
    private var isHidden = false
    private var bounds = PetBounds(minX: 0, maxX: 0, floor: 0)
    private var ledges: [Platforms.Window] = []
    private var ledgesReadAt = -Double.infinity
    private var riding: (id: UInt32, frame: CGRect)?
    var onClick: () -> Void = {}
    /// Seconds since the user last handled it.
    private var touchedAt = ProcessInfo.processInfo.systemUptime

    var centerX: Double { prop.centerX }
    var floorY: Double { prop.y }
    var isSettled: Bool { prop.isResting(on: bounds.floor) }
    var isFresh: Bool { ProcessInfo.processInfo.systemUptime - touchedAt < 25 }

    private var size: NSSize { NSSize(width: CGFloat(art.width) * scale, height: CGFloat(art.height) * scale) }

    init(kind: ToyKind, scale: CGFloat) {
        self.kind = kind
        self.scale = scale
        art = kind.art
        // The ball turns a quarter at a time as it rolls.
        var turned = art
        var all: [Frame] = []
        for _ in 0..<(kind == .ball ? 4 : 1) {
            all.append(Frame(image: ArtFile.image(turned), mirrored: false))
            turned = turned.rotated(clockwise: true)
        }
        turns = all

        let size = NSSize(width: CGFloat(art.width) * scale, height: CGFloat(art.height) * scale)
        panel = PetPanel(size: size)
        // The bed sits behind the pets so one can lie in it.
        if kind == .bed { panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue - 1) }
        view = PetView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view

        let area = NSScreen.main?.visibleFrame ?? .zero
        let x = Double.random(in: area.minX + 60...max(area.minX + 60, area.maxX - size.width - 60))
        prop = Prop(x: x, y: area.minY + 200, width: size.width,
                    bounciness: kind == .ball ? 0.65 : 0, friction: kind == .ball ? 0.8 : 12)

        view.onGrab = { [unowned self] in prop.grab(); riding = nil; touch(); tick() }
        view.onDrag = { [unowned self] origin in
            prop.drag(toX: origin.x, y: origin.y)
            panel.setFrameOrigin(origin)
            let now = ProcessInfo.processInfo.systemUptime
            trail = trail.filter { now - $0.time < 0.12 } + [(now, origin)]
        }
        view.onRelease = { [unowned self] in release() }
        view.onClick = { [unowned self] in
            touch()
            if kind == .ball { kick(velocityX: Double.random(in: -400...400), velocityY: 500) }
            onClick()
        }
        panel.orderFrontRegardless()
        tick()
    }

    private func touch() { touchedAt = ProcessInfo.processInfo.systemUptime }

    private func release() {
        let now = ProcessInfo.processInfo.systemUptime
        let recent = trail.filter { now - $0.time < 0.12 }
        trail = []
        var vx = 0.0, vy = 0.0
        if let first = recent.first, let last = recent.last, last.time - first.time > 0.01 {
            vx = (last.origin.x - first.origin.x) / (last.time - first.time)
            vy = (last.origin.y - first.origin.y) / (last.time - first.time)
        }
        ledgesReadAt = -.infinity
        _ = currentBounds(now: now)
        // Let go a little below a ledge and it still catches it.
        if vy <= 0, let ledge = Platforms.below(platforms(), centerX: prop.centerX, feet: prop.y + 40),
           ledge.top > prop.y {
            prop.carry(dx: 0, dy: ledge.top - prop.y)
        }
        prop.release(velocityX: vx, velocityY: vy)
        touch()
        tick()
    }

    func kick(velocityX: Double, velocityY: Double) {
        riding = nil
        prop.kick(velocityX: velocityX, velocityY: velocityY)
        tick()
    }

    func setScale(_ newScale: CGFloat) {
        scale = newScale
        prop.width = size.width
        panel.setContentSize(size)
        view.frame = NSRect(origin: .zero, size: size)
        tick()
    }

    func setHidden(_ hidden: Bool) {
        guard hidden != isHidden else { return }
        isHidden = hidden
        if hidden { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
    }

    func close() {
        timer?.invalidate()
        panel.orderOut(nil)
    }

    private func platforms() -> [Platforms.Platform] {
        guard PetController.habit("sitOnWindows") || PetController.habit("underTabs") else { return [] }
        return Platforms.visible(
            ledges, floor: bounds.floor, ceiling: bounds.ceiling, petWidth: size.width, petHeight: size.height,
            underTabs: PetController.habit("underTabs"), onTop: PetController.habit("sitOnWindows"))
    }

    private func currentBounds(now: Double) -> PetBounds {
        let center = NSPoint(x: prop.centerX, y: prop.y + size.height / 2)
        let screen = NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main
        let area = screen?.visibleFrame ?? .zero
        bounds = PetBounds(minX: area.minX, maxX: area.maxX, floor: area.minY, ceiling: area.maxY)
        if now - ledgesReadAt >= 2 {
            ledgesReadAt = now
            ledges = PetController.windows()
        }
        var result = bounds
        if let ledge = Platforms.below(platforms(), centerX: prop.centerX, feet: prop.y) {
            result.floor = ledge.top
        }
        return result
    }

    /// Moves with the window it is resting on.
    private func followWindow() {
        guard let current = riding else { return }
        guard let frame = PetController.frame(of: current.id) else {
            riding = nil
            ledgesReadAt = -.infinity
            return
        }
        let dx = frame.minX - current.frame.minX, dy = current.frame.minY - frame.minY
        if dx != 0 || dy != 0 {
            prop.carry(dx: dx, dy: dy)
            riding = (current.id, frame)
            ledgesReadAt = -.infinity
        }
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(now - lastTick, 0.1)
        lastTick = now

        followWindow()
        let area = currentBounds(now: now)
        let before = prop.x
        prop.tick(dt: dt, bounds: area)
        rolled += prop.x - before

        if prop.isResting(on: area.floor) && riding == nil,
           let ledge = Platforms.below(platforms(), centerX: prop.centerX, feet: prop.y),
           abs(ledge.top - prop.y) < 1, let frame = PetController.frame(of: ledge.id) {
            riding = (ledge.id, frame)
        } else if !prop.isResting(on: area.floor) {
            riding = nil
        }
        bounds.floor = area.floor

        let quarter = Double(size.width) * .pi / 4
        let frame = turns[((Int(rolled / quarter) % turns.count) + turns.count) % turns.count]
        view.layer?.contents = frame.image
        let origin = NSPoint(x: prop.x.rounded(), y: prop.y.rounded())
        if !prop.isHeld && panel.frame.origin != origin { panel.setFrameOrigin(origin) }

        let mouse = NSEvent.mouseLocation
        let solid = frame.isSolid(u: (mouse.x - panel.frame.minX) / panel.frame.width,
                                  v: (panel.frame.maxY - mouse.y) / panel.frame.height)
        panel.ignoresMouseEvents = !(view.isPressed || solid)

        let moving = prop.isHeld || !prop.isResting(on: area.floor)
        let interval = isHidden ? 0.5 : moving ? 1.0 / 30 : 1.0 / 10
        if interval != timerInterval {
            timerInterval = interval
            timer?.invalidate()
            let next = Timer(timeInterval: interval, repeats: true) { [unowned self] _ in tick() }
            next.tolerance = interval / 4
            RunLoop.main.add(next, forMode: .common)
            timer = next
        }
    }
}
