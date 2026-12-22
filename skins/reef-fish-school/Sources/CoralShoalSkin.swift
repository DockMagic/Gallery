import DockMagicKit
import SwiftUI

struct CoralShoalSkin: DockSkin {
    let id = "coral-shoal"
    let name = "Coral Shoal"
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear,
                   selected: Color.black.opacity(0.09), text: .white,
                   secondaryText: ink(0xf5ffff), separator: ink(0xd2ffff))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9) }
    func background(_ c: SkinContext) -> some View { Reef(c: c) }
}

func ink(_ rgb: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: opacity)
}
func unit(_ x: CGFloat) -> CGFloat { min(1, max(0, x)) }
func ease(_ x: CGFloat) -> CGFloat {
    let a = unit(x)
    return a * a * (3 - 2 * a)
}

struct Lagoon {
    let size: CGSize
    let side: Bool
    let obstacles: [CGRect]
    let start: CGFloat
    let end: CGFloat
    var width: CGFloat { size.width }
    var height: CGFloat { size.height }
    var depth: CGFloat { side ? width : height }
    static let deepWater = 0x002036
    static let glassOpacity = 0.74
    static let crossingOpacity = 0.045

    var scale: CGFloat { min(1.38, depth / 77) }
    var bounds: CGRect { CGRect(origin: .zero, size: size) }

    init(size: CGSize, side: Bool, pin: CGRect?, obstacles: [CGRect]) {
        self.obstacles = obstacles
        self.size = size
        self.side = side
        start = side ? (pin?.maxY ?? 0) + 1 : 0
        let limit = side ? size.height : size.width
        end = (obstacles.map { side ? $0.minY : $0.minX }.min() ?? limit) - 1
    }
    func low(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
    func high(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }
    func distance(_ a: CGFloat, from r: CGRect) -> CGFloat {
        max(0, low(r) - a, a - high(r))
    }
}

// Blend from the current positions, including when crossing several tiles in succession.
struct Current {
    var weights: [(CGRect, CGFloat)] = []
    var target: CGRect?
    var began: TimeInterval = 0

    func active(at time: TimeInterval) -> [(CGRect, CGFloat)] {
        let progress = ease((time - began) / 1.65)
        var result = weights.map { ($0.0, $0.1 * (1 - progress)) }
        if let target { result.append((target, progress)) }
        return result.filter { $0.1 > 0.001 }
    }
}

private struct Reef: View {
    let c: SkinContext
    @State private var flow: Current?
    @Environment(\.accessibilityReduceMotion) private var still

    var focus: CGRect? {
        guard let index = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(index) else { return nil }
        return c.tiles[index]
    }
    var body: some View {
        let scene = Lagoon(size: c.size, side: c.edge != .bottom, pin: c.pinButton,
                           obstacles: [c.addButton, c.settingsButton, c.separator].compactMap { $0 })
        let hover = focus
        let stream = flow ?? Current(target: hover)
        let gardens = scene.gardens(c.tiles)
        // Only redraw colonies reached by the current or still returning to rest.
        let changing = gardens.filter { plant in
            if let hover, scene.near(plant, hover) { return true }
            return stream.weights.contains { scene.near(plant, $0.0) }
        }
        ZStack {
            Canvas { g, _ in
                scene.backdrop(&g)
                scene.pearls(&g, obstacles: [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 })
                for plant in gardens where scene.side { plant.ledge(&g) }
                for tile in c.tiles { plate(&g, tile, button: false) }
                if let tile = hover { wake(&g, tile, pressed: c.pressedIndex != nil) }
                for plant in gardens where !changing.contains(plant) { scene.draw(plant,in:&g,bend:0) }
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, _ in
                    let currents = still ? (hover.map { [($0, CGFloat(1))] } ?? []) :
                        stream.active(at: Date.timeIntervalSinceReferenceDate)
                    scene.rays(&g, t)
                    for plant in changing {
                        let bend = scene.sway(plant, currents, t)
                        scene.draw(plant,in:&g,bend:bend)
                    }
                    let school = scene.swimmers(currents,t)
                    for fish in school {
                        // Dive into the shaded water only while crossing a label area.
                        let d = scene.side ? fish.center.x : fish.center.y
                        let margin = min(d,scene.depth-d)/scene.scale
                        var layer = g
                        layer.opacity = 1 - (1-Lagoon.crossingOpacity)*ease((margin - (scene.side ? 10.5 : 14))/5)
                        fish.draw(&layer)
                    }
                    if let tile = hover { scene.scouts(&g,tile,t,school:school) }
                }
            }
            Canvas { g, _ in
                for (frame, over, down) in [
                    (c.pinButton, c.hoveredControl == .pin, c.pressedControl == .pin),
                    (c.addButton, c.hoveredControl == .add, c.pressedControl == .add),
                    (c.settingsButton, c.hoveredControl == .settings, c.pressedControl == .settings)
                ] {
                    if let frame {
                        plate(&g, frame, button: true)
                        if over || down { wake(&g, frame, pressed: down) }
                    }
                }
            }
        }
        .onChange(of: hover) { previous, next in
            let now = Date.timeIntervalSinceReferenceDate
            let old = (flow ?? Current(target: previous)).active(at: now)
            flow = Current(weights: old, target: next, began: now)
        }
    }

