import DockMagicKit
import SwiftUI

struct PendulumChoir: DockWidget {
    let id = "pendulum-choir"
    let name = "Pendulum Choir"
    let symbol = "metronome"
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var previewExamples: [String] { ["Top view", "Restart"] }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 580, height: 390),
                    min: CGSize(width: 456, height: 316),
                    max: CGSize(width: 720, height: 480))
    }
    func tile(_ c: TileContext) -> some View { ChoirTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Gallery(c: c) }
}

struct Settings: Codable {
    var speed = 1.0
    var spread = 5.0
    var top = false

    static func read(_ string: String?) -> Self {
        guard let string, var s = try? JSONDecoder().decode(Self.self, from: Data(string.utf8)) else { return Self() }
        s.speed = min(2, max(0.25, s.speed))
        s.spread = min(9, max(1, s.spread.rounded()))
        return s
    }
    var encoded: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
    // Each successive bob completes one more swing per reunion.
    var cycles: Double { 84 - 6 * spread }
    var reunion: Double { cycles * 2.4 }
    func length(_ index: Int) -> Double {
        let ratio = cycles / (cycles + Double(index))
        return ratio * ratio
    }
    func angle(_ index: Int, _ time: Double) -> Double {
        let turns = time.truncatingRemainder(dividingBy: reunion) / reunion
        return 0.69 * cos(2 * .pi * turns * (cycles + Double(index)))
    }
}

struct Movement {
    var settings: Settings
    var origin = ProcessInfo.processInfo.systemUptime
    var offset = 0.0
    func elapsed(_ now: Double) -> Double { offset + (now - origin) * settings.speed }
    mutating func change(_ next: Settings, at now: Double) {
        offset = next.spread == settings.spread ? elapsed(now) : 0
        origin = now
        settings = next
    }
}

@MainActor final class Choir: ObservableObject {
    static let shared = Choir()
    @Published var motion: Movement
    var save: Task<Void, Never>?
    init(preview: Bool = false) {
        motion = Movement(settings: Settings())
        if !preview {
            Task {
                let saved = try? await DM.storageGet("choir")
                if save == nil { motion.settings = Settings.read(saved) }
            }
        }
    }
    func set(_ next: Settings) {
        motion.change(next, at: ProcessInfo.processInfo.systemUptime)
        save?.cancel()
        save = Task {
            await Task.yield()
            if !Task.isCancelled, let value = next.encoded { try? await DM.storageSet("choir", value) }
        }
    }
    func restart() { motion = Movement(settings: motion.settings) }
}

private let ink = Color(red: 0.19, green: 0.17, blue: 0.15)
private let copper = Color(red: 0.63, green: 0.29, blue: 0.14)
private let wall = LinearGradient(colors: [Color(red: 1, green: 0.99, blue: 0.96),
    Color(red: 0.95, green: 0.93, blue: 0.89), Color(red: 0.87, green: 0.84, blue: 0.79)],
    startPoint: .topLeading, endPoint: .bottomTrailing)

struct Sculpture: View {
    let settings: Settings
    let time: Double
    let tile: Bool
    let top: Bool

    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            let count = tile ? 5 : 15
            let pitch = w / (Double(count) + (tile ? 0.55 : 1))
            let r = min(pitch * 0.407, h * 0.158)
            let pivot = top ? h * 0.5 : h * 0.095
            let reach = top ? (h * 0.44 - r) : h * 0.79 - r
            let shift = pitch * 0.085
            func line(_ p: CGPoint, _ q: CGPoint, _ color: Color, _ width: Double) {
                var path = Path()
                path.move(to: p)
                path.addLine(to: q)
                g.stroke(path, with: .color(color), lineWidth: width)
            }
            func disk(_ p: CGPoint, _ radius: Double) -> Path {
                Path(ellipseIn: CGRect(x: p.x-radius, y: p.y-radius, width: radius*2, height: radius*2))
            }
            let inset = (w - pitch * Double(count-1))/2
            if !top {
                line(CGPoint(x: inset*0.48, y: pivot), CGPoint(x: w-inset*0.48, y: pivot), ink.opacity(0.55), tile ? 0.8 : 1.4)
            }
            for i in 0..<count {
                let index = tile ? i*3 : i
                let a = settings.angle(index, time)
                let l = settings.length(index)
                let depth = sin(a) / sin(0.69)
                let p = CGPoint(x: inset + pitch * Double(i), y: pivot)
                let y = top ? depth * reach : reach * (cos(a) + depth * 0.235)
                let b = CGPoint(x: p.x + (top ? 0 : shift * depth * l), y: pivot + l*y)
                let distance = top ? 0.7 : 0.68 - 0.32*depth
                let shadow = CGPoint(x: b.x + r*0.44*distance, y: b.y + r*distance)
                let blur = r*(1.12 + 0.52*distance)
                line(p, shadow, ink.opacity(0.11), tile ? 1 : 2.6)
                g.fill(disk(shadow, blur), with: .radialGradient(Gradient(colors: [
                    ink.opacity(0.45), ink.opacity(0.26), ink.opacity(0)]), center: shadow, startRadius: 0, endRadius: blur))
                line(p, b, ink.opacity(0.78), tile ? 0.75 : 0.95)
                g.fill(disk(p, tile ? 1.1 : 2.3), with: .color(ink))
                let ball = disk(b,r)
                let light = CGPoint(x: b.x-r*0.34, y: b.y-r*0.49)
                g.fill(ball, with: .radialGradient(Gradient(stops: [
                    .init(color: .white, location: 0),
                    .init(color: Color(white: 0.94), location: 0.13),
                    .init(color: Color(red: 0.55, green: 0.60, blue: 0.65), location: 0.31),
                    .init(color: Color(red: 0.16, green: 0.19, blue: 0.23), location: 0.50),
                    .init(color: Color(white: 0.07), location: 0.57),
                    .init(color: Color(white: 0.48), location: 0.71),
                    .init(color: Color(red: 0.91, green: 0.89, blue: 0.84), location: 0.88),
                    .init(color: Color(white: 0.22), location: 1)
                ]), center: light, startRadius: 0, endRadius: r*1.62))
                g.stroke(ball, with: .color(ink.opacity(0.66)), lineWidth: 0.65)
                g.fill(disk(light,r*0.14), with: .color(.white))
            }
        }
        .accessibilityLabel(tile ? "Five swinging pendulums" : "Fifteen swinging pendulums")
    }
}

