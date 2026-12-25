/// One editable frame. Pixels are 0xRRGGBBAA with straight alpha; 0 is empty. Row 0 is the top.
public struct PixelCanvas: Equatable {
    public let width: Int
    public let height: Int
    public private(set) var pixels: [UInt32]

    public init(width: Int = Sprite.width, height: Int = Sprite.height) {
        self.width = width
        self.height = height
        pixels = [UInt32](repeating: 0, count: width * height)
    }

    public init(width: Int, height: Int, pixels: [UInt32]) {
        precondition(pixels.count == width * height)
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    public func contains(_ x: Int, _ y: Int) -> Bool {
        (0..<width).contains(x) && (0..<height).contains(y)
    }

    /// Reading outside gives empty; writing outside does nothing.
    public subscript(x: Int, y: Int) -> UInt32 {
        get { contains(x, y) ? pixels[y * width + x] : 0 }
        set { if contains(x, y) { pixels[y * width + x] = newValue } }
    }

    /// Bresenham, so a fast mouse drag leaves no gaps.
    public mutating func line(from a: (x: Int, y: Int), to b: (x: Int, y: Int), color: UInt32) {
        var (x, y) = a
        let dx = abs(b.x - x), dy = -abs(b.y - y)
        let sx = x < b.x ? 1 : -1, sy = y < b.y ? 1 : -1
        var error = dx + dy
        while true {
            self[x, y] = color
            if x == b.x && y == b.y { return }
            let twice = 2 * error
            if twice >= dy { error += dy; x += sx }
            if twice <= dx { error += dx; y += sy }
        }
    }

    /// Paint bucket: replaces the edge-connected area of one color.
    public mutating func fill(x: Int, y: Int, color: UInt32) {
        guard contains(x, y) else { return }
        let target = self[x, y]
        guard target != color else { return }
        var queue = [(x, y)]
        while let (cx, cy) = queue.popLast() {
            guard contains(cx, cy), self[cx, cy] == target else { continue }
            self[cx, cy] = color
            queue += [(cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)]
        }
    }

    /// Nearest-neighbour copy at another size.
    public func resized(width newWidth: Int, height newHeight: Int) -> PixelCanvas {
        var out = PixelCanvas(width: newWidth, height: newHeight)
        for y in 0..<newHeight {
            for x in 0..<newWidth { out[x, y] = self[x * width / newWidth, y * height / newHeight] }
        }
        return out
    }

    /// A quarter turn; width and height swap.
    public func rotated(clockwise: Bool) -> PixelCanvas {
        var out = PixelCanvas(width: height, height: width)
        for y in 0..<out.height {
            for x in 0..<out.width {
                out[x, y] = clockwise ? self[y, height - 1 - x] : self[width - 1 - y, x]
            }
        }
        return out
    }

    /// Lays equally sized frames side by side.
    public static func strip(_ frames: [PixelCanvas]) -> PixelCanvas {
        guard let first = frames.first else { return PixelCanvas() }
        var out = PixelCanvas(width: first.width * frames.count, height: first.height)
        for (i, frame) in frames.enumerated() {
            for y in 0..<first.height {
                for x in 0..<first.width { out[i * first.width + x, y] = frame[x, y] }
            }
        }
        return out
    }

    /// Cuts a strip back into `count` frames.
    public func split(into count: Int) -> [PixelCanvas] {
        let frameWidth = width / count
        return (0..<count).map { i in
            var frame = PixelCanvas(width: frameWidth, height: height)
            for y in 0..<height {
                for x in 0..<frameWidth { frame[x, y] = self[i * frameWidth + x, y] }
            }
            return frame
        }
    }
}

/// The frames of one state being edited, with undo and redo.
public struct ArtDraft {
    public private(set) var frames: [PixelCanvas]
    public private(set) var saved: [PixelCanvas]
    public var index = 0 { didSet { index = min(max(index, 0), frames.count - 1) } }
    private var undoStack: [[PixelCanvas]] = []
    private var redoStack: [[PixelCanvas]] = []

    public init(frames: [PixelCanvas]) {
        self.frames = frames.isEmpty ? [PixelCanvas()] : frames
        saved = self.frames
    }

    public var current: PixelCanvas { frames[index] }
    public var isDirty: Bool { frames != saved }
    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    /// Call once before a change (for a drag, once at its start).
    public mutating func checkpoint() {
        if undoStack.last != frames { undoStack.append(frames) }
        if undoStack.count > 100 { undoStack.removeFirst() }
        redoStack = []
    }

    public mutating func edit(_ change: (inout PixelCanvas) -> Void) { change(&frames[index]) }

    /// Copies the current frame and selects the copy.
    public mutating func duplicateFrame() {
        checkpoint()
        frames.insert(current, at: index + 1)
        index += 1
    }

    public mutating func deleteFrame() {
        guard frames.count > 1 else { return }
        checkpoint()
        frames.remove(at: index)
        index = min(index, frames.count - 1)
    }

    public mutating func keepOnlyCurrentFrame() {
        guard frames.count > 1 else { return }
        checkpoint()
        frames = [current]
        index = 0
    }

    public mutating func replaceFrames(_ new: [PixelCanvas]) {
        guard !new.isEmpty else { return }
        checkpoint()
        frames = new
        index = 0
    }

    /// Puts a drawing into one frame. All frames share a size, so whichever side is
    /// smaller is scaled up.
    public mutating func setFrame(_ canvas: PixelCanvas, at position: Int) {
        guard frames.indices.contains(position) else { return }
        checkpoint()
        let width = max(canvas.width, frames[0].width), height = max(canvas.height, frames[0].height)
        frames = frames.map { $0.resized(width: width, height: height) }
        frames[position] = canvas.resized(width: width, height: height)
    }

    public mutating func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(frames)
        frames = previous
        index = min(index, frames.count - 1)
    }

    public mutating func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(frames)
        frames = next
        index = min(index, frames.count - 1)
    }

    public mutating func markSaved() { saved = frames }
}
