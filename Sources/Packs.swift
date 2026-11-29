import Foundation

enum PackGroup: String { case keyboards = "Keyboards", fun = "Fun" }

enum Variant: Hashable {
    case press(pitch: Int, seed: Int)   // pitch 0...4, seed 0...1
    case big(seed: Int)
    case up(pitch: Int)                 // 0...2
    case enter, space
    case note(step: Int, big: Bool)     // melodic packs
}

let pitchSteps = [0.94, 0.97, 1.0, 1.03, 1.06]

enum Pack: String, CaseIterable {
    case thock, creamy, clicky, linear, hushed, tactile, pillowy, clunky, chunky, spring
    case typewriter, eightbit, bubble, piano, rain, paws, kalimba, woodblock, marbles, laser

    var group: PackGroup { Pack.keyboardPacks.contains(self) ? .keyboards : .fun }
    static let keyboardPacks: [Pack] = [.thock, .creamy, .clicky, .linear, .hushed, .tactile, .pillowy, .clunky, .chunky, .spring]
    static let funPacks: [Pack] = [.typewriter, .eightbit, .bubble, .piano, .rain, .paws, .kalimba, .woodblock, .marbles, .laser]

    var name: String {
        switch self {
        case .thock: return "Thock"
        case .creamy: return "Creamy"
        case .clicky: return "Clicky"
        case .linear: return "Linear"
        case .hushed: return "Hushed"
        case .tactile: return "Tactile"
        case .pillowy: return "Pillowy"
        case .clunky: return "Clunky"
        case .chunky: return "Chunky"
        case .spring: return "Buckling Spring"
        case .typewriter: return "Typewriter"
        case .eightbit: return "8-bit"
        case .bubble: return "Bubble"
        case .piano: return "Piano"
        case .rain: return "Rain"
        case .paws: return "Paws"
        case .kalimba: return "Kalimba"
        case .woodblock: return "Woodblock"
        case .marbles: return "Marbles"
        case .laser: return "Laser"
        }
    }

    var subtitle: String {
        switch self {
        case .thock: return "Deep, muted bottom-out"
        case .creamy: return "Smooth and soft-edged"
        case .clicky: return "Crisp click, press and release"
        case .linear: return "Quick, clean and light"
        case .hushed: return "Silent switches"
        case .tactile: return "A bump, then a firm landing"
        case .pillowy: return "Dampened and soft"
        case .clunky: return "Hollow plastic, spring ping"
        case .chunky: return "Heavy and punchy"
        case .spring: return "Old-school click and ring"
        case .typewriter: return "Bell on Return"
        case .eightbit: return "Chiptune blips"
        case .bubble: return "Pop!"
        case .piano: return "A note per key"
        case .rain: return "Drops on a window"
        case .paws: return "Space gives a squeak"
        case .kalimba: return "Plucked metal tines"
        case .woodblock: return "Hollow wood knocks"
        case .marbles: return "Glass clinks"
        case .laser: return "Pew"
        }
    }

    var melodic: Bool { [.eightbit, .piano, .kalimba, .woodblock].contains(self) }
    var hasUp: Bool { group == .keyboards || self == .typewriter || self == .bubble }
    var hasEnter: Bool { self == .typewriter }
    var hasSpace: Bool { self == .paws }

    /// Every variant this pack can play, used to pre-render it.
    var allVariants: [Variant] {
        var v: [Variant] = []
        if melodic {
            for s in 0..<20 { v.append(.note(step: s, big: false)); v.append(.note(step: s, big: true)) }
            return v
        }
        for p in 0..<5 { for s in 0..<2 { v.append(.press(pitch: p, seed: s)) } }
        v.append(.big(seed: 0)); v.append(.big(seed: 1))
        if hasUp { for p in 0..<3 { v.append(.up(pitch: p)) } }
        if hasEnter { v.append(.enter) }
        if hasSpace { v.append(.space) }
        return v
    }

