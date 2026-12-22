import DockMagicKit
import SwiftUI

func ink(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(.sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: alpha)
}

struct SpinningVinylSkin: DockSkin {
    static let cream = 0xfff2d4
    static let secondary = 0xffe6c6
    let id = "spinning-vinyl"
    let name = "Spinning Vinyl"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: ink(0xe88d47, 0.08), text: ink(Self.cream),
                   secondaryText: ink(Self.secondary), separator: ink(0xf1b374))
    }
    func background(_ c: SkinContext) -> some View { Shelf(c: c) }
}

struct Cue {
    let time: TimeInterval
    let from: Double
    let target: Double

    func value(at now: TimeInterval) -> Double {
        let distance = abs(target - from)
        if distance == 0 { return target }
        let t = (now - time) / ((target > from ? 0.85 : 0.69) * distance)
        return from + (target - from) * min(1, max(0, t))
    }
    static func ease(_ v: Double) -> Double {
        let x = min(1, max(0, v))
        return x*x*(3 - 2*x)
    }
    static func slide(_ progress: Double) -> Double { ease(progress / 0.64) }
    static func swing(_ progress: Double) -> Double { ease((progress - 0.43) / 0.57) }
    static func spin(_ t: Double, _ i: Int) -> Double {
        let period = Double(26 + i % 4 * 3)
        return t.truncatingRemainder(dividingBy: period) / period + Double(i % 7) * 0.137
    }
}

struct Shelf: View {
    let c: SkinContext
    @State private var cues: [Int:Cue] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var active: Int? { c.pressedIndex ?? c.hoveredIndex }

    var body: some View {
        let slots = RecordSlot.layout(c)
        let sleeves = c.tiles.map { RecordSlot.sleeve($0,edge:c.edge) }
        let aperture = Path { gaps in
            gaps.addRect(CGRect(origin:.zero,size:c.size))
            for sleeve in sleeves { gaps.addPath(sleeve) }
            for f in [c.pinButton,c.separator,c.addButton,c.settingsButton].compactMap({ $0 }) {
                gaps.addRect(f)
            }
        }
        ZStack {
            Canvas { g, size in
                walnut(&g, size)
                buttons(&g)
            }
            DMAnimation(c, fps: 10) { t in
                Canvas { g, size in
                    g.clip(to:aperture,style:FillStyle(eoFill:true))
                    let now = Date.timeIntervalSinceReferenceDate
                    for s in slots {
                        let isOn = s.index == active
                        let cue = cues[s.index]
                        let settled = isOn ? 1.0 : 0.0
                        let v = reduced || c.isPreview || cue?.target != settled ? settled : cue?.value(at: now) ?? settled
                        var disc = g
                        let center = s.center(Cue.slide(v))
                        disc.translateBy(x: center.x, y: center.y)
                        disc.scaleBy(x: s.radius, y: s.radius)
                        vinyl(&disc, paper: s.paper, angle: Cue.spin(t, s.index), radius: s.radius)
                        if v > 0 { arm(g, slot:s, progress:v) }
                    }
                }
            }
            Canvas { g, size in
                for (i,p) in sleeves.enumerated() {
                    let f = c.tiles[i]
                    let on = active == i
                    g.fill(p, with:.linearGradient(Gradient(colors:Self.jacket.map { ink($0) }),
                           startPoint:CGPoint(x:f.midX,y:f.minY),endPoint:CGPoint(x:f.midX,y:f.maxY)))
                    if on {
                        let pressed = c.pressedIndex == i
                        g.stroke(p, with: .color(ink(0xff8e28,0.36)), lineWidth: 4)
                        g.stroke(p, with: .linearGradient(
                            Gradient(colors:[ink(0xffde91),ink(0xff903c),ink(0xffcb79)]),
                            startPoint:f.origin, endPoint:CGPoint(x:f.midX,y:f.maxY)),
                            lineWidth: pressed ? 2.7 : 1.8)
                    } else {
                        g.stroke(p, with:.color(ink(0xe8b77e,0.44)), lineWidth:0.75)
                    }
                }
            }
        }
        .onChange(of: active) { old, new in
            let now = Date.timeIntervalSinceReferenceDate
            cues = cues.filter { now - $0.value.time < 0.86 }
            for i in [old,new].compactMap({$0}) {
                let goal = i == new ? 1.0 : 0.0
                let from = cues[i]?.value(at:now) ?? (1 - goal)
                cues[i] = Cue(time:now, from:from, target:goal)
            }
        }
    }

    static let jacket = [0x35221c,0x251815,0x190f0e]

    func buttons(_ g: inout GraphicsContext) {
        func socket(_ f: CGRect?, _ hot: Bool, _ pressed: Bool) {
            guard let f else { return }
            let p = Path(roundedRect:f,cornerRadius:min(f.width,f.height) * 0.31)
            g.fill(p, with:.color(ink(pressed ? 0x955035 : (hot ? 0x704125 : 0x281813),0.94)))
            g.stroke(p, with:.color(ink(hot || pressed ? 0xffdd8c : 0xd8a16b)),lineWidth:hot ? 1.5 : 0.7)
        }
        socket(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
        socket(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
        socket(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
    }
}
