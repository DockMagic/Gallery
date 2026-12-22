import DockMagicKit
import SwiftUI

struct PaperCutValleySkin: DockSkin {
    let id = "paper-cut-valley"
    let name = "Paper Cut Valley"

    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: paper(0xFFB634, 0.23),
                   text: paper(0x00151A), secondaryText: paper(0x022023),
                   separator: paper(0x113F42))
    }

    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }

    func background(_ c: SkinContext) -> some View {
        ValleyView(c: c, map: Valley(c))
    }
}

func paper(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: alpha)
}

struct Valley {
    let side: Bool
    let w, h, unit: CGFloat
    let field: CGRect
    let firs: [CGRect]
    let sunX, radius: CGFloat
    let byPin: Bool
    var bleed: CGFloat { unit * 0.16 }

    init(_ c: SkinContext) {
        side = c.edge != .bottom
        w = c.size.width
        h = c.size.height
        let u = max(1, min(c.size.width, c.size.height))
        unit = u
        // Keep moving silhouettes inside the run of tiles. The hills themselves
        // extend to both ends of the bar, even under the controls.
        var f = c.tiles.reduce(CGRect.null) { $0.union($1) }
        if f.isNull { f = CGRect(origin: .zero, size: c.size) }
        if side {
            f.origin.x = 0
            f.size.width = w
        } else {
            f.origin.y = 0
            f.size.height = h
        }
        for b in [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap({$0}) {
            if side {
                if b.midY < h / 2 {
                    let start = max(f.minY, b.maxY + 2)
                    f = CGRect(x: 0, y: start, width: w, height: max(0, f.maxY - start))
                } else { f.size.height = max(0, min(f.maxY, b.minY - 2) - f.minY) }
            } else {
                f.size.width = max(0, min(f.maxX, b.minX - 2) - f.minX)
            }
        }
        field = f
        // On a short first tile the sun moves into the open space beside the pin.
        let pin = c.pinButton ?? CGRect(x:u/2,y:0,width:0,height:0)
        let headroom = c.tiles.first?.height ?? f.height
        let narrow = side && headroom < u*1.34 && min(pin.minX,u-pin.maxX) >= u*0.36 && f.minY > u*0.23
        byPin = narrow
        let r = min(u * (narrow ? 0.145 : side ? 0.174 : 0.249), min(f.width, f.height) * (side ? 0.204 : 0.263))
        radius = r
        if side {
            sunX = f.midX + (c.edge == .left ? 1 : -1) * u * (narrow ? 0.307 : 0.216)
        } else {
            let ideal = f.minX + f.width * (f.width < u*2.4 ? 0.665 : 0.55)
            let wide = c.tiles.filter { $0.width > u * 1.69 }
            let choices = wide.isEmpty ? c.tiles : wide
            let nearest = choices.min { abs($0.midX - ideal) < abs($1.midX - ideal) }
            sunX = min(f.maxX - r * 1.25, max(f.minX + r * 1.25, nearest?.midX ?? ideal))
        }
        let x = sunX
        firs = Self.plantFirs(c,unit:u).filter { tree in
            !narrow || tree.minY >= f.minY || abs(tree.midX-x) > r+tree.width/2+1
        }
    }

    // A high sun at local midday, with a slightly lower resting point at dusk.
    static func sunLevel(hour: Double) -> Double {
        if hour > 19 { return 0.89 + 0.11 * cos((hour - 19) * .pi / 5) }
        let t = min(1, abs(hour - 12) / (hour < 12 ? 6 : 6.5))
        return (hour < 12 ? 0.78 : 1.0) * (1 - cos(t * .pi)) / 2
    }

    func sunY(_ hour: Double) -> CGFloat {
        if byPin { return radius + unit * (0.047 + 0.098 * Self.sunLevel(hour: hour)) }
        let room = field.height - 2 * radius
        let start = min(room * 0.18, unit * (side ? 0.003 : 0.075))
        let range = min(room * (side ? 0.23 : 0.33), unit * (side ? 0.093 : 0.207))
        return field.minY + start + radius + range * Self.sunLevel(hour: hour)
    }

    func focus(_ c: SkinContext) -> CGFloat {
        guard let index = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(index) else { return 0 }
        let tile = c.tiles[index]
        let t = side ? (tile.midY - field.minY) / max(1,field.height)
                     : (tile.midX - field.minX) / max(1,field.width)
        return (t <= 0.5 ? 0.25 : -0.25) + 0.75 * (1 - 2 * t)
    }

    func shift(_ depth: Int, focus: CGFloat) -> CGSize {
        let d = CGFloat(depth) / 5
        let travel = unit * d * (0.045 + 0.075 * d) * focus
        return side ? CGSize(width: travel * 0.29, height: travel)
                    : CGSize(width: travel, height: travel * 0.18)
    }
}

private struct ValleyView: View {
    let c: SkinContext
    let map: Valley
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let focus = reduce ? 0 : map.focus(c)
        ZStack {
            LinearGradient(colors: [paper(0xFFF9E2),paper(0xFFDDA3)], startPoint: .top, endPoint: .bottom)
            TimelineView(.periodic(from: .now, by: 60)) { time in
                let clock = Calendar.current.dateComponents([.hour,.minute], from: time.date)
                let hour = Double(clock.hour ?? 12) + Double(clock.minute ?? 0) / 60
                Canvas { g,_ in map.sky(&g, hour: hour) }
            }
            .offset(map.shift(1, focus: focus))
            .animation(.easeOut(duration: 0.68), value: focus)
            // Beside the pin, keep the disc clear of the first sheet's rim.
            .zIndex(map.byPin ? 1 : 0)

            ForEach(2...5, id: \.self) { depth in
                Canvas { g,_ in
                    g.translateBy(x: map.bleed, y: map.bleed)
                    map.land(&g, depth: depth)
                }
                .frame(width: map.w + 2 * map.bleed, height: map.h + 2 * map.bleed)
                .frame(width: map.w, height: map.h)
                .offset(map.shift(depth, focus: focus))
                .animation(.easeOut(duration: 0.75 - Double(depth) * 0.09), value: focus)
            }
            Canvas { g,_ in map.drawFirs(&g) }
            Canvas { g,_ in map.sheets(&g, c) }
            DMAnimation(c, fps: 10) { t in
                if let flight = map.flight(t) {
                    Canvas { g,_ in map.bird(&g, flight) }.opacity(0.56)
                } else { Color.clear }
            }
            Canvas { g,_ in
                map.grain(&g)
            }
        }
        .frame(width: map.w, height: map.h)
        .clipped()
    }
}
