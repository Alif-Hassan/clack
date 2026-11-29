import AVFoundation
import AppKit
import CoreAudio

// MARK: - Settings

final class Settings {
    static let shared = Settings()
    private let d = UserDefaults.standard

    private init() {
        d.register(defaults: [
            "on": true, "volume": 0.7, "pack": Pack.thock.rawValue, "songMode": false, "song": "ode",
            "instrument": Instrument.piano.rawValue, "keyUp": true, "variation": 0.6, "stereo": true,
            "bigKeys": true, "quietOnMic": true, "breakReminders": true, "showPet": true
        ])
    }
    var on: Bool { get { d.bool(forKey: "on") } set { d.set(newValue, forKey: "on") } }
    var volume: Double { get { d.double(forKey: "volume") } set { d.set(newValue, forKey: "volume") } }
    var pack: Pack { get { Pack(rawValue: d.string(forKey: "pack") ?? "") ?? .thock } set { d.set(newValue.rawValue, forKey: "pack") } }
    var songMode: Bool { get { d.bool(forKey: "songMode") } set { d.set(newValue, forKey: "songMode") } }
    var song: String { get { d.string(forKey: "song") ?? "ode" } set { d.set(newValue, forKey: "song") } }
    var instrument: Instrument { get { Instrument(rawValue: d.string(forKey: "instrument") ?? "") ?? .piano } set { d.set(newValue.rawValue, forKey: "instrument") } }
    var keyUp: Bool { get { d.bool(forKey: "keyUp") } set { d.set(newValue, forKey: "keyUp") } }
    var variation: Double { get { d.double(forKey: "variation") } set { d.set(newValue, forKey: "variation") } }
    var stereo: Bool { get { d.bool(forKey: "stereo") } set { d.set(newValue, forKey: "stereo") } }
    var bigKeys: Bool { get { d.bool(forKey: "bigKeys") } set { d.set(newValue, forKey: "bigKeys") } }
    var quietOnMic: Bool { get { d.bool(forKey: "quietOnMic") } set { d.set(newValue, forKey: "quietOnMic") } }
    var breakReminders: Bool { get { d.bool(forKey: "breakReminders") } set { d.set(newValue, forKey: "breakReminders") } }
    var showPet: Bool { get { d.bool(forKey: "showPet") } set { d.set(newValue, forKey: "showPet") } }
}

// MARK: - Keyboard map (Mac ANSI virtual key codes)

struct KeyPos { let x: Double; let row: Int; let col: Int }

enum KeyMap {
    static let rows: [[(UInt16, Double)]] = [
        [(50,1),(18,1),(19,1),(20,1),(21,1),(23,1),(22,1),(26,1),(28,1),(25,1),(29,1),(27,1),(24,1),(51,2)],
        [(48,1.5),(12,1),(13,1),(14,1),(15,1),(17,1),(16,1),(32,1),(34,1),(31,1),(35,1),(33,1),(30,1),(42,1.5)],
        [(57,1.75),(0,1),(1,1),(2,1),(3,1),(5,1),(4,1),(38,1),(40,1),(37,1),(41,1),(39,1),(36,2.25)],
        [(56,2.25),(6,1),(7,1),(8,1),(9,1),(11,1),(45,1),(46,1),(43,1),(47,1),(44,1),(60,2.75)],
        [(63,1),(59,1),(58,1),(55,1.25),(49,4.5),(54,1.25),(61,1),(123,1),(126,1),(125,1),(124,1)]
    ]
    static let pos: [UInt16: KeyPos] = {
        var m: [UInt16: KeyPos] = [:]
        for (r, row) in rows.enumerated() {
            var x = 0.0
            for (c, (code, u)) in row.enumerated() {
                m[code] = KeyPos(x: (x + u / 2) / 15, row: r, col: c)
                x += u
            }
        }
        m[53] = KeyPos(x: 0.03, row: 0, col: 0)   // esc
        m[76] = m[36]                             // keypad enter
        return m
    }()
    static let big: Set<UInt16> = [49, 36, 76, 51, 56, 60, 48, 57]
    static let nonText: Set<UInt16> = [48, 57, 56, 60, 51, 63, 59, 58, 55, 54, 61, 62, 123, 124, 125, 126, 53]

