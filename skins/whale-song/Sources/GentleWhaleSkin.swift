import DockMagicKit
import SwiftUI

struct GentleWhaleSkin: DockSkin {
    let id = "gentle-whale"
    let name = "Gentle Whale"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: Color.white.opacity(0.08), text: .white,
                   secondaryText: .white, separator: Color.sea(0x94e6ff, 0.6))
    }

    func background(_ c: SkinContext) -> some View {
        let sea = Lagoon(c)
        return ZStack {
            Canvas { g, _ in sea.water(&g) }
            DMAnimation(c, fps: 8) { time in
                Canvas { g, _ in sea.swim(&g, time) }
            }
        }
    }
}

extension Color {
    static func sea(_ rgb: Int, _ opacity: Double = 1) -> Color {
        Color(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255,
              blue: Double(rgb & 255) / 255, opacity: opacity)
    }
}

extension CGPoint {
    init(_ x: Double, _ y: Double) { self.init(x: x, y: y) }
}
extension CGRect {
    var center: CGPoint { CGPoint(midX, midY) }
    func pad(_ d: Double) -> CGRect { insetBy(dx: -d, dy: -d) }
}

extension GraphicsContext {
    mutating func paint(_ path: Path, _ rgb: Int, _ alpha: Double = 1) {
        fill(path, with: .color(.sea(rgb, alpha)))
    }
    mutating func ink(_ path: Path, _ rgb: Int, _ width: Double, _ alpha: Double = 1) {
        stroke(path, with: .color(.sea(rgb, alpha)),
               style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    mutating func dot(_ p: CGPoint, _ r: Double, _ rgb: Int, _ alpha: Double = 1) {
        paint(Path(ellipseIn: CGRect(origin: p, size: .zero).pad(r)), rgb, alpha)
    }
    mutating func wash(_ path: Path, _ from: CGPoint, _ to: CGPoint, _ colors: [Color]) {
        fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: from, endPoint: to))
    }
}

func mix(_ a: Double, _ b: Double, _ f: Double) -> Double { a + (b-a)*f }
func unit(_ a: Double) -> Double { a - floor(a) }
func smooth(_ f: Double) -> Double {
    let x = max(0, min(1, f))
    return x*x*(3-2*x)
}

struct Lagoon {
    let area: CGRect
    let lane: CGRect
    let side: Bool
    let mirror: Bool
    let tiles: [CGRect]
    let controls: [CGRect]
    let target: CGRect?
    let button: Bool
    let pressed: Bool

    init(_ c: SkinContext) {
        area = CGRect(origin: .zero, size: c.size)
        side = c.edge != .bottom
        mirror = c.edge == .right
        tiles = c.tiles
        let parts = [c.addButton, c.settingsButton, c.pinButton].compactMap { $0 }
        controls = parts
        lane = Lagoon.clearWater(area, side, parts + [c.separator].compactMap { $0 })
        pressed = c.pressedIndex != nil || c.pressedControl != nil
        let control = c.pressedControl ?? c.hoveredControl
        button = control != nil
        switch control {
        case .add: target = c.addButton
        case .settings: target = c.settingsButton
        case .pin: target = c.pinButton
        default:
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                target = c.tiles[i]
            } else { target = nil }
        }
    }

    static func clearWater(_ bounds: CGRect, _ vertical: Bool, _ obstacles: [CGRect]) -> CGRect {
        let end = (vertical ? bounds.height : bounds.width)-1
        var lo = 1.0, hi = 1.0, start = 1.0
        for r in obstacles.sorted(by: { vertical ? $0.minY < $1.minY : $0.minX < $1.minX }) {
            let cut = (vertical ? r.minY : r.minX) - 2
            if cut-start > hi-lo { lo = start; hi = cut }
            start = max(start, (vertical ? r.maxY : r.maxX)+2)
        }
        if end-start > hi-lo { lo = start; hi = end }
        return vertical ? CGRect(x: 1, y: lo, width: bounds.width-2, height: max(0,hi-lo))
                        : CGRect(x: lo, y: 1, width: max(0,hi-lo), height: bounds.height-2)
    }

    func swim(_ g: inout GraphicsContext, _ t: Double) {
        let route = Passage(lane, side: side)
        if route.scale > 0 {
            snow(&g, t)
            var pose = route.position(t)
            if mirror { pose = Pose(head: CGPoint(2*lane.midX-pose.head.x,pose.head.y), heading: pose.heading) }
            school(&g, t, pose, route.scale)
            let flip = side ? mirror : pose.heading < 0
            var whale = g
            whale.translateBy(x: pose.head.x, y: pose.head.y)
            whale.scaleBy(x: flip ? -route.scale : route.scale, y: route.scale)
            let gaze = target.map { CGPoint(($0.midX-pose.head.x) * Double(flip ? -1 : 1) / route.scale,
                                            ($0.midY-pose.head.y) / route.scale) }
            Humpback(t: t, gaze: gaze, turn: pose.heading, span: route.span).draw(&whale, side: side)
        }
        for r in tiles + controls {
            let glass = Path(roundedRect: r, cornerRadius: min(r.width, r.height)*0.21)
            g.paint(glass, 0x010b26, r == target ? 0.52 : 0.435)
            g.ink(glass, 0x99eaff, 0.65, 0.16)
        }
        if let r = target {
            echo(&g, r, t)
        }
    }

    static func wave(_ t: Double, _ n: Int) -> Double { unit(t / 5.4 + Double(n)/3 + 0.16) }

    func echo(_ g: inout GraphicsContext, _ rect: CGRect, _ t: Double) {
        let short = min(rect.width, rect.height)
        let outer = rect.pad(min(short * 0.048, button ? 0 : 1.65))
        let energy = pressed ? 1.25 : 1.0
        let rim = Path(ellipseIn: outer)
        g.paint(rim, 0x00bcf9, energy * 0.16)
        // Let the crest shine at the perimeter. Under labels it becomes a soft echo.
        let wash = Gradient(stops: [
            .init(color: .sea(0x33dfff, 1), location: 0),
            .init(color: .sea(0x46dcff, 0.41), location: 0.15),
            .init(color: .sea(0x46dcff, 0.41), location: 0.85),
            .init(color: .sea(0x8cffff, 1), location: 1)
        ])
        let edge = GraphicsContext.Shading.linearGradient(wash, startPoint: CGPoint(rect.midX,outer.minY),
                                                        endPoint: CGPoint(rect.midX,outer.maxY))
        g.ink(rim, 0x16ddff, button ? 1.6 : 3.35, 0.29*energy)
        g.stroke(rim, with: edge, lineWidth: button ? 1 : 1.7)
        for n in 0..<3 {
            let f = Lagoon.wave(t,n)
            let k = 0.18 + 0.82*f
            let band = Path(ellipseIn: outer.insetBy(dx: outer.width*(1-k)/2, dy: outer.height*(1-k)/2))
            let a = smooth(f*5)*smooth((1-f)*5)
            g.ink(band, 0x40daf9, button ? 0.85 : 1.35, (0.19+0.21*f)*a*energy)
        }
    }
}
