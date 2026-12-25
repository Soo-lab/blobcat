import PetCore

func fullScreenTests() {
    func window(_ owner: String, _ layer: Int, y: Double = 0, width: Double = 1728, height: Double = 1117)
        -> FullScreen.Window {
        FullScreen.Window(owner: owner, layer: layer, x: 0, y: y, width: width, height: height)
    }
    func active(_ windows: [FullScreen.Window]) -> Bool {
        FullScreen.isActive(screenX: 0, screenY: 0, width: 1728, height: 1117, windows: windows)
    }
    // Shapes taken from a real macOS 26 window list.
    let wallpaper = window("Wallpaper", -2147483625)
    let big = window("App", 0, y: 33, height: 1084)
    check(!active([wallpaper]), "bare desktop")
    check(!active([wallpaper, big]), "maximized window is not full screen")
    check(active([big, window("Dock", -2147483622)]), "native full screen: wallpaper gone")
    check(active([wallpaper, window("Game", 0)]), "window covering the whole display")
    check(!active([]), "empty list")
}
