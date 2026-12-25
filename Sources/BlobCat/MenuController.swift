import AppKit
import PetCore
import ServiceManagement

/// Menu bar item. The menu is rebuilt each time it opens, so it shows current state.
final class MenuController: NSObject, NSMenuDelegate {
    private static let sizes: [(title: String, scale: CGFloat)] = [
        ("Small", 2), ("Medium", 3), ("Large", 4), ("Extra Large", 6),
    ]

    /// Dragged, falling and landing are seen by picking the pet up.
    private static let playable: [PetState] = [.idle, .walk, .sleep, .happy, .worried, .celebrate, .sulk, .greet]

    private let pet: PetGroup
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let editor: EditorWindowController

    init(pet: PetGroup) {
        self.pet = pet
        editor = EditorWindowController(pet: pet)
        super.init()
        statusItem.button?.title = "🐱"
        statusItem.button?.setAccessibilityLabel("BlobCat")
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(item(pet.isHidden ? "Show Pet" : "Hide Pet", #selector(toggleHidden)))
        let mute = item("Mute Messages", #selector(toggleMuted))
        mute.state = pet.isMuted ? .on : .off
        menu.addItem(mute)
        let sounds = item("Sounds", #selector(toggleSounds))
        sounds.state = SoundPlayer.isOn ? .on : .off
        menu.addItem(sounds)
        let sit = item("Sit on Windows", #selector(toggleSitting))
        sit.state = pet.sitsOnWindows ? .on : .off
        menu.addItem(sit)
        let outfits = Outfit.allCases.map { outfit in
            let entry = item(outfit.title, #selector(tryOutfit(_:)))
            entry.representedObject = outfit
            entry.state = PetController.tryOutfit == outfit ? .on : .off
            return entry
        }
        let automatic = item("Automatic", #selector(tryOutfit(_:)))
        automatic.state = PetController.tryOutfit == nil ? .on : .off
        menu.addItem(submenu("Try Outfit", [automatic, .separator()] + outfits))
        menu.addItem(submenu("Weather", weatherItems()))
        for (title, key) in [("Sit Under Tabs", "underTabs"), ("Climb Screen Edges", "climbEdges"),
                             ("Holiday Outfits", "outfits")] {
            let habit = item(title, #selector(toggleHabit(_:)))
            habit.representedObject = key
            habit.state = PetController.habit(key) ? .on : .off
            menu.addItem(habit)
        }
        let places: [(String, Cling)] = [("Left Edge", .left), ("Right Edge", .right)]
        menu.addItem(submenu("Climb", places.map { title, side in
            let entry = item(title, #selector(goTo(_:)))
            entry.representedObject = side
            entry.isEnabled = !pet.isHidden
            return entry
        }))
        menu.addItem(submenu("Size", Self.sizes.map { size in
            let entry = item(size.title, #selector(chooseSize(_:)))
            entry.representedObject = size.scale
            entry.state = pet.scale == size.scale ? .on : .off
            return entry
        }))
        menu.addItem(submenu("Pets (\(pet.count))", petItems()))
        let snack = item("Give Snack", #selector(giveSnack))
        snack.isEnabled = !pet.isHidden
        menu.addItem(snack)
        menu.addItem(submenu("Play Animation", Self.playable.map { state in
            let entry = item("\(state)".capitalized, #selector(playAnimation(_:)))
            entry.representedObject = state
            entry.isEnabled = !pet.isHidden
            return entry
        }))
        menu.addItem(submenu("Custom Art", artItems()))
        menu.addItem(.separator())
        menu.addItem(loginItem())
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit BlobCat",
                              action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu(title: title)
        menu.autoenablesItems = false
        items.forEach(menu.addItem)
        parent.submenu = menu
        return parent
    }

    @objc private func playAnimation(_ sender: NSMenuItem) {
        if let state = sender.representedObject as? PetState { pet.preview(state) }
    }

    private func petItems() -> [NSMenuItem] {
        let add = item("Add Pet", #selector(addPet))
        add.isEnabled = pet.count < PetGroup.maxCount
        let remove = item("Remove Pet", #selector(removePet))
        remove.isEnabled = pet.count > 1
        let call = item("Call Pets Together", #selector(callPets))
        call.isEnabled = pet.count > 1 && !pet.isHidden
        let kinds = submenu("Interact", Meeting.allCases.map { meeting in
            let entry = item(meeting.title, #selector(interact(_:)))
            entry.representedObject = meeting
            return entry
        } + [item("Bump", #selector(bumpPets))])
        kinds.isEnabled = call.isEnabled
        return [add, remove, .separator(), call, kinds]
    }


    @objc private func giveSnack() { pet.giveSnack() }

    @objc private func addPet() { pet.add() }

    @objc private func removePet() { pet.remove() }

    @objc private func callPets() { pet.callTogether() }

    @objc private func bumpPets() { pet.forceBump() }

    @objc private func interact(_ sender: NSMenuItem) {
        if let meeting = sender.representedObject as? Meeting { pet.callTogether(meeting) }
    }

    @objc private func toggleHidden() { pet.setHidden(!pet.isHidden) }

    @objc private func toggleSounds() {
        SoundPlayer.isOn.toggle()
        SoundPlayer.play(.squeak)
    }

    @objc private func toggleHabit(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        UserDefaults.standard.set(!PetController.habit(key), forKey: key)
    }

    @objc private func goTo(_ sender: NSMenuItem) {
        if let side = sender.representedObject as? Cling { pet.go(to: side) }
    }

    @objc private func toggleSitting() { pet.sitsOnWindows.toggle() }

    @objc private func toggleMuted() { pet.isMuted.toggle() }

    @objc private func chooseSize(_ sender: NSMenuItem) {
        if let scale = sender.representedObject as? CGFloat { pet.setScale(scale) }
    }

    // MARK: - Launch at login

    private func loginItem() -> NSMenuItem {
        let entry = item("Launch at Login", #selector(toggleLogin))
        // There is nothing to register when run as a bare binary (swift run).
        guard Bundle.main.bundleURL.pathExtension == "app" else {
            entry.title = "Launch at Login (needs BlobCat.app)"
            entry.isEnabled = false
            return entry
        }
        switch SMAppService.mainApp.status {
        case .enabled:
            entry.state = .on
        case .requiresApproval:
            entry.title = "Launch at Login (approve in Settings…)"
            entry.state = .mixed
        default:
            entry.state = .off
        }
        return entry
    }

    @objc private func tryOutfit(_ sender: NSMenuItem) {
        PetController.tryOutfit = sender.representedObject as? Outfit
    }

    private func weatherItems() -> [NSMenuItem] {
        let service = WeatherService.shared
        var status = "Off"
        if let place = service.place {
            let now = service.latest.map { "\($0.weather.title), \(Int($0.celsius.rounded()))°C" } ?? "no data yet"
            status = "\(place.name): \(now)"
        }
        let header = NSMenuItem(title: status, action: nil, keyEquivalent: "")
        header.isEnabled = false
        let off = item("Turn Off Weather", #selector(weatherOff))
        off.isEnabled = service.place != nil
        let automatic = item("Automatic", #selector(tryWeather(_:)))
        automatic.state = PetController.tryWeather == nil ? .on : .off
        let previews = Weather.allCases.map { weather in
            let entry = item(weather.title, #selector(tryWeather(_:)))
            entry.representedObject = weather
            entry.state = PetController.tryWeather == weather ? .on : .off
            return entry
        }
        return [header, item("Set City…", #selector(setCity)), off, .separator(),
                submenu("Try Weather", [automatic, .separator()] + previews)]
    }

    @objc private func setCity() {
        let prompt = NSAlert()
        prompt.messageText = "City for the weather"
        prompt.informativeText = "The city name goes to open-meteo.com, then its rounded coordinates every 30 minutes."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        prompt.accessoryView = field
        prompt.window.initialFirstResponder = field
        prompt.addButton(withTitle: "OK")
        prompt.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        let answer = prompt.runModal()
        NSApp.deactivate()
        let city = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard answer == .alertFirstButtonReturn, !city.isEmpty else { return }
        WeatherService.shared.setCity(city) { [weak self] found in
            if !found { self?.alert("Could not set the city", "Check the spelling and your connection.") }
        }
    }

    @objc private func weatherOff() { WeatherService.shared.turnOff() }

    @objc private func tryWeather(_ sender: NSMenuItem) {
        PetController.tryWeather = sender.representedObject as? Weather
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled:
                try service.unregister()
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
            default:
                try service.register()
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                }
            }
        } catch {
            alert("Could not change Launch at Login", error.localizedDescription)
        }
    }

    // MARK: - Custom art

    private func artItems() -> [NSMenuItem] {
        var items = [
            item("Draw Art…", #selector(drawArt)),
            NSMenuItem.separator(),
            item("Export Templates", #selector(exportTemplates)),
            item("Open Art Folder", #selector(openArtFolder)),
            item("Reload Art", #selector(reloadArt)),
        ]
        let problems = artProblems()
        if !problems.isEmpty {
            items.append(.separator())
            let title = problems.count == 1 ? "1 File Not Used…" : "\(problems.count) Files Not Used…"
            items.append(item(title, #selector(showArtProblems)))
        }
        return items
    }

    @objc private func drawArt() { editor.show() }

    @objc private func exportTemplates() {
        do {
            try Skin.exportTemplates()
        } catch {
            alert("Could not export templates", error.localizedDescription)
            return
        }
        reloadArt()
        NSWorkspace.shared.open(Skin.folder)
    }

    @objc private func openArtFolder() {
        do {
            try FileManager.default.createDirectory(at: Skin.folder, withIntermediateDirectories: true)
        } catch {
            alert("Could not create the art folder", error.localizedDescription)
            return
        }
        NSWorkspace.shared.open(Skin.folder)
    }

    @objc private func reloadArt() {
        pet.reloadSkin()
        if !artProblems().isEmpty { showArtProblems() }
    }

    @objc private func showArtProblems() {
        alert("Some art files are not used", artProblems().joined(separator: "\n\n"))
    }

    /// One line for each PNG in the art folder that the pet ignores, saying why.
    private func artProblems() -> [String] {
        let rejected = pet.skin.rejected.map { name -> String in
            let url = Skin.folder.appendingPathComponent(name)
            guard let data = try? Data(contentsOf: url),
                  let image = NSBitmapImageRep(data: data)?.cgImage
            else { return "\(name): cannot be read as an image." }
            return "\(name): \(image.width)x\(image.height) does not fit. Height must be "
                + "\(Sprite.height) or a whole multiple, and width a whole number of frames "
                + "(\(Sprite.width)x\(Sprite.height) each at 1x)."
        }
        let states = PetState.allCases.map { "\($0)" }
        let files = (try? FileManager.default.contentsOfDirectory(atPath: Skin.folder.path)) ?? []
        let unknown = files.sorted().filter { name in
            let file = name as NSString
            return !name.hasPrefix(".") && file.pathExtension.lowercased() == "png"
                && !states.contains(file.deletingPathExtension.lowercased())
        }.map { "\($0): not a state name. Use \(states.joined(separator: ", "))." }
        return rejected + unknown
    }

    // MARK: - Alerts

    /// An accessory app has to activate to bring an alert forward. The pet keeps
    /// moving meanwhile because its timer runs in the common run loop modes.
    private func alert(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        NSApp.deactivate()    // hand the keyboard back; hide() would hide the pet too
    }
}
