import DockMagicKit
import SwiftUI

struct DandelionWishesSkin: DockSkin {
    let id = "dandelion-wishes"
    let name = "Dandelion Wishes"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear, selected: .white.opacity(0.045),
                   text: .white, secondaryText: .white, separator: .white.opacity(0.52))
    }
    func background(_ c: SkinContext) -> some View { WishesView(c: c) }
}

extension Color {
    static func dusk(_ rgb: Int) -> Color {
        Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
    }
}

struct WishesView: View {
    let c: SkinContext
    @State private var departures: [Int: Double] = [:]
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let scene = Meadow(c)
        let starts = departures
        ZStack {
            Canvas { g,_ in
                scene.landscape(&g)
                if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i),
                   let j = scene.nearest(to: c.tiles[i]) {
                    let f = scene.flowers[j]
                    let glow = Gradient(colors:[.dusk(0xD7F5FF).opacity(0.65), .dusk(0x78BBFF).opacity(0.37), .clear])
                    g.fill(Path(CGRect(origin: .zero, size: c.size)),
                           with:.radialGradient(glow,center:f.center,startRadius:0,endRadius:f.radius*2.7))
                }
            }
            DMAnimation(c, fps: 9) { t in
                Canvas { g,_ in
                    scene.wind(&g, t: Double(t), now: Date.timeIntervalSinceReferenceDate, starts: starts)
                }
            }
            Canvas { g,_ in
                for (i,rect) in c.tiles.enumerated() {
                    plate(&g, rect, scene: scene, hovered: c.hoveredIndex == i, pressed: c.pressedIndex == i)
                }
                if let r = c.addButton {
                    plate(&g,r,hovered:c.hoveredControl == .add,pressed:c.pressedControl == .add)
                }
                if let r = c.settingsButton {
                    plate(&g,r,hovered:c.hoveredControl == .settings,pressed:c.pressedControl == .settings)
                }
                if let r = c.pinButton {
                    plate(&g,r,hovered:c.hoveredControl == .pin,pressed:c.pressedControl == .pin)
                }
            }
        }
        .onChange(of: c.hoveredIndex) { _, index in
            guard !still, let index, c.tiles.indices.contains(index),
                  let flower = scene.nearest(to: c.tiles[index]) else { return }
            let now = Date.timeIntervalSinceReferenceDate
            if now - (departures[flower] ?? 0) > 8.4 { departures[flower] = now }
        }
    }

    func plate(_ g: inout GraphicsContext, _ r: CGRect, scene: Meadow? = nil, hovered: Bool, pressed: Bool) {
        let active = hovered || pressed
        let radius = min(11, min(r.width,r.height)*0.22)
        let path = Path(roundedRect: r, cornerRadius: radius)
        let ink = Color.dusk(pressed ? 0x071934 : (active ? 0x0D3259 : 0x061F42))
        let alpha = pressed ? 0.68 : (active ? 0.53 : 0.48)
        if let scene, let i = scene.nearest(to:r) {
            let f = scene.flowers[i]
            let nearStart = scene.side ? f.center.y < r.midY : f.center.x < r.midX
            let p = scene.side ? CGPoint(x:r.midX,y:nearStart ? r.minY : r.maxY)
                               : CGPoint(x:nearStart ? r.minX : r.maxX,y:r.midY)
            let distance = (nearStart ? 1.0 : -1.0) * min(10,f.radius*0.8)
            let q = scene.side ? CGPoint(x:p.x,y:p.y+distance) : CGPoint(x:p.x+distance,y:p.y)
            let veil = Gradient(stops:[.init(color:ink.opacity(0.06),location:0),
                                       .init(color:ink.opacity(alpha),location:0.46),
                                       .init(color:ink.opacity(alpha+0.045),location:1)])
            g.fill(path,with:.linearGradient(veil,startPoint:p,endPoint:q))
        } else {
            g.fill(path,with:.color(ink.opacity(scene == nil ? 0.57 : alpha)))
        }
        if active {
            let rim = Path(roundedRect: r.insetBy(dx:0.55,dy:0.55),cornerRadius:radius-0.55)
            let shine = Color.dusk(pressed ? 0xFFFFFF : 0xCEFAFF)
            var edge = GraphicsContext.Shading.color(shine)
            if let scene, let i = scene.nearest(to:r) {
                let f = scene.flowers[i]
                edge = .radialGradient(Gradient(colors:[.clear,shine]),center:f.center,
                                       startRadius:f.radius*0.52,endRadius:f.radius*1.3)
            }
            var g = g
            // A loose white seed catches in the rim, even with motion disabled.
            if let scene, r.width >= 30, r.height >= 28 {
                let left = scene.nearest(to:r).map { scene.flowers[$0].center.x > r.midX } ?? false
                let x = scene.side ? (left ? r.minX+4.8 : r.maxX-4.8) : r.midX
                let y = scene.side ? r.midY : r.minY+3.4
                let p = CGPoint(x:x,y:y)
                let d = min(17, (scene.side ? r.height : r.width)*0.42)
                let halo = Gradient(colors:[.dusk(0x305480),.dusk(0x325F94).opacity(0.74),.clear])
                let patch = Path(ellipseIn:CGRect(x:x-d,y:y-d,width:d*2,height:d*2))
                var glint = g
                glint.clip(to:Path(r.insetBy(dx:-1.1,dy:-1.1)))
                glint.fill(patch,with:.radialGradient(halo,center:p,startRadius:0,endRadius:d*0.87))
                scene.drawSeed(&g,p,size:d,tilt:scene.side ? (left ? -0.17 : 0.17) : 1.32,alpha:1)
                g.clip(to:Path(ellipseIn:CGRect(x:x-d*0.61,y:y-d*0.61,width:d*1.22,height:d*1.22)),style:FillStyle(),options:.inverse)
            }
            var soft = g
            soft.opacity = 0.24
            soft.stroke(rim,with:edge,lineWidth:3.4)
            g.stroke(rim,with:edge,lineWidth:1.4)
        } else {
            g.stroke(path,with:.color(.white.opacity(0.12)),lineWidth:0.65)
        }
    }
}