    static func isText(_ code: UInt16) -> Bool { pos[code] != nil && !nonText.contains(code) }

    static func noteStep(_ code: UInt16) -> Int {
        guard let p = pos[code] else { return Int(code % 15) }
        return min(19, Int((Double(p.col) * 0.8).rounded()) + (4 - p.row) * 2)
    }
    static func hash(_ code: UInt16) -> Double {
        var h: UInt32 = 2166136261
        h ^= UInt32(code); h = h &* 16777619
        h ^= UInt32(code >> 3); h = h &* 16777619
        return Double(h % 2000) / 1000 - 1
    }
}

// MARK: - Sound engine

final class SoundEngine {
    static let shared = SoundEngine()
    private let engine = AVAudioEngine()
    private var voices: [AVAudioPlayerNode] = []
    private var nextVoice = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
    private var cache: [String: AVAudioPCMBuffer] = [:]
    private let lock = NSLock()
    private let renderQueue = DispatchQueue(label: "clack.render", qos: .userInitiated)
    var songIndex = 0
    var micBusy = false
    private var lastPlay = Date()
    private var idlePaused = false
    /// Seconds without a sound before the audio engine is paused to save power.
    static let idleTimeout: TimeInterval = 20

    private init() {
        for _ in 0..<32 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            voices.append(p)
        }
        engine.mainMixerNode.outputVolume = Float(Settings.shared.volume)
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            guard let self, !self.idlePaused else { return }   // a paused engine restarts on the next key instead
            self.start()
        }
        start()
    }

    func start() {
        idlePaused = false
        do {
            if !engine.isRunning { try engine.start() }
            voices.forEach { if !$0.isPlaying { $0.play() } }
            ClackLog.write("audio engine running=\(engine.isRunning)")
        } catch {
            ClackLog.write("audio engine failed to start: \(error)")
        }
    }

    /// Called every second. Pauses the engine while muted or after a quiet spell, so the audio
    /// hardware can sleep; play() starts it again on the next key.
    func idleCheck() {
        guard engine.isRunning, isQuiet || Date().timeIntervalSince(lastPlay) > SoundEngine.idleTimeout else { return }
        engine.pause()
        idlePaused = true
    }

    func setVolume(_ v: Double) { engine.mainMixerNode.outputVolume = Float(v) }

    private func buffer(_ key: String, _ make: () -> [Float]?) -> AVAudioPCMBuffer? {
        lock.lock()
        if let b = cache[key] { lock.unlock(); return b }
        lock.unlock()
        guard let samples = make(), !samples.isEmpty,
              let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return nil }
        b.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            b.floatChannelData![0].update(from: src.baseAddress!, count: samples.count)
        }
        lock.lock(); cache[key] = b; lock.unlock()
        return b
    }

    private func packBuffer(_ pack: Pack, _ v: Variant) -> AVAudioPCMBuffer? {
        buffer("\(pack.rawValue)|\(v)") { pack.render(v) }
    }
    private func songBuffer(_ inst: Instrument, semis: Int, chord: Bool) -> AVAudioPCMBuffer? {
        buffer("song|\(inst.rawValue)|\(semis)|\(chord)") { inst.render(freq: 261.63 * pow(2, Double(semis) / 12), chord: chord) }
    }

    /// Render everything the current selection can play, off the main thread.
    func prewarm() {
        let s = Settings.shared
        let pack = s.pack, inst = s.instrument, song = Song.find(s.song), songMode = s.songMode
        renderQueue.async {
            if songMode {
                for n in Set(song.notes) { _ = self.songBuffer(inst, semis: n, chord: false); _ = self.songBuffer(inst, semis: n, chord: true) }
            } else {
                for v in pack.allVariants { _ = self.packBuffer(pack, v) }
            }
        }
    }

    var isQuiet: Bool { !Settings.shared.on || (Settings.shared.quietOnMic && micBusy) }

    func play(code: UInt16, up: Bool, pack override: Pack? = nil) {
        if isQuiet { return }
        let s = Settings.shared
        let pos = KeyMap.pos[code] ?? KeyPos(x: 0.5, row: 2, col: 5)
        let pan = s.stereo ? max(-1, min(1, (pos.x - 0.5) * 1.5)) : 0
        let big = s.bigKeys && KeyMap.big.contains(code)
        let va = s.variation
        var buf: AVAudioPCMBuffer?

        if s.songMode && override == nil {
            if up { return }
            let song = Song.find(s.song)
            let semis = song.notes[songIndex % song.notes.count]
            songIndex = (songIndex + 1) % song.notes.count
            buf = songBuffer(s.instrument, semis: semis, chord: code == 36 || code == 76)
        } else {
            let pack = override ?? s.pack
            if up {
                guard s.keyUp, pack.hasUp else { return }
                buf = packBuffer(pack, .up(pitch: Int.random(in: 0...2)))
            } else if pack.melodic {
                let step = KeyMap.noteStep(code)
                buf = packBuffer(pack, .note(step: step, big: big))
            } else if (code == 36 || code == 76) && pack.hasEnter {
                buf = packBuffer(pack, .enter)
            } else if code == 49 && pack.hasSpace {
                buf = packBuffer(pack, .space)
            } else if big {
                buf = packBuffer(pack, .big(seed: Int.random(in: 0...1)))
            } else {
                let raw = 2 + KeyMap.hash(code) * 2 * va + Double.random(in: -0.75...0.75) * va
                let pi = max(0, min(4, Int(raw.rounded())))
                buf = packBuffer(pack, .press(pitch: pi, seed: Int.random(in: 0...1)))
            }
        }
        guard let b = buf else { return }
        lastPlay = Date()
        if !engine.isRunning { start() }
        let v = voices[nextVoice]
        nextVoice = (nextVoice + 1) % voices.count
        v.pan = Float(pan)
        v.volume = Float(1 + (Double.random(in: -0.5...0.5)) * 0.25 * va)
        v.scheduleBuffer(b, at: nil, options: .interrupts, completionHandler: nil)
        if !v.isPlaying { v.play() }
    }

    func preview(_ pack: Pack) {
        let seq: [UInt16] = [3, 38, 40, 49]
        for (i, c) in seq.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.12) { self.play(code: c, up: false, pack: pack) }
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.12 + 0.07) { self.play(code: c, up: true, pack: pack) }
        }
    }
}

