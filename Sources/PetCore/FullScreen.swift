/// Decides from the on-screen window list whether a display is showing something full screen.
public enum FullScreen {
    public struct Window {
        public let owner: String
        public let layer: Int
        /// Top-left origin, as the window server reports it.
        public let x, y, width, height: Double

        public init(owner: String, layer: Int, x: Double, y: Double, width: Double, height: Double) {
            (self.owner, self.layer) = (owner, layer)
            (self.x, self.y, self.width, self.height) = (x, y, width, height)
        }
    }

    /// Full screen if an ordinary window covers the whole display (games, some video
    /// players), or if there is a window but no desktop wallpaper behind it: macOS
    /// takes the wallpaper off the list in a native full-screen space.
    public static func isActive(screenX: Double, screenY: Double, width: Double, height: Double,
                                windows: [Window]) -> Bool {
        func onScreen(_ w: Window) -> Bool {
            let midX = w.x + w.width / 2, midY = w.y + w.height / 2
            return midX >= screenX && midX < screenX + width && midY >= screenY && midY < screenY + height
        }
        let here = windows.filter(onScreen)
        let ordinary = here.filter { $0.layer == 0 }
        if ordinary.contains(where: { $0.width >= width && $0.height >= height }) { return true }
        return !ordinary.isEmpty && !here.contains { $0.owner == "Wallpaper" }
    }
}
