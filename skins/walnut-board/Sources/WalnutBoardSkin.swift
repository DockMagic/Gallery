import SwiftUI
import DockMagicKit

func wood(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct WalnutBoardSkin: DockSkin {
    let id = "walnut-board"
    let name = "Walnut Board"
    var shell: SkinShell { SkinShell(cornerRadius: 9) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: wood(0xffbd72).opacity(0.09), text: wood(0xfff3d9),
                   secondaryText: wood(0xefd8b6), separator: wood(0xcf9965))
    }
    func background(_ c: SkinContext) -> some View { Board(c: c) }
}

struct Spot {
    let p: CGPoint
    let radius: CGFloat
    let white: Bool
}

struct Layout {
    let size: CGSize
    let side: Bool
    let tiles: [CGRect]
    let controls: [CGRect]
    var breadth: CGFloat { side ? size.width : size.height }
    func corner(_ r: CGRect) -> CGFloat { min(breadth * 0.26, min(r.width,r.height)/2) }

    // Distance to the nearest rounded tile or rectangular hardware frame.
    func clearance(_ p: CGPoint) -> CGFloat {
        var d = min(p.x, p.y, size.width-p.x, size.height-p.y) - 1.8
        for r in controls {
            d = min(d,hypot(max(0,abs(p.x-r.midX)-r.width/2),max(0,abs(p.y-r.midY)-r.height/2)))
        }
        for r in tiles {
            let k = corner(r)
            let dx = max(0,abs(p.x-r.midX)-r.width/2+k)
            let dy = max(0,abs(p.y-r.midY)-r.height/2+k)
            d = min(d,hypot(dx,dy)-k)
        }
        return d
    }

    func gap(_ i: Int, far: Bool, white: Bool) -> Spot? {
        let a = tiles[i], b = tiles[i+1]
        let along = side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
        for n in stride(from: min(11,breadth*0.14), through: 4, by: -0.25) {
            let cross = far ? breadth-n-2.3 : n+2.3
            let p = side ? CGPoint(x:cross,y:along) : CGPoint(x:along,y:cross)
            if clearance(p) >= n+0.3 { return Spot(p:p,radius:n,white:white) }
        }
        return nil
    }

    func end(_ start: Bool, far: Bool, white: Bool) -> Spot? {
        guard let tile = start ? tiles.first : tiles.last else { return nil }
        let edge = side ? (start ? tile.minY : tile.maxY) : (start ? tile.minX : tile.maxX)
        var best: Spot?
        for step in 0...32 {
            let along = edge + CGFloat(step)*(start ? -1 : 1)
            for inset in 7...16 {
                let cross = far ? breadth-CGFloat(inset) : CGFloat(inset)
                let p = side ? CGPoint(x:cross,y:along) : CGPoint(x:along,y:cross)
                let r = min(12,clearance(p)-0.5)
                if r > (best?.radius ?? 4.5) { best = Spot(p:p,radius:r,white:white) }
            }
        }
        return best
    }

    func stones(_ hover: Int?) -> ([Spot],Spot?) {
        var still: [Spot] = []
        var moving: Spot?
        func append(_ s: Spot?) {
            guard let s, (still + [moving].compactMap{$0}).allSatisfy({
                hypot($0.p.x-s.p.x,$0.p.y-s.p.y) > $0.radius+s.radius+4
            }) else { return }
            still.append(s)
        }
        if let h = hover, tiles.indices.contains(h) {
            if tiles.count > 1 {
                moving = gap(h == 0 ? 0 : h-1,far:h == 0,white:true)
            }
            if moving == nil { moving = end(h == 0,far:false,white:true) ?? end(false,far:false,white:true) }
        }
        if side {
            append(end(true,far:false,white:false))
            append(end(true,far:true,white:true))
        }
        append(end(false,far:true,white:false))
        append(end(false,far:false,white:true))
        let step = max(1,tiles.count/5)
        for i in stride(from:0,to:tiles.count-1,by:step) {
            let j = i/step
            if j%4 != 2 && i != 0 {
                append(gap(i,far:j%4 != 3,white:j%3 == 1))
            }
        }
        return (still,moving)
    }
}

