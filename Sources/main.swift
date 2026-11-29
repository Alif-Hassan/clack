import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let menu = NSMenu()
    private let pet = PetWindow()
    private let s = Settings.shared
    private var listening = false
    private var flash: String?

    func applicationDidFinishLaunching(_ n: Notification) {
        // Only one copy may run, or every key would sound twice (e.g. opened from the DMG and from Applications).
        let me = ProcessInfo.processInfo.processIdentifier
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0.processIdentifier != me }) {
            ClackLog.write("another copy is already running, quitting")
            NSApp.terminate(nil)
            return
        }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        menu.delegate = self
        statusItem.menu = menu
        updateIcon()

        _ = SoundEngine.shared
        SoundEngine.shared.prewarm()

        KeyListener.shared.onKey = { [weak self] code, down, flags in self?.handleKey(code, down, flags) }
        startListening()

        Stats.shared.onLevelUp = { [weak self] lv in self?.notify("Level \(lv)!") }
        Stats.shared.onBreak = { [weak self] in self?.notify("25 minutes of typing. Time to stretch.") }
        Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in Stats.shared.tick() }
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            let busy = MicMonitor.isMicInUse()
            if busy != SoundEngine.shared.micBusy { SoundEngine.shared.micBusy = busy; self?.updateIcon() }
            self?.startListening()
            SoundEngine.shared.idleCheck()
        }
        if s.showPet { showPet() }
    }

    private var askedPermission = false
    private var tapMadeWithoutPermission = false

    /// Called at launch and every second. A tap created before permission was granted
    /// may never receive keys, so it is rebuilt once permission shows up.
    private func startListening() {
        let kl = KeyListener.shared
        let perm = kl.hasPermission
        if !perm && !askedPermission { askedPermission = true; kl.requestPermission() }
        if perm && kl.isRunning && tapMadeWithoutPermission && kl.eventsSeen == 0 {
            ClackLog.write("permission granted, rebuilding event tap")
            kl.stop()
        }
        if !perm && kl.isRunning && !tapMadeWithoutPermission {
            // Permission was turned off while running: the tap goes deaf, so show that and wait for it to return.
            ClackLog.write("permission revoked, waiting for it to be granted again")
            kl.stop()
        }
        if !kl.isRunning {
            if kl.start() { tapMadeWithoutPermission = !perm }
        }
        let now = kl.isRunning && (perm || kl.eventsSeen > 0)
        if now != listening { listening = now; updateIcon() }
    }

    private func handleKey(_ code: UInt16, _ down: Bool, _ flags: CGEventFlags) {
        // ⌃⌥M toggles sound
        if down && code == 46 && flags.contains(.maskControl) && flags.contains(.maskAlternate) {
            toggleOn(); return
        }
        Stats.shared.capsOn = flags.contains(.maskAlphaShift)
        SoundEngine.shared.play(code: code, up: !down)
        if down { Stats.shared.keyDown(code) }
    }

    private func updateIcon() {
        guard let b = statusItem.button else { return }
        let state: IconState = !listening ? .noAccess : (SoundEngine.shared.isQuiet ? .muted : .on)
        b.image = AppDelegate.menuIcon(state)
        b.imagePosition = .imageLeading
        b.title = flash.map { " " + $0 } ?? ""
        b.setAccessibilityLabel(state == .on ? "Clack" : state == .muted ? "Clack, muted" : "Clack, needs keyboard access")
    }

    enum IconState { case on, muted, noAccess }

    /// The keycap pet as a menu bar template image. Muted adds a slash; no access draws it as an outline.
    static func menuIcon(_ state: IconState) -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            NSColor.black.set()
            let body = NSBezierPath(roundedRect: NSRect(x: 1.5, y: 2.5, width: 15, height: 13.5), xRadius: 4, yRadius: 4)
            if state == .noAccess {
                body.lineWidth = 1.4
                let inset = NSBezierPath(roundedRect: NSRect(x: 2.2, y: 3.2, width: 13.6, height: 12.1), xRadius: 3.4, yRadius: 3.4)
                inset.lineWidth = 1.4; inset.stroke()
            } else {
                body.fill()
                ctx.setBlendMode(.clear)
            }
            // face (cut out of the filled body, or drawn in the outline)
            NSBezierPath(ovalIn: NSRect(x: 5, y: 9.2, width: 2.4, height: 2.4)).fill()
            NSBezierPath(ovalIn: NSRect(x: 10.6, y: 9.2, width: 2.4, height: 2.4)).fill()
            let smile = NSBezierPath()
            smile.move(to: NSPoint(x: 6.2, y: 7))
            smile.curve(to: NSPoint(x: 11.8, y: 7), controlPoint1: NSPoint(x: 7.4, y: 4.6), controlPoint2: NSPoint(x: 10.6, y: 4.6))
            smile.lineWidth = 1.4; smile.lineCapStyle = .round; smile.stroke()
            if state == .muted {
                ctx.setBlendMode(.clear)
                let gap = NSBezierPath(); gap.move(to: NSPoint(x: 1, y: 17)); gap.line(to: NSPoint(x: 17, y: 1))
                gap.lineWidth = 3.6; gap.stroke()
                ctx.setBlendMode(.normal)
                let slash = NSBezierPath(); slash.move(to: NSPoint(x: 1.5, y: 16.5)); slash.line(to: NSPoint(x: 16.5, y: 1.5))
                slash.lineWidth = 1.4; slash.lineCapStyle = .round; slash.stroke()
            }
            ctx.setBlendMode(.normal)
            return true
        }
        img.isTemplate = true
        return img
    }

    private func notify(_ text: String) {
        flash = text; updateIcon()
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in self?.flash = nil; self?.updateIcon() }
    }

    private func toggleOn() { s.on.toggle(); updateIcon() }

    private func showPet() { pet.show { [weak self] in self?.s.showPet = false; self?.pet.hide() } }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) { build() }

    private func item(_ title: String, _ action: Selector?, state: Bool = false, key: String = "", obj: Any? = nil) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self; i.state = state ? .on : .off; i.representedObject = obj
        return i
    }
    private func info(_ title: String) -> NSMenuItem { let i = NSMenuItem(title: title, action: nil, keyEquivalent: ""); i.isEnabled = false; return i }

    private func build() {
        menu.removeAllItems()
        let st = Stats.shared
        let status: String
        if !listening { status = "Needs Input Monitoring permission" }
        else if !s.on { status = "Muted" }
        else if s.quietOnMic && SoundEngine.shared.micBusy { status = "Quiet: microphone in use" }
        else { status = "Listening in every app" }
        menu.addItem(info("Clack · \(status)"))

        let on = item("Sound On", #selector(toggleOnAction), state: s.on)
        on.toolTip = "Shortcut: ⌃⌥M"
        menu.addItem(on)

        let volItem = NSMenuItem()
        let wrap = NSView(frame: NSRect(x: 0, y: 0, width: 230, height: 30))
        let icon = NSImageView(frame: NSRect(x: 18, y: 7, width: 16, height: 16))
        icon.image = NSImage(systemSymbolName: "speaker.wave.2", accessibilityDescription: "Volume")
        let slider = NSSlider(value: s.volume, minValue: 0, maxValue: 1, target: self, action: #selector(volumeChanged(_:)))
        slider.frame = NSRect(x: 40, y: 5, width: 175, height: 20)
        wrap.addSubview(icon); wrap.addSubview(slider)
        volItem.view = wrap
        menu.addItem(volItem)
        menu.addItem(.separator())

        for (title, packs) in [("Keyboards", Pack.keyboardPacks), ("Fun", Pack.funPacks)] {
            let sub = NSMenu()
            for p in packs {
                let i = item(p.name, #selector(pickPack(_:)), state: !s.songMode && s.pack == p, obj: p.rawValue)
                i.toolTip = p.subtitle
                sub.addItem(i)
            }
            let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            parent.state = (!s.songMode && packs.contains(s.pack)) ? .on : .off
            parent.submenu = sub
            menu.addItem(parent)
        }
        let songSub = NSMenu()
        songSub.addItem(info("Each key plays the next note. Return plays a chord."))
        for song in Song.all { songSub.addItem(item(song.name, #selector(pickSong(_:)), state: s.songMode && s.song == song.id, obj: song.id)) }
        songSub.addItem(.separator())
        for inst in Instrument.allCases { songSub.addItem(item(inst.name, #selector(pickInstrument(_:)), state: s.instrument == inst, obj: inst.rawValue)) }
        if s.songMode { songSub.addItem(.separator()); songSub.addItem(item("Turn Off Song Mode", #selector(songOff))) }
        let songParent = NSMenuItem(title: "Song Mode", action: nil, keyEquivalent: "")
        songParent.state = s.songMode ? .on : .off
        songParent.submenu = songSub
        menu.addItem(songParent)

        let opts = NSMenu()
        opts.addItem(item("Key Release Sound", #selector(toggleKeyUp), state: s.keyUp))
        opts.addItem(item("Stereo Position", #selector(toggleStereo), state: s.stereo))
        opts.addItem(item("Big Key Sounds", #selector(toggleBig), state: s.bigKeys))
        opts.addItem(item("Quiet While Mic Is in Use", #selector(toggleMic), state: s.quietOnMic))
        opts.addItem(item("Break Reminders", #selector(toggleBreak), state: s.breakReminders))
        opts.addItem(.separator())
        opts.addItem(info("Per-Key Variation"))
        for (name, v) in [("Off", 0.0), ("Low", 0.3), ("Medium", 0.6), ("High", 1.0)] {
            opts.addItem(item("   " + name, #selector(pickVariation(_:)), state: abs(s.variation - v) < 0.01, obj: v))
        }
        let optParent = NSMenuItem(title: "Options", action: nil, keyEquivalent: "")
        optParent.submenu = opts
        menu.addItem(optParent)
        menu.addItem(item("Show Keycap Pet", #selector(togglePet), state: s.showPet))
        menu.addItem(item("Play Test Sound", #selector(testSound)))
        menu.addItem(.separator())

        let (into, need) = st.xpIntoLevel
        menu.addItem(info("Today: \(st.keysToday.formatted()) keys · best \(st.bestToday) WPM"))
        menu.addItem(info("Level \(st.level) (\(into)/\(need) XP) · \(st.streak)-day streak"))
        menu.addItem(info("All time: \(st.total.formatted()) keys · best \(st.bestEver) WPM"))
        menu.addItem(.separator())

        if !listening {
            menu.addItem(item("Grant Input Monitoring…", #selector(openPrivacy)))
        }
        let login = item("Launch at Login", #selector(toggleLogin), state: SMAppService.mainApp.status == .enabled)
        menu.addItem(login)
        menu.addItem(item("Quit Clack", #selector(quit), key: "q"))
    }

    @objc private func toggleOnAction() { toggleOn() }
    @objc private func volumeChanged(_ sl: NSSlider) { s.volume = sl.doubleValue; SoundEngine.shared.setVolume(sl.doubleValue) }
    @objc private func pickPack(_ i: NSMenuItem) {
        guard let raw = i.representedObject as? String, let p = Pack(rawValue: raw) else { return }
        s.pack = p; s.songMode = false
        SoundEngine.shared.prewarm(); SoundEngine.shared.preview(p)
    }
    @objc private func pickSong(_ i: NSMenuItem) {
        guard let id = i.representedObject as? String else { return }
        if s.song != id || !s.songMode { SoundEngine.shared.songIndex = 0 }
        s.song = id; s.songMode = true
        SoundEngine.shared.prewarm()
    }
    @objc private func pickInstrument(_ i: NSMenuItem) {
        guard let raw = i.representedObject as? String, let inst = Instrument(rawValue: raw) else { return }
        s.instrument = inst
        SoundEngine.shared.prewarm()
    }
    @objc private func testSound() { SoundEngine.shared.preview(s.songMode ? .piano : s.pack) }
    @objc private func songOff() { s.songMode = false; SoundEngine.shared.prewarm() }
    @objc private func toggleKeyUp() { s.keyUp.toggle() }
    @objc private func toggleStereo() { s.stereo.toggle() }
    @objc private func toggleBig() { s.bigKeys.toggle() }
    @objc private func toggleMic() { s.quietOnMic.toggle(); updateIcon() }
    @objc private func toggleBreak() { s.breakReminders.toggle() }
    @objc private func pickVariation(_ i: NSMenuItem) { if let v = i.representedObject as? Double { s.variation = v } }
    @objc private func togglePet() {
        s.showPet.toggle()
        if s.showPet { showPet() } else { pet.hide() }
    }
    @objc private func openPrivacy() {
        KeyListener.shared.requestPermission()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") { NSWorkspace.shared.open(url) }
    }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch {
            notify("Couldn't change login item")
            NSLog("Clack: login item error: \(error)")
        }
    }
    @objc private func quit() { NSApp.terminate(nil) }

    func applicationWillTerminate(_ n: Notification) { Stats.shared.flush() }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
