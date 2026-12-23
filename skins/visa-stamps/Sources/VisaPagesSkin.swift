import DockMagicKit
import SwiftUI

struct VisaPagesSkin: DockSkin {
    let id = "visa-pages"
    let name = "Visa Pages"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 17) }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear,
                   selected: Color.indigo.opacity(0.06),
                   text: Color(red: 0.09, green: 0.10, blue: 0.17),
                   secondaryText: Color(red: 0.19, green: 0.24, blue: 0.27),
                   separator: sea.opacity(0.88))
    }
    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        return ZStack(alignment: .topLeading) {
            Stock(last: c.tiles.last, side: side)
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                Impression(c: c, index: i, side: side)
                    .frame(width: r.width, height: r.height)
                    .position(x: r.midX, y: r.midY)
            }
            Binding(side: side)
        }.frame(width: c.size.width, height: c.size.height)
        .clipShape(RoundedRectangle(cornerRadius: 17))
    }
}

private let ivory = Color(red: 1, green: 0.965, blue: 0.856)
private let sea = Color(red: 0.01, green: 0.44, blue: 0.44)

private struct Stock: View {
    let last: CGRect?
    let side: Bool
    var body: some View {
        Canvas { g, size in
            let w = side ? size.height : size.width
            let h = side ? size.width : size.height
            if side {
                g.translateBy(x: h, y: 0)
                g.rotate(by: .degrees(90))
            }
            let page = Path(CGRect(x: 0, y: 0, width: w, height: h))
            let buff = Color(red: 0.89, green: 0.81, blue: 0.63)
            g.fill(page, with: .linearGradient(Gradient(colors: [buff, ivory, ivory, ivory, buff]),
                                              startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            // Two banks of engraved curves drift in and out of phase.
            let unit = max(0.75, h / 50)
            for direction: CGFloat in [-1, 1] {
                var waves = Path()
                for row in -5...30 {
                    let y = CGFloat(row) * 2.05 * unit
                    var x = -36 * unit + direction * y * 0.74
                    waves.move(to: CGPoint(x: x, y: y))
                    while x < w {
                        waves.addCurve(to: CGPoint(x: x+34*unit, y: y),
                                       control1: CGPoint(x: x+11*unit, y: y-16*unit),
                                       control2: CGPoint(x: x+23*unit, y: y+16*unit))
                        x += 34*unit
                    }
                }
                g.stroke(waves, with: .color(sea.opacity(0.29)), lineWidth: 0.39*unit)
            }
            let end = (side ? last?.maxY : last?.maxX) ?? 0
            for x in (end > 5*h ? [end*0.23, end*0.73] : [end*0.45]) where end > 1.6*h {
                var petals = Path()
                for j in 0..<24 {
                    let angle = CGFloat(j) * .pi / 24
                    let oval = CGRect(x: -h*0.61, y: -h*0.23, width: h*1.22, height: h*0.46)
                    petals.addEllipse(in: oval, transform: CGAffineTransform(translationX: x, y: h*0.55).rotated(by: angle))
                }
                g.stroke(petals, with: .color(sea.opacity(0.23)), lineWidth: 0.37*unit)
            }
            g.fill(page, with: .linearGradient(Gradient(colors: [.clear, ivory.opacity(0.82)]),
                startPoint: CGPoint(x: end, y: 0), endPoint: CGPoint(x: end+9, y: 0)))
        }
    }
}

private struct Binding: View {
    let side: Bool
    var body: some View {
        Canvas { g, size in
            let h = side ? size.width : size.height
            let w = side ? size.height : size.width
            let unit = min(1.45, max(0.8, h / 50))
            if side {
                g.translateBy(x: h, y: 0)
                g.rotate(by: .degrees(90))
            }
            let y = (side ? 1.85 : 2.45)*unit
            let thread = Color(red: 0.42, green: 0.26, blue: 0.13)
            var strand = Path()
            var holes = Path()
            var stitches = Path()
            strand.move(to: CGPoint(x: 0, y: y))
            strand.addLine(to: CGPoint(x: w, y: y))
            for x in stride(from: 9*unit, to: w, by: 10*unit) {
                holes.addEllipse(in: CGRect(x: x-unit, y: y-unit, width: 2*unit, height: 2*unit))
                stitches.move(to: CGPoint(x: x, y: y))
                stitches.addQuadCurve(to: CGPoint(x: x+6.7*unit, y: y),
                                      control: CGPoint(x: x+3*unit, y: y-0.82*unit))
            }
            g.stroke(strand, with: .color(thread.opacity(0.55)), lineWidth: 0.63*unit)
            g.stroke(stitches.offsetBy(dx: 0, dy: 0.72), with: .color(ivory), lineWidth: unit)
            g.stroke(stitches, with: .color(thread.opacity(0.88)), lineWidth: 1.05*unit)
            g.fill(holes.offsetBy(dx: 0, dy: 0.64), with: .color(.white.opacity(0.8)))
            g.fill(holes, with: .color(thread))
        }
    }
}

struct StampPhase {
    var strength: Double
    var lift: CGFloat
    var gloss: Double
    init(active: Bool, elapsed t: Double) {
        let impact = min(1, max(0, t / 0.17))
        let dry = min(1, max(0, (t - 0.17) / 1.12))
        strength = active ? 0.42 + 0.58*impact - 0.16*dry : max(0, 1-t/0.64)*0.84
        let rebound = min(1, max(0, (t - 0.17)/0.22))
        lift = active ? 1 - impact*impact + 0.23*pow(sin(.pi*rebound), 2) : 0
        gloss = active ? impact*(1-dry)*(1-dry) : 0
    }
}

private struct Impression: View {
    let c: SkinContext
    let index: Int
    let side: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var start: Date?
    private var pressed: Bool { c.pressedIndex == index }
    private var active: Bool { pressed || c.hoveredIndex == index }
    var body: some View {
        ZStack {
            printInk(nil)
            if let start, !reduced {
                DMAnimation(c, fps: 18) { _ in
                    printInk(StampPhase(active: active, elapsed: Date().timeIntervalSince(start)))
                }
            } else if active {
                printInk(StampPhase(active: active, elapsed: c.isPreview && active ? 0.17 : 2))
            }
        }
        .onChange(of: active) { _, _ in
            start = reduced ? nil : Date()
        }
        .task(id: start) {
            guard start != nil else { return }
            do {
                try await Task.sleep(for: .milliseconds(active ? 1310 : 660))
                if !Task.isCancelled { start = nil }
            } catch { return }
        }
    }

    func printInk(_ animation: StampPhase?) -> some View {
        Canvas { g, size in
            let colors = [Color(red: 0.32, green: 0.105, blue: 0.55),
                          Color(red: 0, green: 0.34, blue: 0.34),
                          Color(red: 0.67, green: 0.19, blue: 0.07)]
            let ink = colors[index % 3]
            let tile = CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4)
            let mark = StampLayout(tile: tile, side: side, index: index)
            let k = mark.scale
            let phase = animation ?? StampPhase(active: false, elapsed: 2)
            let wet = pressed ? 1 : phase.strength
            let lift = pressed ? 0 : phase.lift
            let gloss = phase.gloss
            let r = mark.outer
            let radius = 7*k
            g.translateBy(x: r.midX, y: r.midY)
            g.rotate(by: .radians(mark.angle))
            g.translateBy(x: -r.midX, y: -r.midY)
            let edge = Path(roundedRect: r, cornerRadius: radius)
            let inner = Path(roundedRect: mark.inner, cornerRadius: 4.6*k)
            let ticks = Path(roundedRect: r.insetBy(dx: side ? 1.55*k : 1.12*k, dy: 1.55*k), cornerRadius: 5.75*k)
            if animation == nil {
                g.fill(edge, with: .color(ivory.opacity(0.77)))

                g.stroke(edge.offsetBy(dx: 0, dy: 0.9*k), with: .color(.brown.opacity(0.16)), lineWidth: 2.9*k)
                g.stroke(edge.offsetBy(dx: 0, dy: -0.8*k), with: .color(.white.opacity(0.72)), lineWidth: 2*k)
                // Erase pigment, letting the original paper show through each dry patch.
                g.drawLayer { layer in
                    let pressure = Gradient(colors: [ink, ink.opacity(0.89), ink.opacity(0.53)])
                    let heavy = index.isMultiple(of: 2) ? r.minX : r.maxX
                    let dye = GraphicsContext.Shading.linearGradient(pressure,
                        startPoint: CGPoint(x: heavy, y: r.minY),
                        endPoint: CGPoint(x: 2*r.midX-heavy, y: r.maxY))
                    layer.stroke(edge, with: dye, lineWidth: 1.86*k)
                    layer.stroke(inner, with: dye, lineWidth: 1.04*k)
                    layer.stroke(ticks, with: .color(ink.opacity(0.89)),
                        style: StrokeStyle(lineWidth: 0.84*k, dash: [3.6*k, 4.6*k], dashPhase: CGFloat(index)*3))
                    var seed = UInt64(index+37)
                    func noise() -> CGFloat {
                        seed = seed &* 1664525 &+ 1013904223
                        return CGFloat((seed >> 12) & 65535) / 65535
                    }
                    var grain = Path()
                    var deposits = Path()
                    var patches = [CGPoint]()
                    for i in 0..<4 {
                        let horizontal = i < 2
                        let length = horizontal ? r.width : r.height
                        let sign: CGFloat = i.isMultiple(of: 2) ? 1 : -1
                        func point(_ t: CGFloat, _ d: CGFloat) -> CGPoint {
                            let corner = max(0, radius - min(t, length-t))
                            let curve = radius - sqrt(max(0, radius*radius - corner*corner))
                            let cross = (d*k + curve)*sign
                            if horizontal { return CGPoint(x: r.minX+t, y: (i == 0 ? r.minY : r.maxY)+cross) }
                            return CGPoint(x: (i == 2 ? r.minX : r.maxX)+cross, y: r.minY+t)
                        }
                        var t = 2*k
                        while t < length-2*k {
                            let p = point(t, noise()*5.2-1.2)
                            let d = (0.15+noise()*0.48)*k
                            grain.addEllipse(in: CGRect(x: p.x-d, y: p.y-d, width: 2*d, height: 2*d))
                            let q = point(t, noise()*2.1-1.05)
                            let radius = (0.18+noise()*0.46)*k
                            deposits.addEllipse(in: CGRect(x: q.x-radius, y: q.y-radius, width: 2*radius, height: 2*radius))
                            t += (0.32+noise()*0.61)*k
                        }
                        t = (4+noise()*6)*k
                        while t < length-2*k {
                            patches.append(point(t, noise()*4-0.6))
                            t += (4+noise()*10)*k
                        }
                    }
                    layer.stroke(edge, with: .color(ink.opacity(0.09)), lineWidth: 3*k)
                    layer.fill(deposits, with: dye)
                    layer.blendMode = .destinationOut
                    layer.fill(grain, with: .color(.black.opacity(0.64)))
                    for p in patches {
                        let d = (2.3+noise()*3.3)*k
                        let patch = Path(ellipseIn: CGRect(x: p.x-d, y: p.y-d, width: 2*d, height: 2*d))
                        layer.fill(patch, with: .radialGradient(Gradient(colors: [.black, .black.opacity(0.63), .clear]),
                            center: p, startRadius: 0, endRadius: d))
                    }
                }
            } else if wet > 0 {
                let rich = [Color(red: 0.20, green: 0.01, blue: 0.41),
                            Color(red: 0, green: 0.19, blue: 0.21),
                            Color(red: 0.46, green: 0.055, blue: 0.01)][index % 3]
                g.fill(edge, with: .color(ink.opacity(pressed ? 0.19 : wet*0.092)))
                g.translateBy(x: -0.53*gloss, y: 0.85*gloss-0.62*lift)
                let fresh = Path(roundedRect: r.insetBy(dx: -2.7*lift, dy: -3.6*lift), cornerRadius: radius)
                let second = Path(roundedRect: mark.inner.insetBy(dx: -2.7*lift, dy: -3.6*lift), cornerRadius: 4.6*k)
                g.drawLayer { halo in
                    halo.addFilter(.blur(radius: 1.68*k))
                    halo.stroke(fresh, with: .color(ink.opacity(wet*(0.29+0.42*gloss))), lineWidth: 5.6*k)
                }
                g.stroke(fresh, with: .color(rich.opacity(wet)), lineWidth: (pressed ? 3.35 : 2.95)*k)
                g.stroke(second, with: .color(rich.opacity(wet)), lineWidth: 1.17*k)
                g.stroke(fresh.offsetBy(dx: 0, dy: -0.65*k), with: .color(.white.opacity(0.92*gloss)),
                    style: StrokeStyle(lineWidth: 0.9*k, lineCap: .round, dash: [9*k, 3*k, 2*k, 16*k]))
            }
        }.padding(-4)
    }
}

struct StampLayout {
    let outer, inner: CGRect
    let scale, angle: CGFloat
    init(tile: CGRect, side: Bool, index: Int) {
        let k = max(0.01, min(side ? 1.36 : 1.1, min(tile.width, tile.height)/40))
        scale = k
        let skew: CGFloat = [-0.87, 0.64, -0.52, 0.88, -0.66, 0.47][index % 6]
        angle = 1.32*skew*k/max(1, max(tile.width, tile.height))
        outer = tile.insetBy(dx: side ? 2.45*k : -0.77*k, dy: 1.85*k)
            .offsetBy(dx: skew*0.32*k, dy: -skew*0.46*k)
        inner = outer.insetBy(dx: side ? 2.95*k : 2.38*k, dy: 3.1*k)
    }
}