    private var switchParams: SwitchParams? {
        switch self {
        case .thock: return SwitchParams(body: Layer(type: .lowpass, f: 1100, q: 0.8, d: 0.04, g: 1), thump: Layer(f: 170, d: 0.07, g: 0.8), up: Layer(f: 1800, d: 0.02, g: 0.3))
        case .creamy: return SwitchParams(body: Layer(type: .lowpass, f: 800, q: 1.2, d: 0.05, g: 0.9), thump: Layer(f: 220, d: 0.05, g: 0.5), up: Layer(f: 1200, d: 0.025, g: 0.25))
        case .clicky: return SwitchParams(click: Layer(f: 4500, d: 0.006, g: 0.9), body: Layer(type: .bandpass, f: 2200, q: 1.5, d: 0.025, g: 0.6), thump: Layer(f: 300, d: 0.03, g: 0.3), up: Layer(f: 4200, d: 0.006, g: 0.6, flag: true))
        case .linear: return SwitchParams(body: Layer(type: .bandpass, f: 2600, q: 1, d: 0.022, g: 0.7), thump: Layer(f: 260, d: 0.035, g: 0.3), up: Layer(f: 3000, d: 0.012, g: 0.18))
        case .hushed: return SwitchParams(body: Layer(type: .lowpass, f: 600, q: 0.7, d: 0.03, g: 0.55), thump: Layer(f: 150, d: 0.04, g: 0.3), up: Layer(f: 900, d: 0.015, g: 0.1))
        case .tactile: return SwitchParams(bump: Layer(f: 1800, d: 0.01, g: 0.4), body: Layer(type: .bandpass, f: 1500, q: 1.2, d: 0.03, g: 0.8), thump: Layer(f: 200, d: 0.05, g: 0.5), up: Layer(f: 2200, d: 0.015, g: 0.25))
        case .pillowy: return SwitchParams(body: Layer(type: .lowpass, f: 500, q: 0.5, d: 0.07, g: 0.7), thump: Layer(f: 120, d: 0.09, g: 0.7), up: Layer(f: 700, d: 0.03, g: 0.15))
        case .clunky: return SwitchParams(body: Layer(type: .bandpass, f: 900, q: 3, d: 0.05, g: 0.9), thump: Layer(f: 400, d: 0.04, g: 0.5), ping: Layer(f: 3200, d: 0.08, g: 0.07), up: Layer(f: 1500, d: 0.03, g: 0.35))
        case .chunky: return SwitchParams(body: Layer(type: .lowpass, f: 1600, q: 1, d: 0.045, g: 1), thump: Layer(f: 95, d: 0.09, g: 1), up: Layer(f: 2000, d: 0.02, g: 0.3))
        case .spring: return SwitchParams(click: Layer(f: 3800, d: 0.01, g: 0.8), body: Layer(type: .bandpass, f: 1800, q: 2, d: 0.04, g: 0.7), thump: Layer(f: 180, d: 0.05, g: 0.5), ping: Layer(f: 2400, d: 0.12, g: 0.1, flag: true), up: Layer(f: 3500, d: 0.01, g: 0.5, flag: true))
        default: return nil
        }
    }

    func render(_ v: Variant) -> [Float]? {
        var p = 1.0, big = false, up = false, seed: UInt64 = 1
        switch v {
        case .press(let pi, let s): p = pitchSteps[pi]; seed = UInt64(pi * 10 + s + 1)
        case .big(let s): big = true; seed = UInt64(100 + s)
        case .up(let pi): up = true; p = pitchSteps[pi + 1]; seed = UInt64(200 + pi)
        case .enter: big = true; seed = 300
        case .space: big = true; seed = 400
        case .note(let step, let b): return renderMelodic(step: step, big: b)
        }
        if up && !hasUp { return nil }
        if let P = switchParams { return renderSwitch(P, p: p, big: big, up: up, seed: seed) }
        return renderFun(p: p, big: big, up: up, enter: v == .enter, space: v == .space, seed: seed)
    }

    private func renderMelodic(step: Int, big: Bool) -> [Float] {
        let note = noteFreq(step: step)
        switch self {
        case .piano: return Instrument.piano.render(freq: note * (big ? 0.5 : 1), chord: false)
        case .kalimba: return Instrument.kalimba.render(freq: note * (big ? 0.5 : 1), chord: false)
        case .eightbit:
            var r = Renderer(seconds: 0.3, seed: 1)
            let f = note * 2
            r.tone(0, .square, f: f, d: 0.07, g: 0.3)
            r.tone(0.035, .square, f: f * 1.5, d: 0.05, g: 0.2)
            if big { r.tone(0.07, .square, f: f * 2, d: 0.08, g: 0.2) }
            return r.finish()
        default: // woodblock
            var r = Renderer(seconds: 0.2, seed: UInt64(step + 1))
            let f = note * 2 * (big ? 0.6 : 1)
            r.tone(0, f: f, d: 0.07, g: 0.7)
            r.tone(0, f: f * 2.76, d: 0.025, g: 0.25)
            r.noise(0, .bandpass, f: f * 1.6, q: 5, d: 0.012, g: 0.5)
            return r.finish()
        }
    }

