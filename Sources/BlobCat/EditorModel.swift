import SwiftUI
import PetCore

enum TextEngine: String, CaseIterable, Identifiable {
    case words = "Word rules", apple = "Apple AI"
    var id: Self { self }
}

enum Tool: String, CaseIterable, Identifiable {
    case pencil = "Pencil", eraser = "Eraser", fill = "Fill", picker = "Pick"
    var id: Self { self }
    var icon: String {
        switch self {
        case .pencil: return "pencil"
        case .eraser: return "eraser"
        case .fill: return "drop.fill"
        case .picker: return "eyedropper"
        }
    }
    var key: KeyEquivalent {
        switch self {
        case .pencil: return "p"
        case .eraser: return "e"
        case .fill: return "f"
        case .picker: return "i"
        }
    }
}

final class EditorModel: ObservableObject {
    @Published var state: PetState = .idle { didSet { load(state) } }
    @Published private(set) var drafts: [PetState: ArtDraft] = [:]
    @Published var tool: Tool = .pencil
    @Published var color = HSB(rgba: 0xCBA6F7FF)
    @Published private(set) var status = ""
    @Published var prompt = ""
    @Published var engine: TextEngine = .words
    @Published private(set) var isGenerating = false

    /// Tells the pet to reload its art.
    private let onChange: () -> Void
    private var lastPoint: (x: Int, y: Int)?

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
        load(state)
    }

    var draft: ArtDraft { drafts[state] ?? ArtDraft(frames: []) }
    var dirtyStates: [PetState] { PetState.allCases.filter { drafts[$0]?.isDirty == true } }

    func hasOwnFile(_ state: PetState) -> Bool {
        FileManager.default.fileExists(atPath: ArtFile.url(for: state).path)
    }

    /// Drafts survive switching states, so unsaved work is not lost.
    private func load(_ state: PetState) {
        lastPoint = nil
        let art = ArtFile.effective(state)
        if drafts[state]?.isDirty != true {
            drafts[state] = ArtDraft(frames: art.frames)
        }
        switch art.source {
        case nil: status = "Showing the built-in art."
        case state?: status = "Showing your saved art."
        case let other?: status = "No art of its own yet: the pet uses your “\(other)” art."
        }
    }

    func change(_ body: (inout ArtDraft) -> Void) {
        var copy = draft
        body(&copy)
        drafts[state] = copy
    }

    /// One mouse position during a click or drag, in canvas pixels.
    func stroke(x: Int, y: Int) {
        let starting = lastPoint == nil
        let previous = lastPoint ?? (x, y)
        lastPoint = (x, y)
        let paint = color.rgba
        switch tool {
        case .pencil, .eraser:
            let ink = tool == .eraser ? 0 : paint
            change { draft in
                if starting { draft.checkpoint() }
                draft.edit { $0.line(from: previous, to: (x, y), color: ink) }
            }
        case .fill:
            guard starting, draft.current.contains(x, y) else { return }
            change { draft in
                draft.checkpoint()
                draft.edit { $0.fill(x: x, y: y, color: paint) }
            }
        case .picker:
            let found = draft.current[x, y]
            if found != 0 { color = HSB(rgba: found) }
        }
    }

    func endStroke() {
        lastPoint = nil
        if tool == .picker { tool = .pencil }
    }

    @discardableResult
    func save(_ target: PetState? = nil) -> Bool {
        let target = target ?? state
        guard var saving = drafts[target] else { return true }
        do {
            try ArtFile.write(saving.frames, to: ArtFile.url(for: target))
        } catch {
            show("Could not save", error)
            return false
        }
        saving.markSaved()
        drafts[target] = saving
        status = "Saved. The pet is using it now."
        onChange()
        return true
    }

    func saveAll() -> Bool { dirtyStates.allSatisfy { save($0) } }

    func discardAll() {
        drafts = [:]
        load(state)
    }

    func importPNG() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.message = "Choose any picture, or a strip of frames side by side, for “\(state)”."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let art = try ArtFile.importImage(url)
            change { $0.replaceFrames(art.frames) }
            status = art.converted
                ? "Converted to one frame. Auto-Animate All makes the rest."
                : "Imported. Press Save to use it."
        } catch {
            show("Could not import", error)
        }
    }

    /// Replaces every state's frames with ones made from the current frame.
    /// Nothing is written until the user saves, and each state can be undone.
    func animateAll() {
        let base = draft.current
        for target in PetState.allCases {
            let frames = AutoAnimator.frames(for: target, from: base)
            guard !frames.isEmpty else {
                status = "Draw something on this frame first."
                return
            }
            var copy = drafts[target] ?? ArtDraft(frames: ArtFile.effective(target).frames)
            copy.replaceFrames(frames)
            drafts[target] = copy
        }
        status = "Made all animations. Check the previews, then press Save All."
    }

    /// Draws the description onto the current frame.
    @MainActor func drawFromText() {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isGenerating else { return }
        let target = state, index = draft.index
        switch engine {
        case .words:
            guard let result = TextArt.draw(text) else {
                status = "No words understood. Try “orange fox with a red scarf”."
                return
            }
            place(result.canvas, in: target, at: index)
            if !result.unknown.isEmpty {
                status = "Drawn. Ignored: \(result.unknown.joined(separator: ", "))."
            }
        case .apple:
            isGenerating = true
            status = "Generating on this Mac…"
            Task { @MainActor in
                defer { isGenerating = false }
                do {
                    place(try await AppleImage.generate(text), in: target, at: index)
                } catch {
                    status = error.localizedDescription
                }
            }
        }
    }

    /// Undoable, and goes to the frame that was selected when drawing was asked for.
    private func place(_ canvas: PixelCanvas, in target: PetState, at index: Int) {
        guard var copy = drafts[target] else { return }
        copy.setFrame(canvas, at: index)
        drafts[target] = copy
        status = "Drawn. Touch it up, then Auto-Animate All or Save."
    }

    func loadBuiltIn() {
        change { $0.replaceFrames(ArtFile.builtIn(state)) }
        status = "Loaded the built-in art. Press Save to use it."
    }

    /// Moves this state's file to the Trash, so it can be recovered.
    func removeSavedArt() {
        do {
            try FileManager.default.trashItem(at: ArtFile.url(for: state), resultingItemURL: nil)
        } catch {
            show("Could not remove the art", error)
            return
        }
        drafts[state] = nil
        load(state)
        onChange()
    }

    private func show(_ title: String, _ error: Error) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
}