// MARK: - Global key listener (needs Input Monitoring permission)

final class KeyListener {
    static let shared = KeyListener()
    var onKey: ((UInt16, Bool, CGEventFlags) -> Void)?
    private var tap: CFMachPort?
    private var lastFlags: CGEventFlags = []

    var hasPermission: Bool { CGPreflightListenEventAccess() }
    func requestPermission() { _ = CGRequestListenEventAccess() }
    private(set) var eventsSeen = 0
    var isRunning: Bool { tap != nil }

    func stop() {
        if let t = tap { CGEvent.tapEnable(tap: t, enable: false); CFMachPortInvalidate(t) }
        tap = nil
        eventsSeen = 0
    }

    @discardableResult
    func start() -> Bool {
        if tap != nil { return true }
        defer { ClackLog.write("event tap start: \(tap != nil ? "ok" : "failed"), permission=\(hasPermission)") }
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, _ in
            KeyListener.shared.handle(type: type, event: event)
            return Unmanaged.passUnretained(event)
        }
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
                                        eventsOfInterest: CGEventMask(mask), callback: callback, userInfo: nil) else { return false }
        tap = t
        let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        return true
    }

    /// Left and right modifier bits (IOKit NX_DEVICE*KEYMASK), so holding one Shift does not hide the other.
    private static let deviceBits: [UInt16: UInt64] = [59: 0x1, 56: 0x2, 60: 0x4, 55: 0x8, 54: 0x10, 58: 0x20, 61: 0x40, 62: 0x2000]
    private static let genericBits: [UInt16: CGEventFlags] = [56: .maskShift, 60: .maskShift, 55: .maskCommand, 54: .maskCommand,
                                                              58: .maskAlternate, 61: .maskAlternate, 59: .maskControl, 62: .maskControl, 63: .maskSecondaryFn]

    /// Whether this flagsChanged event pressed (true) or released (false) the modifier key, or nil if unknown.
    static func modifierIsDown(_ code: UInt16, _ flags: CGEventFlags) -> Bool? {
        let raw = flags.rawValue
        if let bit = deviceBits[code], raw & 0x207F != 0 || !flags.contains(genericBits[code]!) {
            return raw & bit != 0
        }
        guard let generic = genericBits[code] else { return nil }
        return flags.contains(generic)
    }

    private func handle(type: CGEventType, event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
            return
        }
        let code = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags
        eventsSeen += 1
        if eventsSeen == 1 { ClackLog.write("first key event received") }
        switch type {
        case .keyDown:
            if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 { return }
            onKey?(code, true, flags)
        case .keyUp:
            onKey?(code, false, flags)
        case .flagsChanged:
            if code == 57 {   // Caps Lock reports one event per press
                onKey?(code, true, flags); onKey?(code, false, flags)
                lastFlags = flags
                return
            }
            guard let down = KeyListener.modifierIsDown(code, flags) else { return }
            lastFlags = flags
            onKey?(code, down, flags)
        default: break
        }
    }
}