struct ChoirTile: View {
    let c: TileContext
    @ObservedObject var choir: Choir
    init(c: TileContext) {
        self.c = c
        choir = c.isPreview ? Choir(preview: true) : .shared
    }
    var body: some View {
        let m = choir.motion
        let shape = RoundedRectangle(cornerRadius: min(c.size.height,c.size.width)*0.19)
        DMAnimation(c, fps: 12) { _ in
            Sculpture(settings: m.settings, time: c.isPreview ? 9.6 : m.elapsed(ProcessInfo.processInfo.systemUptime), tile: true, top: false)
        }
        .padding(2)
        .background(wall)
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? copper : .white.opacity(c.isHovered ? 1 : 0.45), lineWidth: c.isHovered || c.isPopupOpen ? 2 : 0.7))
        .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.055 : 0)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .padding(1)
    }
}

struct Gallery: View {
    let c: PopupContext
    @ObservedObject var choir: Choir
    init(c: PopupContext) {
        self.c = c
        choir = c.isPreview ? Choir(preview: true) : .shared
    }
    func control(_ title: String, _ value: String, _ key: WritableKeyPath<Settings,Double>, _ range: ClosedRange<Double>, _ step: Double) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title).fontWeight(.medium)
                Spacer()
                Text(value).monospacedDigit().foregroundStyle(copper).bold()
            }
            Slider(value: Binding(get: { choir.motion.settings[keyPath:key] }, set: { v in
                var s = choir.motion.settings
                s[keyPath:key] = (v / step).rounded() * step
                choir.set(s)
            }), in: range).accessibilityLabel(title)
        }
    }
    var body: some View {
        let m = choir.motion
        let s = m.settings
        let top = c.isPreview ? c.previewExample == "Top view" : s.top
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Text("Pendulum Choir").font(.system(size: 22, weight: .medium, design: .serif))
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    ForEach([false,true], id: \.self) { mode in
                        Button {
                            var next = s
                            next.top = mode
                            choir.set(next)
                        } label: {
                            Text(mode ? "Top" : "Side").frame(width: 48, height: 27)
                                .foregroundStyle(mode == top ? .white : ink)
                                .background(mode == top ? ink : .clear, in: Capsule())
                        }.accessibilityAddTraits(mode == top ? .isSelected : [])
                    }
                }.padding(2).background(ink.opacity(0.08), in: Capsule())
                Button(action: choir.restart) {
                    Label("Restart", systemImage: "arrow.counterclockwise")
                        .padding(.horizontal, 11).frame(height: 31)
                        .background(Capsule().strokeBorder(ink.opacity(0.32)))
                }.keyboardShortcut("r", modifiers: [])
            }.buttonStyle(.plain)
            DMAnimation(c, fps: 30) { _ in
                let sample = c.previewExample == "Restart" ? 0.0 : 9.6
                Sculpture(settings: s, time: c.isPreview ? sample : m.elapsed(ProcessInfo.processInfo.systemUptime), tile: false, top: top)
            }
            HStack(spacing: 32) {
                control("Speed", String(format: "%.2f×", s.speed), \.speed, 0.25...2, 0.05)
                control("Spread", "\(Int(s.spread))", \.spread, 1...9, 1)
            }.padding(.horizontal, 16).padding(.vertical, 10)
                .background(.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 14))
        }
        .font(.system(size: 13)).foregroundStyle(ink).tint(copper)
        .padding(18).background(wall).environment(\.colorScheme, .light)
    }
}
