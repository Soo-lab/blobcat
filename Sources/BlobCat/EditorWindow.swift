import AppKit
import SwiftUI
import PetCore

/// The "Draw Art" window. Unlike the pet it is a normal window that takes the keyboard.
final class EditorWindowController: NSObject, NSWindowDelegate, NSApplicationDelegate {
    private let pet: PetController
    private var window: NSWindow?
    private var model: EditorModel?

    init(pet: PetController) {
        self.pet = pet
        super.init()
        NSApp.delegate = self
    }

    func show() {
        if window == nil {
            let model = EditorModel(onChange: { [unowned self] in pet.reloadSkin() })
            let window = NSWindow(contentViewController: NSHostingController(rootView: EditorView(model: model)))
            window.title = "BlobCat Art"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.model = model
            self.window = window
        }
        installEditMenu()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    /// An accessory app has no menu bar, but copy and paste still need these entries.
    private func installEditMenu() {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let main = NSMenu()
        let item = NSMenuItem()
        item.submenu = edit
        main.addItem(item)
        NSApp.mainMenu = main
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool { settleUnsaved() }

    /// Drop the views so the preview timer stops costing CPU.
    func windowWillClose(_ notification: Notification) {
        window?.contentViewController = nil
        window = nil
        model = nil
        NSApp.deactivate()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        settleUnsaved() ? .terminateNow : .terminateCancel
    }

    /// False if the user cancels, or saving fails.
    private func settleUnsaved() -> Bool {
        guard let model, !model.dirtyStates.isEmpty else { return true }
        let alert = NSAlert()
        alert.messageText = "Save your art?"
        alert.informativeText = "Unsaved: " + model.dirtyStates.map { "\($0)" }.joined(separator: ", ")
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Discard")
        NSApp.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertFirstButtonReturn: return model.saveAll()
        case .alertThirdButtonReturn:
            model.discardAll()
            return true
        default: return false
        }
    }
}

/// `--render-editor`: draws the editor into a PNG, for checking the layout.
func renderEditor(to path: String) throws {
    _ = NSApplication.shared
    let view = NSHostingView(rootView: EditorView(model: EditorModel(onChange: {})))
    view.frame = NSRect(origin: .zero, size: view.fittingSize)
    let window = NSWindow(contentRect: view.frame, styleMask: [.titled], backing: .buffered, defer: false)
    window.contentView = view
    window.appearance = NSAppearance(named: .aqua)
    window.setFrameOrigin(NSPoint(x: -20000, y: -20000))    // real window, off screen
    window.orderFrontRegardless()
    view.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(1.5))
    let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
    view.cacheDisplay(in: view.bounds, to: bitmap)
    try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}