    private func renderFun(p: Double, big: Bool, up: Bool, enter: Bool, space: Bool, seed: UInt64) -> [Float] {
        var r = Renderer(seconds: 1.8, seed: seed)
        switch self {
        case .typewriter:
            if up { r.noise(0, .bandpass, f: 1500 * p, q: 2, d: 0.02, g: 0.2); break }
            r.noise(0, .highpass, f: 3000 * p, q: 0.7, d: 0.01, g: 1)
            r.tone(0, .triangle, f: 1900 * p, d: 0.025, g: 0.12)
            r.noise(0.008, .lowpass, f: 900 * p, d: 0.05, g: 0.8)
            r.tone(0.008, f: 140 * p, f2: 80, d: 0.06, g: 0.6)
            if enter {
                for (f, g) in [(2093.0, 0.22), (4192.0, 0.07), (6279.0, 0.035)] { r.tone(0.06, f: f, d: 1.4, g: g) }
                r.noise(0.14, .bandpass, f: 500, f2: 1800, d: 0.35, g: 0.22)
            }
        case .bubble:
            if up { r.tone(0, f: 1100 * p, f2: 1600 * p, sweep: 0.02, d: 0.03, g: 0.12); break }
            let f = (big ? 220 : 340) * p
            r.tone(0, f: f, f2: f * 2.8, sweep: 0.05, d: 0.07, g: 0.6)
        case .rain:
            let f = (1000 + r.rng.next() * 900) * p * (big ? 0.6 : 1)
            r.tone(0, f: f, f2: f * 2.2, sweep: 0.025, d: 0.045, g: 0.35)
            r.noise(0, .highpass, f: 5000, q: 0.7, d: 0.012, g: 0.08)
            if big { r.tone(0.05, f: f * 1.3, f2: f * 2.6, sweep: 0.02, d: 0.04, g: 0.2) }
        case .paws:
            r.noise(0, .lowpass, f: 380 * p, q: 0.6, d: 0.05, g: 1)
            r.tone(0, f: 110 * p, f2: 70, d: 0.05, g: 0.4)
            if space {
                r.tone(0.03, f: 1600, f2: 2600, sweep: 0.08, d: 0.12, g: 0.12)
                r.tone(0.15, f: 2400, f2: 1800, d: 0.08, g: 0.08)
            }
        case .marbles:
            let base = (2600 + r.rng.next() * 900) * p
            let offs = [0, 0.07, 0.115, 0.145]
            for i in 0..<(big ? 4 : 3) {
                let g = 0.28 * pow(0.55, Double(i))
                r.tone(offs[i], f: base * (1 + Double(i) * 0.04), d: 0.06, g: g)
                r.tone(offs[i], f: base * 2.71, d: 0.03, g: g * 0.4)
            }
        case .laser:
            let f = (big ? 1200 : 1900) * p
            r.tone(0, .saw, f: f, f2: 110, sweep: 0.13, d: 0.16, g: 0.22)
            r.tone(0, .square, f: f * 1.01, f2: 100, sweep: 0.11, d: 0.12, g: 0.12)
        default: break
        }
        return r.finish()
    }
}

struct Song {
    let id: String
    let name: String
    let notes: [Int] // semitones from middle C
    static let all: [Song] = [
        Song(id: "ode", name: "Ode to Joy", notes: [4,4,5,7,7,5,4,2,0,0,2,4,4,2,2, 4,4,5,7,7,5,4,2,0,0,2,4,2,0,0, 2,2,4,0,2,4,5,4,0,2,4,5,4,2,0,2,-5, 4,4,5,7,7,5,4,2,0,0,2,4,2,0,0]),
        Song(id: "twinkle", name: "Twinkle Twinkle", notes: [0,0,7,7,9,9,7,5,5,4,4,2,2,0, 7,7,5,5,4,4,2,7,7,5,5,4,4,2, 0,0,7,7,9,9,7,5,5,4,4,2,2,0]),
        Song(id: "elise", name: "Für Elise", notes: [16,15,16,15,16,11,14,12,9, 0,4,9,11, 4,8,11,12, 4,16,15,16,15,16,11,14,12,9, 0,4,9,11, 4,12,11,9]),
        Song(id: "jacques", name: "Frère Jacques", notes: [0,2,4,0,0,2,4,0,4,5,7,4,5,7,7,9,7,5,4,0,7,9,7,5,4,0,0,-5,0,0,-5,0])
    ]
    static func find(_ id: String) -> Song { all.first { $0.id == id } ?? all[0] }
}
