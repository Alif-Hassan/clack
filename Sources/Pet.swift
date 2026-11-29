import SwiftUI
import AppKit

enum Mood: String {
    case happy, sweat, fire, dizzy, munch, caps, sleepy, asleep, party, stretch
    var title: String {
        switch self {
        case .happy: return "Happy"
        case .sweat: return "Sweating"
        case .fire: return "On fire"
        case .dizzy: return "Dizzy"
        case .munch: return "Snacking"
        case .caps: return "Ears covered"
        case .sleepy: return "Sleepy"
        case .asleep: return "Asleep"
        case .party: return "Level up!"
        case .stretch: return "Time to stretch"
        }
    }
}

// MARK: - Stats, WPM and mood

final class Stats: ObservableObject {
    static let shared = Stats()
    private let d = UserDefaults.standard

    @Published var wpm = 0
    @Published var mood: Mood = .happy
    @Published var pressTick = 0

    private(set) var xp: Int { get { d.integer(forKey: "xp") } set { d.set(newValue, forKey: "xp") } }
    private(set) var total: Int { get { d.integer(forKey: "total") } set { d.set(newValue, forKey: "total") } }
    private(set) var bestEver: Int { get { d.integer(forKey: "bestEver") } set { d.set(newValue, forKey: "bestEver") } }
    private(set) var streak: Int { get { d.integer(forKey: "streak") } set { d.set(newValue, forKey: "streak") } }
    private var lastDay: String { get { d.string(forKey: "lastDay") ?? "" } set { d.set(newValue, forKey: "lastDay") } }
    var keysToday: Int { d.integer(forKey: "keys-" + Stats.dayKey()) }
    var bestToday: Int { d.integer(forKey: "best-" + Stats.dayKey()) }
    var level: Int { Int((Double(xp) / 40).squareRoot()) + 1 }
    var xpIntoLevel: (Int, Int) { let a = 40 * (level - 1) * (level - 1), b = 40 * level * level; return (xp - a, b - a) }

    var capsOn = false
    var onLevelUp: ((Int) -> Void)?
    var onBreak: (() -> Void)?
    private var textTimes: [Date] = []
    private var recent: [Date] = []
    private var lastKey = Date()
    private var backspaceRun = 0
    private var partyUntil = Date.distantPast, dizzyUntil = Date.distantPast, munchUntil = Date.distantPast, stretchUntil = Date.distantPast
    private var activeStart = Date(), lastActive = Date.distantPast, breakShown = false

    static func dayKey(_ date: Date = Date()) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: date)
    }

    func keyDown(_ code: UInt16) {
        let now = Date()
        let today = Stats.dayKey()
        if lastDay != today {
            let y = Stats.dayKey(Calendar.current.date(byAdding: .day, value: -1, to: now)!)
            streak = lastDay == y ? streak + 1 : 1
            lastDay = today
        }
        let before = level
        xp += 1; total += 1
        d.set(keysToday + 1, forKey: "keys-" + today)
        if level > before { partyUntil = now.addingTimeInterval(3.2); onLevelUp?(level) }
        if KeyMap.isText(code) { textTimes.append(now) }
        recent.append(now); recent.removeAll { now.timeIntervalSince($0) > 0.4 }
        if recent.count >= 9 { dizzyUntil = now.addingTimeInterval(2.5) }
        if code == 51 { backspaceRun += 1; if backspaceRun >= 4 { munchUntil = now.addingTimeInterval(1.5) } } else { backspaceRun = 0 }
        if now.timeIntervalSince(lastActive) > 300 { activeStart = now; breakShown = false }
        lastActive = now; lastKey = now
        pressTick &+= 1
    }

    func dismissBreak() { activeStart = Date(); breakShown = false; stretchUntil = .distantPast }

    func tick() {
        let now = Date()
        textTimes.removeAll { now.timeIntervalSince($0) > 8 }
        let target = textTimes.count >= 4 ? Int((Double(textTimes.count) / 5 * (60.0 / 8)).rounded()) : 0
        let newWpm = Int((Double(wpm) + Double(target - wpm) * 0.35).rounded())
        if newWpm != wpm { wpm = newWpm }
        if textTimes.count >= 20 {
            if wpm > bestToday { d.set(wpm, forKey: "best-" + Stats.dayKey()) }
            if wpm > bestEver { bestEver = wpm }
        }
        if Settings.shared.breakReminders && !breakShown && now.timeIntervalSince(lastActive) < 300 && now.timeIntervalSince(activeStart) > 25 * 60 {
            breakShown = true; stretchUntil = now.addingTimeInterval(20); onBreak?()
        }
        let idle = now.timeIntervalSince(lastKey)
        let m: Mood
        if partyUntil > now { m = .party }
        else if stretchUntil > now { m = .stretch }
        else if capsOn { m = .caps }
        else if dizzyUntil > now { m = .dizzy }
        else if munchUntil > now { m = .munch }
        else if idle > 60 { m = .asleep }
        else if idle > 20 { m = .sleepy }
        else if wpm >= 80 { m = .fire }
        else if wpm >= 55 { m = .sweat }
        else { m = .happy }
        if m != mood { mood = m }
    }
}

