import AppKit
import PetCore

/// A borderless panel that can never take keyboard focus.
final class PetPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(size: NSSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    }
}

final class PetView: NSView {
    var onGrab: () -> Void = {}
    /// New window origin, in screen coordinates.
    var onDrag: (NSPoint) -> Void = { _ in }
    var onRelease: () -> Void = {}
    var onClick: () -> Void = {}
    /// The mouse moving over the pet with no button down.
    var onHover: () -> Void = {}
    private(set) var isPressed = false

    private var pressPoint = NSPoint.zero
    private var grabOffset = NSPoint.zero
    private var dragging = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.magnificationFilter = .nearest
        layer?.contentsGravity = .resize
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        // Always active: the app never has focus.
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    override func mouseMoved(with event: NSEvent) { onHover() }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        isPressed = true
        dragging = false
        pressPoint = NSEvent.mouseLocation
        grabOffset = NSPoint(x: pressPoint.x - window.frame.minX, y: pressPoint.y - window.frame.minY)
    }

    override func mouseDragged(with event: NSEvent) {
        guard isPressed else { return }
        let mouse = NSEvent.mouseLocation
        if !dragging && hypot(mouse.x - pressPoint.x, mouse.y - pressPoint.y) > 3 {
            dragging = true
            onGrab()
        }
        if dragging { onDrag(NSPoint(x: mouse.x - grabOffset.x, y: mouse.y - grabOffset.y)) }
    }

    override func mouseUp(with event: NSEvent) {
        guard isPressed else { return }
        isPressed = false
        if dragging { onRelease() } else { onClick() }
    }
}
