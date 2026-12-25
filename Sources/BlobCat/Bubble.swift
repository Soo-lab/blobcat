import AppKit

/// Speech bubble above the pet: its own panel, which the mouse passes straight through.
final class Bubble {
    private static let maxTextWidth: CGFloat = 200
    private static let padding = NSSize(width: 10, height: 7)

    private lazy var label: NSTextField = {
        let label = NSTextField(wrappingLabelWithString: "")
        label.isSelectable = false
        label.alignment = .center
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.textColor = Bubble.color(0xCDD6F4)                    // text
        return label
    }()

    private lazy var panel: PetPanel = {
        let panel = PetPanel(size: NSSize(width: 10, height: 10))   // ignores the mouse
        let back = NSView()
        back.wantsLayer = true
        back.layer?.backgroundColor = Bubble.color(0x1E1E2E).cgColor   // base
        back.layer?.borderColor = Bubble.color(0xCBA6F7).cgColor       // mauve
        back.layer?.borderWidth = 2
        back.layer?.cornerRadius = 10
        back.addSubview(label)
        panel.contentView = back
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

        if shown?.text != text { resize(for: text) }
        move(to: petFrame)
        if shown == nil { panel.orderFrontRegardless() }
        shown = (text, petFrame)
    }

    private func resize(for text: String) {
        label.stringValue = text
        label.preferredMaxLayoutWidth = Self.maxTextWidth
        let fit = label.sizeThatFits(NSSize(width: Self.maxTextWidth, height: .greatestFiniteMagnitude))
        let inner = NSSize(width: ceil(fit.width), height: ceil(fit.height))
        label.frame = NSRect(origin: NSPoint(x: Self.padding.width, y: Self.padding.height), size: inner)
        panel.setContentSize(NSSize(width: inner.width + 2 * Self.padding.width,
                                    height: inner.height + 2 * Self.padding.height))
    }

    /// Centred above the pet, kept on its screen; below the pet if there is no room.
    private func move(to pet: NSRect) {
        let size = panel.frame.size
        var origin = NSPoint(x: pet.midX - size.width / 2, y: pet.maxY + 2)
        let center = NSPoint(x: pet.midX, y: pet.midY)
        if let area = (NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main)?.visibleFrame {
            if origin.y + size.height > area.maxY { origin.y = pet.minY - size.height - 2 }
            origin.x = min(max(origin.x, area.minX), area.maxX - size.width)
            origin.y = min(max(origin.y, area.minY), area.maxY - size.height)
        }
        panel.setFrameOrigin(NSPoint(x: origin.x.rounded(), y: origin.y.rounded()))
    }

    private static func color(_ rgb: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255,
                blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}
