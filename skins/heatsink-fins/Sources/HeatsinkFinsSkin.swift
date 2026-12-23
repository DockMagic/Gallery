import DockMagicKit
import SwiftUI

struct HeatsinkFinsSkin: DockSkin {
    let id = "heatsink-fins"
    let name = "Heatsink Fins"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.06), text: .white,
                   secondaryText: .white, separator: .white.opacity(0.85))
    }
    func background(_ c: SkinContext) -> some View { Radiator(c: c) }
}

enum Heat {
    static func ease(_ x: Double) -> Double {
        let u = min(1, max(0, x))
        return u*u*(3-2*u)
    }
    static func level(_ time: Double, _ distance: Double) -> Double {
        let arrival = ease((time - distance * 0.92) / 1.15)
        let decay = 1 - 0.14 * ease((time - 2.1 - distance * 0.6) / 1.25)
        return arrival * decay * (1 - ease((distance - 0.64) / 0.67))
    }
    static func turn(_ time: Double) -> Double { .pi / 2 * ease(time / 0.92) }
}

private struct Radiator: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var start = Date()
    @State private var cooling: Int?
    @State private var duration = 0.0
    @State private var moving = false
    var target: Int? { c.pressedIndex ?? c.hoveredIndex }

    var body: some View {
        Group {
            if moving && !reduced && !c.isPreview {
                DMAnimation(c, fps: 12) { _ in
                    drawing(Date().timeIntervalSince(start))
                }
            } else {
                drawing(c.isPreview || reduced ? 1.83 : 4.4)
            }
        }
        .onChange(of: target) { old, _ in
            cooling = old
            duration = Date().timeIntervalSince(start)
            start = Date()
        }
        .task(id: target) {
            guard !reduced && !c.isPreview && (target != nil || moving || cooling != nil) else { return }
            moving = true
            try? await Task.sleep(nanoseconds: target == nil ? 1_600_000_000 : 4_300_000_000)
            if !Task.isCancelled { moving = false }
        }
    }

    func drawing(_ t: Double) -> some View {
        Canvas { g, size in
            let side = c.edge != .bottom
            let length = side ? size.height : size.width
            let depth = side ? size.width : size.height
            var metal = g
            if side {
                metal.translateBy(x: c.edge == .left ? depth : 0, y: 0)
                metal.rotate(by: .degrees(90))
                if c.edge == .right { metal.scaleBy(x: 1, y: -1) }
            }
            let count = max(1, Int((length / max(side ? 12 : 10, depth * 0.137)).rounded()))
            let pitch = length / CGFloat(count)
            metal.fill(Path(CGRect(x: 0, y: 2, width: length, height: depth-9)), with: .color(ink(0x020b22)))
            func energy(_ index: Int?, _ x: Double, _ age: Double) -> Double {
                guard let i = index, c.tiles.indices.contains(i) else { return 0 }
                let r = c.tiles[i]
                let delta = abs(x - (side ? r.midY : r.midX))
                return Heat.level(age, delta / ((side ? r.height : r.width)*0.5 + 4*pitch))
            }
            let fade = 1 - Heat.ease(t/1.55)
            for i in 0..<count {
                let k = Double(i)
                let x = (k+0.5)*pitch + 0.35*sin(k*1.47)
                let w = pitch*(0.73 + 0.027*cos(k*1.1))
                let h = depth - 1.1 + 1.0*sin(k*0.69)
                let active = energy(target,x,t)
                let residual = fade > 0 ? fade*energy(cooling,x,duration) : 0
                let heat = max(active,residual)
                let hue = 0.605 + 0.286*heat
                let shine = 0.92 + 0.08*cos(x/49)
                func blue(_ s: Double, _ b: Double) -> Color {
                    Color(hue: hue, saturation: s, brightness: min(1,b*shine+heat*0.23))
                }
                if heat > 0.02 {
                    let spill = CGRect(x:x-pitch/2,y:2,width:pitch,height:depth-9)
                    metal.fill(Path(spill),with:.color(Color(hue:hue,saturation:0.98,brightness:0.82).opacity(0.46*heat)))
                }
                let fin = CGRect(x:x-w/2,y:0,width:w,height:h)
                let blade = Path(roundedRect:fin,cornerRadius:0.9)
                metal.fill(blade,with:.linearGradient(Gradient(stops:[
                    .init(color:blue(0.56,1),location:0),
                    .init(color:blue(0.78,0.94),location:0.19),
                    .init(color:blue(0.99,0.81),location:0.49),
                    .init(color:blue(1,0.55),location:0.56),
                    .init(color:blue(1,0.19),location:1)
                ]),startPoint:CGPoint(x:fin.minX,y:0),endPoint:CGPoint(x:fin.maxX,y:0)))
                metal.fill(blade,with:.linearGradient(Gradient(colors:[
                    .white.opacity(0.28),.clear,.black.opacity(0.38),.black.opacity(0.16),.clear,.white.opacity(0.25)
                ]),startPoint:CGPoint(x:0,y:0),endPoint:CGPoint(x:0,y:h)))
                let cap = CGRect(x:fin.minX,y:h-4,width:w,height:4)
                metal.fill(Path(roundedRect:cap,cornerRadius:0.8),with:.linearGradient(
                    Gradient(colors:[blue(0.21,1),blue(0.72,0.95),blue(0.98,0.49)]),
                    startPoint:CGPoint(x:x,y:h-4),endPoint:CGPoint(x:x,y:h)))
            }
            for r in [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap({$0}) {
                g.fill(Path(roundedRect:r.insetBy(dx:-2,dy:-2),cornerRadius:4),with:.color(.black.opacity(0.57)))
            }
            for (i,r) in c.tiles.enumerated() {
                let press = c.pressedIndex == i
                let turn = target == i ? Heat.turn(t) : (cooling == i ? Heat.turn(duration)*fade : 0)
                let frame = r.insetBy(dx:side ? 6 : (r.width > 1.5*r.height ? -0.7 : 0),dy:side ? 2.5 : 4.75)
                plate(&g,frame,i,turn,press,side)
            }
        }
    }
}