    func plate(_ g: inout GraphicsContext, _ r: CGRect, button: Bool) {
        let radius = min(r.width, r.height) * (button ? 0.32 : 0.165)
        let path = Path(roundedRect: r, cornerRadius: radius)
        if button {
            g.fill(path, with: .color(ink(0x002539,0.78)))
            g.stroke(path,with:.color(ink(0xdbffff,0.65)),lineWidth:0.8)
            return
        }
        let side = c.edge != .bottom
        let across = side ? r.width : r.height
        let inset = across * 0.045
        let glass = r.insetBy(dx:side ? inset : 1,dy:side ? 1 : inset)
        let shade = Path(roundedRect:glass,cornerRadius:radius*1.15)
        let deep = ink(Lagoon.deepWater,Lagoon.glassOpacity)
        let rim = ink(0x005867,0.09)
        let gradient = Gradient(stops:[
            .init(color:rim, location:0), .init(color:deep, location:0.14),
            .init(color:deep, location:0.86), .init(color:rim, location:1)
        ])
        let end = side ? CGPoint(x:glass.maxX,y:glass.minY) : CGPoint(x:glass.minX,y:glass.maxY)
        g.fill(shade,with:.linearGradient(gradient,startPoint:glass.origin,endPoint:end))
        g.stroke(shade,with:.color(ink(0xc2ffff,0.42)),lineWidth:0.8)
    }

    func wake(_ g: inout GraphicsContext, _ r: CGRect, pressed: Bool) {
        let u = min(1.3, min(r.width, r.height) / 62)
        let radius = u * 14
        let path = Path(roundedRect: r.insetBy(dx: -u, dy: -u), cornerRadius: radius)
        g.stroke(path, with: .color(ink(0x00536b)), lineWidth: 6 * u)
        g.stroke(path, with: .color(ink(pressed ? 0xffac37 : 0x29fff5)), lineWidth: 4.2 * u)
        g.stroke(path, with: .color(ink(0xfffee0)), lineWidth: 1.45 * u)
        // Curl two whitecaps around opposite corners of the current.
        for turn in [false, true] {
            var a = g
            a.translateBy(x: turn ? r.maxX : r.minX, y: turn ? r.maxY : r.minY)
            a.scaleBy(x: turn ? -u : u, y: turn ? -u : u)
            var p = Path()
            p.move(to: CGPoint(x: -1, y: 26))
            p.addCurve(to: CGPoint(x: 15, y: -2), control1: CGPoint(x: -3, y: 6), control2: CGPoint(x: -2, y: -3))
            p.addQuadCurve(to: CGPoint(x: 34, y: -1), control: CGPoint(x: 22, y: 0.8))
            p.addCurve(to: CGPoint(x: 0, y: 27), control1: CGPoint(x: 14, y: 5), control2: CGPoint(x: 4, y: -2))
            a.fill(p, with: .color(ink(0xffe673)))
            bubble(&a, 6, 6, 3.4)
            bubble(&a, 13, 3, 1.8)
        }
    }
}

func bubble(_ g: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
    let b = Path(ellipseIn: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r))
    g.fill(b, with: .color(ink(0x23ddec, 0.55)))
    g.stroke(b, with: .color(ink(0xd9ffff)), lineWidth: max(0.8, r * 0.29))
    g.fill(Path(ellipseIn: CGRect(x: x-r*0.62, y: y-r*0.64, width: r*0.79, height: r*0.72)), with: .color(.white))
}
