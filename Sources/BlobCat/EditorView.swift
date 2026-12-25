import SwiftUI
import PetCore

struct EditorView: View {
    @ObservedObject var model: EditorModel
    @State private var confirmingRemove = false
    @State private var confirmingAnimate = false
    /// Single-letter tool shortcuts must not swallow typing in the description box.
    @FocusState private var typing: Bool

    private static let swatches: [UInt32] = [
        0x11111BFF, 0x1E1E2EFF, 0x585B70FF, 0xCDD6F4FF, 0xF5E0DCFF, 0xF5C2E7FF, 0xCBA6F7FF,
        0xB4BEFEFF, 0x89B4FAFF, 0x94E2D5FF, 0xA6E3A1FF, 0xF9E2AFFF, 0xFAB387FF, 0xF38BA8FF,
    ]

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            stateList
            VStack(spacing: 10) {
                textRow
                PixelGrid(model: model)
                    .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in typing = false })
                frameStrip
                Text(model.status).font(.callout).foregroundStyle(.secondary)
                Text("Draw the pet facing right. It is mirrored when walking left.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            sidebar
        }
        .padding(16)
        .fixedSize()
    }

    private var textRow: some View {
        HStack {
            TextField("Describe a pet, e.g. orange fox with a red scarf", text: $model.prompt)
                .textFieldStyle(.roundedBorder)
                .focused($typing)
                .onSubmit { model.drawFromText() }
            Picker("Method", selection: $model.engine) {
                ForEach(TextEngine.allCases) { Text($0.rawValue).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
            if model.isGenerating {
                ProgressView().controlSize(.small)
            }
            Button("Draw") { model.drawFromText() }
                .disabled(model.isGenerating || model.prompt.isEmpty)
        }
        .frame(width: PixelGrid.size.width)
    }

    private var stateList: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Animation").font(.headline)
            ForEach(PetState.allCases, id: \.self) { state in
                Button { model.state = state } label: {
                    HStack {
                        Text("\(state)".capitalized)
                        Spacer()
                        if model.drafts[state]?.isDirty == true {
                            Text("unsaved").font(.caption).foregroundStyle(.orange)
                        } else if model.hasOwnFile(state) {
                            Image(systemName: "checkmark")
                        }
                    }
                    .padding(.vertical, 4).padding(.horizontal, 8)
                    .background(model.state == state ? Color.accentColor.opacity(0.3) : .clear,
                                in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(width: 140)
    }

    private var frameStrip: some View {
        VStack(spacing: 6) {
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    ForEach(model.draft.frames.indices, id: \.self) { i in
                        Button { model.change { $0.index = i } } label: {
                            Thumbnail(canvas: model.draft.frames[i])
                                .padding(2)
                                .border(i == model.draft.index ? Color.accentColor : .gray.opacity(0.4), width: 2)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Frame \(i + 1)")
                    }
                }
                .padding(.bottom, 8)
            }
            .frame(width: PixelGrid.size.width)
            HStack {
                Text("Frame \(model.draft.index + 1) of \(model.draft.frames.count)")
                Spacer()
                Button("Duplicate") { model.change { $0.duplicateFrame() } }
                Button("Delete") { model.change { $0.deleteFrame() } }
                    .disabled(model.draft.frames.count == 1)
                Button("Keep Only This") { model.change { $0.keepOnlyCurrentFrame() } }
                    .disabled(model.draft.frames.count == 1)
            }
            .frame(width: PixelGrid.size.width)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) {
                ForEach(Tool.allCases) { tool in
                    Button { model.tool = tool } label: {
                        Image(systemName: tool.icon).frame(width: 24, height: 20)
                    }
                    .buttonStyle(.bordered)
                    .tint(model.tool == tool ? .accentColor : nil)
                    .keyboardShortcut(typing ? nil : KeyboardShortcut(tool.key, modifiers: []))
                    .help("\(tool.rawValue) (\(String(tool.key.character).uppercased()))")
                    .accessibilityLabel(tool.rawValue)
                }
            }
            Text("Tool: \(model.tool.rawValue)").font(.caption).foregroundStyle(.secondary)
            ColorWheel(color: $model.color)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(20), spacing: 3), count: 7), spacing: 3) {
                ForEach(Self.swatches, id: \.self) { swatch in
                    Button { model.color = HSB(rgba: swatch) } label: {
                        RoundedRectangle(cornerRadius: 3).fill(Color(rgba: swatch)).frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                Text("Preview")
                Spacer()
                Preview(frames: model.draft.frames, fps: Sprite.framesPerSecond(model.state))
            }
            HStack {
                Button("Undo") { model.change { $0.undo() } }
                    .keyboardShortcut("z").disabled(!model.draft.canUndo)
                Button("Redo") { model.change { $0.redo() } }
                    .keyboardShortcut("z", modifiers: [.command, .shift]).disabled(!model.draft.canRedo)
                Button("Clear") {
                    model.change { draft in
                        draft.checkpoint()
                        draft.edit { $0 = PixelCanvas(width: $0.width, height: $0.height) }
                    }
                }
            }
            Divider()
            Button("Auto-Animate All…") { confirmingAnimate = true }
                .help("Make every animation from the current frame")
            Button("Import Image…") { model.importPNG() }
            Button("Load Built-in Art") { model.loadBuiltIn() }
            Button("Remove Saved Art…") { confirmingRemove = true }
                .disabled(!model.hasOwnFile(model.state))
            Button("Save") { model.save() }
                .keyboardShortcut("s")
                .buttonStyle(.borderedProminent)
            Button("Save All") { _ = model.saveAll() }
                .disabled(model.dirtyStates.isEmpty)
        }
        .frame(width: 170)
        .confirmationDialog("Make all animations from this frame?", isPresented: $confirmingAnimate) {
            Button("Replace All Frames", role: .destructive) { model.animateAll() }
        } message: {
            Text("This replaces the frames of every animation, including this one. "
                + "Nothing is saved until you press Save All.")
        }
        .confirmationDialog("Move your “\(String(describing: model.state))” art to the Trash?", isPresented: $confirmingRemove) {
            Button("Move to Trash", role: .destructive) { model.removeSavedArt() }
        }
    }
}