private func ink(_ n: Int) -> Color {
    Color(red:Double(n >> 16)/255,green:Double((n >> 8)&255)/255,blue:Double(n&255)/255)
}

private func plate(_ g: inout GraphicsContext, _ frame: CGRect, _ id: Int, _ turn: Double, _ down: Bool, _ side: Bool) {
    let r = frame.offsetBy(dx:0,dy:down ? 1.25 : 0)
    func bevel(_ box: CGRect, _ radius: Double, _ colors: [Color]) {
        g.fill(Path(roundedRect:box,cornerRadius:radius),with:.linearGradient(Gradient(colors:colors),
            startPoint:CGPoint(x:box.midX,y:box.minY),endPoint:CGPoint(x:box.midX,y:box.maxY)))
    }
    for d in [1.7,0.8,0] {
        let shadow = frame.insetBy(dx:-d,dy:-d).offsetBy(dx:0.35,dy:1.25)
        g.fill(Path(roundedRect:shadow,cornerRadius:7+d),with:.color(.black.opacity(d == 0 ? 1 : 0.27)))
    }
    bevel(r,7,[ink(0x939da8),ink(0x404550),ink(0x1c2026),ink(0x515661)])
    bevel(r.insetBy(dx:1.5,dy:1.5),5.7,[ink(0x34373b),ink(0x090a0c),ink(0x050608)])
    bevel(r.insetBy(dx:2.5,dy:2.5),5,down ? [ink(0x090a0d),.black] : [ink(0x1c1e21),ink(0x101114)])
    let radius = min(side ? 4.9 : 4.4, min(r.width,r.height)*0.09)
    for j in 0..<4 {
        let inset = radius + (side ? 2 : 1.1)
        let x = j%2 == 0 ? r.minX+inset : r.maxX-inset
        let y = j<2 ? r.minY+inset : r.maxY-inset
        func disk(_ f: Double,_ colors:[Color]) {
            let a = radius*f
            let path = Path(ellipseIn:CGRect(x:x-a,y:y-a,width:2*a,height:2*a))
            g.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:x-a*0.55,y:y-a*0.85),endPoint:CGPoint(x:x+a*0.55,y:y+a*0.85)))
        }
        disk(1.17,[.black,.black,ink(0x626871)])
        disk(0.91,[.white,ink(0xaeb7c3),ink(0x535965)])
        var slot = g
        slot.translateBy(x:x,y:y)
        slot.rotate(by:.radians(0.48+Double(id)*1.7+Double(j)*1.18+turn))
        let cut = CGRect(x:-radius*0.78,y:-radius*0.2,width:radius*1.56,height:radius*0.4)
        slot.fill(Path(cut.offsetBy(dx:0,dy:0.55)),with:.color(.white.opacity(0.73)))
        slot.fill(Path(cut),with:.color(.black))
    }
}
