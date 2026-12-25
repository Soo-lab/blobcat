import PetCore

func canvasTests() {
    let red: UInt32 = 0xFF0000FF, blue: UInt32 = 0x0000FFFF

    var canvas = PixelCanvas(width: 6, height: 6)
    canvas.line(from: (0, 0), to: (5, 5), color: red)
    check((0..<6).allSatisfy { canvas[$0, $0] == red }, "diagonal line has no gaps")
    canvas[-1, 0] = red
    canvas[6, 0] = red
    check(canvas[-1, 0] == 0 && canvas[6, 0] == 0, "off-canvas writes ignored")

    canvas.fill(x: 5, y: 0, color: blue)
    check(canvas[1, 0] == blue && canvas[5, 4] == blue, "fill covers its region")
    check(canvas[0, 5] == 0, "fill does not leak through a diagonal")
    canvas.fill(x: 5, y: 0, color: blue)     // same color must terminate

    var other = PixelCanvas(width: 6, height: 6)
    other[2, 3] = red
    let strip = PixelCanvas.strip([canvas, other])
    check(strip.width == 12 && strip.split(into: 2) == [canvas, other], "strip round trip")

    var draft = ArtDraft(frames: [PixelCanvas()])
    check(!draft.isDirty && !draft.canUndo, "new draft is clean")
    draft.checkpoint()
    draft.edit { $0[0, 0] = red }
    check(draft.isDirty, "edit makes it dirty")
    draft.undo()
    check(!draft.isDirty && draft.canRedo, "undo restores")
    draft.redo()
    check(draft.current[0, 0] == red, "redo reapplies")
    draft.duplicateFrame()
    check(draft.frames.count == 2 && draft.index == 1 && draft.current[0, 0] == red, "duplicate")
    draft.deleteFrame()
    draft.deleteFrame()
    check(draft.frames.count == 1 && draft.index == 0, "last frame cannot be deleted")
    var big = PixelCanvas(width: 48, height: 40)
    big[47, 39] = blue
    draft.setFrame(big, at: 0)
    check(draft.current == big, "larger art replaces the frame")
    draft.setFrame(PixelCanvas(), at: 0)
    check(draft.current.width == 48, "smaller art is scaled up, frames stay one size")
    draft.markSaved()
    check(!draft.isDirty, "saved draft is clean")
}