/// The drawing surface: checkerboard for empty pixels, one cell per pixel.
private struct PixelGrid: View {
    static let size = CGSize(width: 480, height: 400)
    @ObservedObject var model: EditorModel

    var body: some View {
        let canvas = model.draft.current
        let cell = Self.size.width / CGFloat(canvas.width)
        Canvas { context, _ in
            for y in 0..<canvas.height {
                for x in 0..<canvas.width {
                    let rect = CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)
                    context.fill(Path(rect), with: .color(Color(white: (x + y) % 2 == 0 ? 0.55 : 0.62)))
                    if canvas[x, y] != 0 { context.fill(Path(rect), with: .color(Color(rgba: canvas[x, y]))) }
                }
            }
            var lines = Path()
            for x in 0...canvas.width {
                lines.move(to: CGPoint(x: CGFloat(x) * cell, y: 0))
                lines.addLine(to: CGPoint(x: CGFloat(x) * cell, y: Self.size.height))
            }
            for y in 0...canvas.height {
                lines.move(to: CGPoint(x: 0, y: CGFloat(y) * cell))
                lines.addLine(to: CGPoint(x: Self.size.width, y: CGFloat(y) * cell))
            }
            context.stroke(lines, with: .color(.black.opacity(0.25)), lineWidth: 0.5)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { drag in
                model.stroke(x: Int((drag.location.x / cell).rounded(.down)),
                             y: Int((drag.location.y / cell).rounded(.down)))
            }
            .onEnded { _ in model.endStroke() })
    }
}

private struct Thumbnail: View {
    let canvas: PixelCanvas
    var width: CGFloat = 48

    var body: some View {
        Image(decorative: ArtFile.image(canvas), scale: 1)
            .interpolation(.none)
            .resizable()
            .frame(width: width, height: width * CGFloat(canvas.height) / CGFloat(canvas.width))
    }
}

private struct Preview: View {
    let frames: [PixelCanvas]
    let fps: Double

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1 / fps)) { timeline in
            let tick = Int(timeline.date.timeIntervalSinceReferenceDate * fps)
            Thumbnail(canvas: frames[tick % frames.count], width: 96)
        }
    }
}
