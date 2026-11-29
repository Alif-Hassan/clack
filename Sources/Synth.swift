import Foundation

/// Offline synthesis: every sound is rendered once into a Float buffer, then cached and played back.
let sampleRate: Double = 44100

struct RNG {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> Double {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z = z ^ (z >> 31)
        return Double(z >> 11) / Double(1 << 53)
    }
    mutating func bipolar() -> Double { next() * 2 - 1 }
}

enum FilterType { case lowpass, highpass, bandpass }
enum Wave { case sine, square, saw, triangle }

struct Biquad {
    var b0 = 0.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
    var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
    mutating func set(_ type: FilterType, f: Double, q: Double) {
        let w = 2 * Double.pi * min(max(f, 20), sampleRate * 0.45) / sampleRate
        let cw = cos(w), sw = sin(w), alpha = sw / (2 * max(q, 0.1))
        var nb0 = 0.0, nb1 = 0.0, nb2 = 0.0
        switch type {
        case .lowpass: nb0 = (1 - cw) / 2; nb1 = 1 - cw; nb2 = (1 - cw) / 2
        case .highpass: nb0 = (1 + cw) / 2; nb1 = -(1 + cw); nb2 = (1 + cw) / 2
        case .bandpass: nb0 = alpha; nb1 = 0; nb2 = -alpha
        }
        let a0 = 1 + alpha
        b0 = nb0 / a0; b1 = nb1 / a0; b2 = nb2 / a0
        a1 = (-2 * cw) / a0; a2 = (1 - alpha) / a0
    }
    mutating func run(_ x: Double) -> Double {
        let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1; x1 = x; y2 = y1; y1 = y
        return y
    }
}

struct Renderer {
    var s: [Float]
    var rng: RNG

    init(seconds: Double, seed: UInt64) {
        s = [Float](repeating: 0, count: Int(seconds * sampleRate))
        rng = RNG(seed: seed)
    }

    private func env(_ time: Double, a: Double, d: Double, g: Double) -> Double {
        if time < a { return g * time / a }
        return g * pow(0.0001, (time - a) / d)
    }

    mutating func noise(_ t: Double, _ type: FilterType, f: Double, f2: Double? = nil, q: Double = 1, a: Double = 0.001, d: Double, g: Double) {
        let start = Int(t * sampleRate)
        let n = Int((a + d + 0.01) * sampleRate)
        var bq = Biquad()
        bq.set(type, f: f, q: q)
        for i in 0..<n {
            let idx = start + i
            if idx >= s.count { break }
            let time = Double(i) / sampleRate
            if let f2 = f2, i % 16 == 0 {
                bq.set(type, f: f * pow(f2 / f, min(1, time / d)), q: q)
            }
            let v = bq.run(rng.bipolar()) * env(time, a: a, d: d, g: g)
            s[idx] += Float(v)
        }
    }

    mutating func tone(_ t: Double, _ wave: Wave = .sine, f: Double, f2: Double? = nil, sweep: Double? = nil, a: Double = 0.002, d: Double, g: Double) {
        let start = Int(t * sampleRate)
        let n = Int((a + d + 0.01) * sampleRate)
        let sw = sweep ?? d
        var phase = 0.0
        for i in 0..<n {
            let idx = start + i
            if idx >= s.count { break }
            let time = Double(i) / sampleRate
            let freq = f2 != nil ? f * pow(f2! / f, min(1, time / sw)) : f
            phase += freq / sampleRate
            let fr = phase - floor(phase)
            let w: Double
            switch wave {
            case .sine: w = sin(2 * Double.pi * fr)
            case .square: w = fr < 0.5 ? 1 : -1
            case .saw: w = 2 * fr - 1
            case .triangle: w = 1 - 4 * abs(fr - 0.5)
            }
            s[idx] += Float(w * env(time, a: a, d: d, g: g))
        }
    }

    /// Soft-clip and trim trailing silence.
    func finish(gain: Float = 0.8) -> [Float] {
        var out = s.map { tanhf($0 * gain) }
        var end = out.count
        while end > 64 && abs(out[end - 1]) < 0.0002 { end -= 1 }
        out.removeSubrange(end..<out.count)
        return out
    }
}

// MARK: - Switch model (shared by the keyboard packs)

struct Layer { var type: FilterType = .bandpass; var f: Double; var q: Double = 1; var d: Double; var g: Double; var flag = false }