// MARK: - Diagnostic log (~/Library/Logs/Clack.log)

enum ClackLog {
    static let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Clack.log")
    static func write(_ msg: String) {
        let line = "\(Date()) \(msg)\n"
        NSLog("Clack: %@", msg)
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); try? h.close() }
        else { try? line.data(using: .utf8)!.write(to: url) }
    }
}

// MARK: - Microphone-in-use monitor (quiet during calls)

enum MicMonitor {
    /// True when another app is recording from any input. Asks Core Audio per process, so Clack's own
    /// output never counts, even on headsets and AirPods where input and output are one device.
    static func isMicInUse() -> Bool {
        if let busy = anyOtherProcessRecording() { return busy }
        return defaultInputRunning()
    }

    private static func anyOtherProcessRecording() -> Bool? {
        let sys = AudioObjectID(kAudioObjectSystemObject)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyProcessObjectList,
                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(sys, &addr, 0, nil, &size) == noErr else { return nil }
        var procs = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(sys, &addr, 0, nil, &size, &procs) == noErr else { return nil }
        let me = getpid()
        for p in procs {
            var pid: pid_t = 0, running: UInt32 = 0
            var s1 = UInt32(MemoryLayout<pid_t>.size), s2 = UInt32(MemoryLayout<UInt32>.size)
            var a1 = AudioObjectPropertyAddress(mSelector: kAudioProcessPropertyPID, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            var a2 = AudioObjectPropertyAddress(mSelector: kAudioProcessPropertyIsRunningInput, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            guard AudioObjectGetPropertyData(p, &a1, 0, nil, &s1, &pid) == noErr, pid != me,
                  AudioObjectGetPropertyData(p, &a2, 0, nil, &s2, &running) == noErr else { continue }
            if running != 0 { return true }
        }
        return false
    }

    /// Fallback when per-process info is unavailable: only trusted for input-only devices,
    /// because a combined headset device also runs whenever Clack itself is playing.
    private static func defaultInputRunning() -> Bool {
        var dev = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev) == noErr, dev != 0 else { return false }
        var out = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: kAudioObjectPropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
        var outSize: UInt32 = 0
        if AudioObjectGetPropertyDataSize(dev, &out, 0, nil, &outSize) == noErr && outSize > 0 { return false }
        var running: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        addr.mSelector = kAudioDevicePropertyDeviceIsRunningSomewhere
        guard AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &running) == noErr else { return false }
        return running != 0
    }
}
