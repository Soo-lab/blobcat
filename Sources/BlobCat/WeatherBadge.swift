import AppKit
import PetCore

/// The weather, on its own little card beside the pet, so it never looks like
/// part of an outfit. The mouse passes straight through it.
final class WeatherBadge {
    private lazy var panel: PetPanel = {
        let panel = PetPanel(size: NSSize(width: 10, height: 10))   // ignores the mouse
        let view = NSView()
        view.wantsLayer = true
        view.layer?.magnificationFilter = .nearest
        panel.contentView = view
        return panel
    }()

    private var shown: (weather: Weather, phase: Int, pet: NSRect)?

    /// Called every tick. A nil `weather` hides the card. `pixel` is screen points per card pixel.
    func update(_ weather: Weather?, phase: Int, pixel: CGFloat, beside petFrame: NSRect) {
        guard let weather else {
            if shown != nil {
                panel.orderOut(nil)
                shown = nil
            }
            return
        }
        if let shown, shown == (weather, phase, petFrame) { return }

        let size = NSSize(width: CGFloat(Weather.badgeWidth) * pixel, height: CGFloat(Weather.badgeHeight) * pixel)
        let center = NSPoint(x: petFrame.midX, y: petFrame.midY)
        let area = (NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main)?.visibleFrame ?? .zero
        // Upper left of the pet, or upper right at the edge of the screen.
        var origin = NSPoint(x: petFrame.minX - size.width, y: petFrame.maxY - size.height)
        if origin.x < area.minX { origin.x = petFrame.maxX }
        origin.y = min(origin.y, area.maxY - size.height)

        panel.setFrame(NSRect(origin: NSPoint(x: origin.x.rounded(), y: origin.y.rounded()), size: size),
                       display: false)
        panel.contentView?.layer?.contents = ArtFile.image(weather.badge(phase: phase))
        if shown == nil { panel.orderFrontRegardless() }
        shown = (weather, phase, petFrame)
    }
}