extension Meadow {
    func landscape(_ g: inout GraphicsContext) {
        let w = size.width, h = size.height, b = breadth
        let bounds = Path(CGRect(origin:.zero,size:size))
        let skyColors = [0x304E77,0x567FAA,0x879FC2,0xE5B6BC].map(Color.dusk)
        g.fill(bounds,with:.linearGradient(Gradient(colors:skyColors),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
        // Distant slopes and banks of evening mist. Both views have a low horizon.
        for j in 0..<3 {
            let f = CGFloat(j)
            var hill = Path()
            hill.move(to:CGPoint(x:0,y:h))
            for i in 0...Int(ceil(w/4)) {
                let x = CGFloat(i)*4
                let y = h - b*(0.37 - f*0.087 + 0.065*sin(x/b*1.61+f*3) + 0.037*cos(x/b*3.13+f))
                hill.addLine(to:CGPoint(x:x,y:y))
            }
            hill.addLine(to:CGPoint(x:w+4,y:h))
            hill.closeSubpath()
            g.fill(hill,with:.color(.dusk([0x697FA0,0x426584,0x24465F][j]).opacity(0.87)))
        }
        if side {
            for f in flowers {
                let center = CGPoint(x:f.root.x, y:f.center.y+b*0.38)
                g.fill(bounds,with:.radialGradient(Gradient(colors:[.dusk(0xE8C4CF).opacity(0.38),.clear]),
                                                   center:center,startRadius:0,endRadius:b*1.3))
            }
            for sign in [1.0,-1.0] {
                let x = sign > 0 ? 0.0 : w
                var bank = Path()
                bank.move(to:CGPoint(x:x,y:0))
                for i in 0...Int(ceil(h/5)) {
                    let y = CGFloat(i)*5
                    let depth = min(1,y/h * 1.1)
                    let amp = 0.24+0.13*sin(y/b*2.6+sign)+0.08*cos(y/b*4.6)
                    bank.addLine(to:CGPoint(x:x+sign*b*amp*depth,y:y))
                }
                bank.addLine(to:CGPoint(x:x,y:h))
                g.fill(bank,with:.color(.dusk(0x25496B).opacity(0.6)))
            }
        }
        if let moon {
            let center = CGPoint(x:moon.midX,y:moon.midY)
            g.fill(bounds,with:.radialGradient(Gradient(colors:[.dusk(0xFFE8C8).opacity(0.35),.clear]),
                                                center:center,startRadius:0,endRadius:b*1.3))
            var crescent = Path(ellipseIn:moon)
            let shade = moon.offsetBy(dx:moon.width*0.26,dy: -moon.width*0.2)
            crescent.addEllipse(in:shade)
            var sub = g
            sub.clip(to:Path(ellipseIn:moon))
            sub.fill(crescent,with:.color(.dusk(0xFFF5D9).opacity(0.91)),style:FillStyle(eoFill:true))
        }
        // A fine, still undergrowth below the taller moving blades.
        var verge = Path()
        for i in 0...Int(w/1.7) {
            let x = CGFloat(i)*1.7
            let height = b*(0.07+0.038*sin(x*0.21)+0.042*cos(x*2.8))
            blade(&verge,x:x,y:h,dx:height*sin(x)*0.59,height:height,width:1.8)
        }
        g.fill(verge,with:.color(.dusk(0x173D53)))
        for f in flowers {
            let p = Path(ellipseIn:CGRect(x:f.center.x-2*f.radius,y:f.center.y-2*f.radius,width:4*f.radius,height:4*f.radius))
            g.fill(p,with:.radialGradient(Gradient(colors:[.white.opacity(0.24),.clear]),center:f.center,startRadius:0,endRadius:f.radius*2))
        }
    }

    func blade(_ path: inout Path,x:CGFloat,y:CGFloat,dx:CGFloat,height:CGFloat,width:CGFloat) {
        path.move(to:CGPoint(x:x-width/2,y:y))
        let tip = CGPoint(x:x+dx,y:y-height)
        path.addQuadCurve(to:tip,control:CGPoint(x:x-width*0.4+dx*0.22,y:y-height*0.67))
        path.addQuadCurve(to:CGPoint(x:x+width/2,y:y),control:CGPoint(x:x+width*0.55+dx*0.22,y:y-height*0.68))
    }
}