func sweep(_ t: Double) -> CGFloat {
    let u = t.truncatingRemainder(dividingBy: 26)/26
    return 1.9*u-0.45
}

struct Board: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let buttons = [c.pinButton,c.addButton,c.settingsButton].compactMap{$0}
        let layout = Layout(size:c.size,side:side,tiles:c.tiles,controls:buttons+[c.separator].compactMap{$0})
        let active = c.pressedIndex ?? c.hoveredIndex
        let spots = layout.stones(active)
        ZStack(alignment:.topLeading) {
            Timber(side:side)
            DMAnimation(c,fps:6) { t in
                Canvas { g,s in
                    let length = side ? s.height : s.width
                    let x = length*sweep(t)
                    let w = length*0.28
                    let a = side ? CGPoint(x:0,y:x-w) : CGPoint(x:x-w,y:0)
                    let b = side ? CGPoint(x:35,y:x+w) : CGPoint(x:x+w,y:35)
                    g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(
                        Gradient(colors:[.clear,wood(0xffdb98).opacity(0.14),.clear]),startPoint:a,endPoint:b))
                }
            }
            Canvas { g,_ in
                for (i,r) in c.tiles.enumerated() {
                    let k = layout.corner(r)
                    let p = Path(roundedRect:r,cornerRadius:k)
                    let lit = active == i
                    g.fill(p,with:.color(lit ? wood(0x7e3c19).opacity(c.pressedIndex == i ? 0.68 : 0.48) : wood(0x180b09).opacity(0.41)))
                    g.stroke(p,with:.color(lit ? wood(0xffd38b) : wood(0xe3a46a).opacity(0.26)),lineWidth:lit ? 2.3 : 0.8)
                }
                for (r,h) in [(c.addButton,c.hoveredControl == .add),(c.settingsButton,c.hoveredControl == .settings),(c.pinButton,c.hoveredControl == .pin)] {
                    if let r {
                        let p = Path(roundedRect:r,cornerRadius:6)
                        g.fill(p,with:.color(.black.opacity(0.36)))
                        if h { g.stroke(p,with:.color(wood(0xffd38b)),lineWidth:1.5) }
                    }
                }
                for s in spots.0 { drawStone(&g,s) }
            }
            let s = spots.1 ?? Spot(p:.zero,radius:0,white:true)
            Canvas { g,_ in if s.radius > 0 { drawStone(&g,s) } }
                    .keyframeAnimator(initialValue: CGFloat(1),trigger:active) { view,phase in
                        let lift = reduced ? 0 : 1-phase
                        view.scaleEffect(1-0.76*lift,anchor:UnitPoint(x:s.p.x/c.size.width,y:s.p.y/c.size.height))
                            .offset(y: -lift*s.radius*0.75)
                    } keyframes: { _ in
                        MoveKeyframe(0)
                        CubicKeyframe(1,duration:0.19,endVelocity:6)
                        CubicKeyframe(0.78,duration:0.085,startVelocity:-4,endVelocity:0)
                        CubicKeyframe(1,duration:0.11,startVelocity:0)
                    }
        }
    }
}

func drawStone(_ g: inout GraphicsContext,_ s: Spot) {
    let r = s.radius
    let rect = CGRect(x:s.p.x-r,y:s.p.y-r,width:2*r,height:2*r)
    let disk = Path(ellipseIn:rect)
    g.fill(Path(ellipseIn:rect.offsetBy(dx:0.4,dy:1.1)),with:.color(.black.opacity(0.68)))
    let colors = s.white ? [0xfffefa,0xfff5db,0xdcc9ad,0x957257] : [0x666572,0x292834,0x06050b,0x211d21]
    g.fill(disk,with:.radialGradient(Gradient(colors:colors.map(wood)),
        center:CGPoint(x:s.p.x-r*0.32,y:s.p.y-r*0.4),startRadius:0,endRadius:1.42*r))
    g.stroke(disk,with:.color(.white.opacity(0.44)),lineWidth:0.55)
    g.fill(Path(ellipseIn:CGRect(x:s.p.x-r*0.58,y:s.p.y-r*0.67,width:r*0.73,height:r*0.38)),with:.color(.white.opacity(0.88)))
}

