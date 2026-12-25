import AppKit
import PetCore

/// Pixel-art speech bubble: its own panel, which the mouse passes straight through.
final class Bubble {
    /// Screen points per bubble pixel. 1.5 is a whole 3 pixels on a Retina display.
    private static let pixel: CGFloat = 1.5

    private lazy var panel: PetPanel = {
        let panel = PetPanel(size: NSSize(width: 10, height: 10))   // ignores the mouse
        let view = NSView()
        view.wantsLayer = true
        view.layer?.magnificationFilter = .nearest
        panel.contentView = view
        return panel
    }()

    private var shown: (text: String, pet: NSRect)?

    /// Called every tick. A nil `text` hides the bubble.
    func update(text: String?, above petFrame: NSRect) {
        guard let text else {
            if shown != nil {
                panel.orderOut(nil)
                shown = nil
            }
            return
        }
        if let shown, shown.text == text, shown.pet == petFrame { return }

        let center = NSPoint(x: petFrame.midX, y: petFrame.midY)
        let area = (NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main)?.visibleFrame ?? .zero
        var art = PixelText.bubble(text)
        var size = NSSize(width: CGFloat(art.width) * Self.pixel, height: CGFloat(art.height) * Self.pixel)
        var origin = NSPoint(x: petFrame.midX - size.width / 2, y: petFrame.maxY)
        if origin.y + size.height > area.maxY {             // no room: go below the pet
            art = PixelText.bubble(text, tailUp: true)
            origin.y = petFrame.minY - size.height
        }
        origin.x = min(max(origin.x, area.minX), area.maxX - size.width)
        origin.y = min(max(origin.y, area.minY), area.maxY - size.height)
        size = NSSize(width: CGFloat(art.width) * Self.pixel, height: CGFloat(art.height) * Self.pixel)

        panel.setFrame(NSRect(origin: NSPoint(x: origin.x.rounded(), y: origin.y.rounded()), size: size),
                       display: false)
        panel.contentView?.layer?.contents = ArtFile.image(art)
        if shown == nil { panel.orderFrontRegardless() }
        shown = (text, petFrame)
    }
}