// MARK: - Pet drawing (coordinates match a 160 x 170 canvas)

struct PetView: View {
    @ObservedObject var stats: Stats
    @State private var pressed = false
    var onHide: () -> Void

    var body: some View {
        VStack(spacing: 2) {
            TimelineView(.periodic(from: .now, by: 0.1)) { ctx in
                Canvas { g, size in
                    let k = min(size.width / 160, size.height / 170)
                    g.scaleBy(x: k, y: k)
                    draw(&g, t: ctx.date.timeIntervalSinceReferenceDate)
                }
            }
            .frame(width: 112, height: 119)
            .offset(y: pressed ? 3 : 0)
            .scaleEffect(x: 1, y: pressed ? 0.97 : 1, anchor: .bottom)

            HStack(spacing: 6) {
                Text("\(stats.wpm)").font(.system(size: 15, weight: .bold, design: .monospaced))
                Text("WPM").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            }
            Text(stats.mood.title)
                .font(.system(size: 10, weight: .semibold))
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(Capsule().fill(.regularMaterial))
        }
        .padding(8)
        .onChange(of: stats.pressTick) { _ in
            pressed = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) { pressed = false }
        }
        .contextMenu {
            Button("Hide Pet") { onHide() }
        }
    }

    private let ink = Color(red: 0.17, green: 0.13, blue: 0.05)
    private let top = Color(red: 0.965, green: 0.784, blue: 0.263)
    private let side = Color(red: 0.84, green: 0.635, blue: 0.11)

    private func circle(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
    private func stroke(_ g: inout GraphicsContext, _ p: Path, _ w: Double = 4, _ c: Color? = nil) {
        g.stroke(p, with: .color(c ?? ink), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }

    private func draw(_ g: inout GraphicsContext, t: Double) {
        let mood = stats.mood
        // flames behind
        if mood == .fire {
            let s = 1 + 0.08 * sin(t * 18)
            for (x, dir) in [(40.0, -1.0), (120.0, 1.0)] {
                var p = Path()
                p.move(to: CGPoint(x: x, y: 82))
                p.addQuadCurve(to: CGPoint(x: x + dir * 2, y: 82 - 50 * s), control: CGPoint(x: x + dir * 24, y: 60))
                p.addQuadCurve(to: CGPoint(x: x, y: 82), control: CGPoint(x: x - dir * 8, y: 50))
                g.fill(p, with: .color(.orange))
            }
        }
        // body
        g.fill(Path(ellipseIn: CGRect(x: 28, y: 154, width: 104, height: 12)), with: .color(.black.opacity(0.15)))
        g.fill(Path(roundedRect: CGRect(x: 50, y: 146, width: 20, height: 12), cornerRadius: 6), with: .color(side))
        g.fill(Path(roundedRect: CGRect(x: 90, y: 146, width: 20, height: 12), cornerRadius: 6), with: .color(side))
        g.fill(Path(roundedRect: CGRect(x: 22, y: 46, width: 116, height: 104), cornerRadius: 24), with: .color(side))
        g.fill(Path(roundedRect: CGRect(x: 33, y: 50, width: 94, height: 82), cornerRadius: 18), with: .color(top))

        let cheeks = { (g: inout GraphicsContext) in
            g.fill(self.circle(52, 99, 6), with: .color(.red.opacity(0.3)))
            g.fill(self.circle(108, 99, 6), with: .color(.red.opacity(0.3)))
        }
        let eyes = { (g: inout GraphicsContext) in
            g.fill(self.circle(64, 84, 5), with: .color(self.ink)); g.fill(self.circle(96, 84, 5), with: .color(self.ink))
        }
        func line(_ pts: [(Double, Double)]) -> Path {
            var p = Path(); p.move(to: CGPoint(x: pts[0].0, y: pts[0].1))
            for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q.0, y: q.1)) }
            return p
        }
        func quad(_ a: (Double, Double), _ c: (Double, Double), _ b: (Double, Double)) -> Path {
            var p = Path(); p.move(to: CGPoint(x: a.0, y: a.1)); p.addQuadCurve(to: CGPoint(x: b.0, y: b.1), control: CGPoint(x: c.0, y: c.1)); return p
        }

        switch mood {
        case .happy, .stretch:
            if mood == .stretch { stroke(&g, line([(58, 87), (64, 81), (70, 87)])); stroke(&g, line([(90, 87), (96, 81), (102, 87)])) } else { eyes(&g) }
            cheeks(&g); stroke(&g, quad((68, 101), (80, 112), (92, 101)))
        case .sweat:
            eyes(&g)
            var p = Path(); p.move(to: CGPoint(x: 68, y: 106))
            p.addQuadCurve(to: CGPoint(x: 80, y: 106), control: CGPoint(x: 74, y: 101))
            p.addQuadCurve(to: CGPoint(x: 92, y: 106), control: CGPoint(x: 86, y: 111))
            stroke(&g, p)
            g.fill(Path(ellipseIn: CGRect(x: 112, y: 60 + (t.truncatingRemainder(dividingBy: 1.2)) * 6, width: 8, height: 12)), with: .color(.blue.opacity(0.7)))
        case .fire:
            stroke(&g, line([(55, 74), (70, 79)])); stroke(&g, line([(105, 74), (90, 79)]))
            eyes(&g)
            var m = quad((66, 99), (80, 117), (94, 99)); m.closeSubpath(); g.fill(m, with: .color(ink))
        case .dizzy:
            stroke(&g, line([(58, 78), (70, 90)])); stroke(&g, line([(70, 78), (58, 90)]))
            stroke(&g, line([(90, 78), (102, 90)])); stroke(&g, line([(102, 78), (90, 90)]))
            var p = Path(); p.move(to: CGPoint(x: 66, y: 106))
            for i in 0..<4 { let x = 66 + Double(i) * 7; p.addQuadCurve(to: CGPoint(x: x + 7, y: 106), control: CGPoint(x: x + 3.5, y: i % 2 == 0 ? 101 : 111)) }
            stroke(&g, p)
        case .munch:
            stroke(&g, line([(58, 87), (64, 81), (70, 87)])); stroke(&g, line([(90, 87), (96, 81), (102, 87)]))
            let ry = Int(t * 9) % 2 == 0 ? 8.0 : 3.0
            g.fill(Path(ellipseIn: CGRect(x: 70, y: 104 - ry, width: 20, height: ry * 2)), with: .color(ink))
            cheeks(&g)
        case .caps:
            stroke(&g, line([(58, 79), (69, 85), (58, 91)])); stroke(&g, line([(102, 79), (91, 85), (102, 91)]))
            g.fill(circle(80, 105, 4), with: .color(ink))
            for x in [27.0, 133.0] { g.fill(circle(x, 88, 11), with: .color(top)); g.stroke(circle(x, 88, 11), with: .color(side), lineWidth: 3) }
        case .sleepy:
            stroke(&g, line([(57, 86), (71, 86)])); stroke(&g, line([(89, 86), (103, 86)]))
            stroke(&g, line([(74, 106), (86, 106)]))
        case .asleep:
            stroke(&g, quad((57, 84), (64, 92), (71, 84))); stroke(&g, quad((89, 84), (96, 92), (103, 84)))
            g.fill(circle(80, 106, 3.5), with: .color(ink))
            let ph = t.truncatingRemainder(dividingBy: 2.2) / 2.2
            g.draw(Text("z").font(.system(size: 18, weight: .heavy)).foregroundColor(.gray.opacity(1 - ph)), at: CGPoint(x: 122 + ph * 10, y: 44 - ph * 18))
        case .party:
            for x in [64.0, 96.0] { g.draw(Text("★").font(.system(size: 16)).foregroundColor(ink), at: CGPoint(x: x, y: 84)) }
            var m = quad((64, 99), (80, 118), (96, 99)); m.closeSubpath(); g.fill(m, with: .color(ink))
            cheeks(&g)
            let colors: [Color] = [.red, .blue, .green, .orange, .purple, .pink]
            for i in 0..<10 {
                let a = Double(i) * 0.63 + t * 2
                let x = 80 + cos(a) * 70, y = 70 + sin(a * 1.3) * 55
                g.fill(Path(CGRect(x: x, y: y, width: 5, height: 5)), with: .color(colors[i % colors.count]))
            }
        }
    }
}

// MARK: - Floating pet window

final class DraggableHostingView<Content: View>: NSHostingView<Content> {
    override var mouseDownCanMoveWindow: Bool { true }
}

final class PetWindow {
    private var panel: NSPanel?

    func show(onHide: @escaping () -> Void) {
        if panel == nil {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 140, height: 180),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isFloatingPanel = true
            p.level = .floating
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = false
            p.isMovableByWindowBackground = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            p.hidesOnDeactivate = false
            p.contentView = DraggableHostingView(rootView: PetView(stats: Stats.shared, onHide: onHide))
            if !p.setFrameUsingName("ClackPet"), let screen = NSScreen.main {
                let f = screen.visibleFrame
                p.setFrameOrigin(NSPoint(x: f.maxX - 160, y: f.minY + 20))
            }
            p.setFrameAutosaveName("ClackPet")
            panel = p
        }
        panel?.orderFrontRegardless()
    }

    func hide() { panel?.orderOut(nil) }
}