struct Timber: View {
    let side: Bool
    var body: some View {
        Canvas { g,size in
            let rect = CGRect(origin:.zero,size:size)
            let length = side ? size.height : size.width
            let width = side ? size.width : size.height
            func point(_ u: CGFloat,_ v: CGFloat) -> CGPoint {
                side ? CGPoint(x:v,y:u) : CGPoint(x:u,y:v)
            }
            g.fill(Path(rect),with:.linearGradient(Gradient(colors:[0x673621,0x995833,0x71391f,0x4d2417,0x804329,0x572716].map(wood)),startPoint:.zero,endPoint:point(0,width)))
            for i in -10...Int(width*1.45)+12 {
                let v = CGFloat(i)*0.72
                let seed = sin(v*135.2)
                var grain = Path()
                for x in stride(from:CGFloat(0),through:length+5,by:5) {
                    let wave = 2.6*sin(x*0.024+v*0.11)+1.4*sin(x*0.051-v*0.13)
                    let curl = 4*sin(v*0.23)*pow(max(0,cos(x*0.019+1)),6)
                    let y = v+wave+curl+seed*0.5*sin(x*0.13)
                    if x == 0 { grain.move(to:point(x,y)) } else { grain.addLine(to:point(x,y)) }
                }
                g.stroke(grain,with:.color((seed > 0 ? wood(0xffbf73) : wood(0x170805)).opacity(0.14+0.25*abs(seed))),lineWidth:0.5+0.82*abs(seed))
            }
            // Broader tapered bands give the fine pores a visible direction at Dock scale.
            for i in 0..<12 {
                let v = CGFloat(i)*width/11
                var band = Path()
                for x in stride(from:CGFloat(0),through:length+4,by:4) {
                    let y = v + 3.8*sin(x*0.022+v*0.1) + 1.6*cos(x*0.043-v*0.17)
                    if x == 0 { band.move(to:point(x,y)) } else { band.addLine(to:point(x,y)) }
                }
                let dark = i%3 != 1
                g.stroke(band,with:.color((dark ? wood(0x250c05) : wood(0xffaf65)).opacity(0.22)),lineWidth:dark ? 2.4 : 1.7)
            }
            var grid = Path()
            let pitch = width/3.6
            for v in stride(from:width/2-pitch,through:width/2+pitch+0.1,by:pitch) {
                grid.move(to:point(0,v))
                grid.addLine(to:point(length,v))
            }
            for u in stride(from:pitch*0.6,to:length,by:pitch) {
                grid.move(to:point(u,0))
                grid.addLine(to:point(u,width))
            }
            g.stroke(grid.offsetBy(dx:0.7,dy:0.8),with:.color(wood(0xffbb70).opacity(0.44)),lineWidth:0.85)
            g.stroke(grid,with:.color(wood(0x240d06).opacity(0.76)),lineWidth:1.15)
            for i in 0...2 {
                let inset = CGFloat(i)+0.5
                let p = Path(roundedRect:rect.insetBy(dx:inset,dy:inset),cornerRadius:9-inset)
                let a = [0x34170c,0xffbf79,0x542510][i]
                let b = [0x160904,0x813b1b,0xc27a44][i]
                g.stroke(p,with:.linearGradient(Gradient(colors:[wood(a),wood(b)]),startPoint:.zero,endPoint:point(0,width)),lineWidth:1.1)
            }
        }
    }
}
