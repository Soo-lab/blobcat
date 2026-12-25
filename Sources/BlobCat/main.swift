import AppKit
import PetCore

let arguments = CommandLine.arguments
if arguments.count == 3 && arguments[1] == "--render-preview" {
    try writePreview(to: arguments[2])
    exit(0)
}
if arguments.count == 3 && arguments[1] == "--render-icon" {
    try writeIconSet(to: arguments[2])
    exit(0)
}
if arguments.count == 3 && arguments[1] == "--render-editor" {
    try renderEditor(to: arguments[2])
    exit(0)
}
if arguments.count == 3 && arguments[1] == "--self-test" {
    let same = try ArtFile.selfTest(in: URL(fileURLWithPath: arguments[2]))
    print(same ? "Art save/load passed" : "Art save/load FAILED")
    exit(same ? 0 : 1)
}
if let status = CommandLineTool.run(Array(arguments.dropFirst())) { exit(status) }

let app = NSApplication.shared
app.setActivationPolicy(.accessory)    // no Dock icon, no focus stealing

let pet = PetGroup()

let menu = MenuController(pet: pet)
let monitor = SystemMonitor { pet.handle($0) }
monitor.start()
CommandLineTool.listen { pet.handle($0) }

app.run()