struct SwitchParams {
    var click: Layer? = nil
    var bump: Layer? = nil
    var body: Layer
    var thump: Layer? = nil
    var ping: Layer? = nil
    var up: Layer
}

func renderSwitch(_ P: SwitchParams, p: Double, big: Bool, up: Bool, seed: UInt64) -> [Float] {
    var r = Renderer(seconds: 0.35, seed: seed)
    if up {
        r.noise(0, .bandpass, f: P.up.f * p, q: 1.2, d: P.up.d, g: P.up.g)
        if P.up.flag { r.noise(0, .highpass, f: P.up.f * p, q: 0.7, d: 0.006, g: P.up.g * 0.8) }
        return r.finish()
    }
    var tt = 0.0
    if let c = P.click {
        r.noise(0, .highpass, f: c.f * p, q: 0.8, d: c.d, g: c.g)
        r.noise(0.004, .bandpass, f: c.f * 0.8 * p, q: 3, d: c.d, g: c.g * 0.5)
        tt = 0.006
    }
    if let b = P.bump { r.noise(0, .bandpass, f: b.f * p, q: 2, d: b.d, g: b.g); tt = 0.009 }
    let b = P.body, bm = big ? 1.15 : 1
    r.noise(tt, b.type, f: b.f * p * (big ? 0.8 : 1), q: b.q, d: b.d * (big ? 1.4 : 1), g: b.g * bm)
    if let th = P.thump {
        let f = th.f * p * (big ? 0.72 : 1)
        r.tone(tt, f: f, f2: f * 0.55, d: th.d * (big ? 1.3 : 1), g: th.g * bm)
    }
    if let pg = P.ping {
        r.tone(tt + 0.004, f: pg.f * p * (big ? 0.85 : 1), d: pg.d, g: pg.g)
        if pg.flag { r.tone(tt + 0.004, f: pg.f * 1.47 * p, d: pg.d * 0.7, g: pg.g * 0.6) }
    }
    if big {
        r.noise(tt + 0.014, .bandpass, f: 2300 * p, q: 2, d: 0.025, g: 0.22)
        r.noise(tt + 0.026, .bandpass, f: 1700 * p, q: 2, d: 0.02, g: 0.12)
    }
    return r.finish()
}

// MARK: - Instruments (song mode and melodic packs)

enum Instrument: String, CaseIterable {
    case piano, kalimba, chip
    var name: String { switch self { case .piano: return "Piano"; case .kalimba: return "Kalimba"; case .chip: return "8-bit" } }

    func render(freq f: Double, chord: Bool) -> [Float] {
        var r = Renderer(seconds: self == .chip ? 0.6 : 1.9, seed: UInt64(f * 100))
        let fs = chord ? [f, f * 1.2599, f * 1.4983] : [f]
        switch self {
        case .piano:
            for ff in fs {
                for (h, g) in [(1.0, 0.5), (2.0, 0.2), (3.0, 0.09), (4.0, 0.04)] {
                    r.tone(0, f: ff * h, a: 0.003, d: max(0.3, 1.6 - h * 0.28), g: g * (chord ? 0.55 : 1))
                }
            }
            r.noise(0, .bandpass, f: min(f * 4, 9000), d: 0.01, g: 0.06)
        case .kalimba:
            for ff in fs {
                r.tone(0, f: ff, d: 1.1, g: chord ? 0.32 : 0.55)
                r.tone(0, f: ff * 4.7, a: 0.001, d: 0.12, g: 0.1)
            }
            r.noise(0, .highpass, f: 4000, q: 0.7, d: 0.005, g: 0.15)
        case .chip:
            r.tone(0, .square, f: f, d: 0.18, g: 0.3)
            r.tone(0, .square, f: f * 2, d: 0.05, g: 0.1)
            if chord {
                r.tone(0.06, .square, f: f * 1.2599, d: 0.15, g: 0.22)
                r.tone(0.12, .square, f: f * 1.4983, d: 0.2, g: 0.22)
            }
        }
        return r.finish()
    }
}

/// Pentatonic note for a melodic step (0 = C3).
func noteFreq(step: Int) -> Double {
    let deg = [0, 2, 4, 7, 9]
    let s = max(0, step)
    return 130.81 * pow(2, Double(deg[s % 5] + 12 * (s / 5)) / 12)
}
