import DockMagicKit
import SwiftUI

private func pigment(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

struct SyrupDiamondsSkin: DockSkin {
    let id = "syrup-diamonds"
    let name = "Syrup Diamonds"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: pigment(0xffc14b).opacity(0.035), pressed: pigment(0x240800).opacity(0.14), selected: pigment(0xffad38).opacity(0.09),
                   text: pigment(0xfff6dc), secondaryText: pigment(0xffdfad), separator: pigment(0xffce98))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 12) }
    func background(_ c: SkinContext) -> some View { Tray(c: c) }
}

struct Cut {
    let center: CGPoint
    let half: CGFloat
    let vertical: Bool
    let phase: Double

    static func row(_ r: CGRect, side: Int) -> [Cut] {
        let vertical = side % 2 == 1
        let w = max(0, r.width - 14), h = max(0, r.height - 14)
        let length = vertical ? h : w
        guard length >= 5 else { return [] }
        let count = max(1, Int((length / 11.5).rounded()))
        let step = length / CGFloat(count)
        return (0..<count).map { i in
            let d = (CGFloat(i) + 0.5) * step
            let point: CGPoint
            switch side {
            case 0: point = CGPoint(x:r.minX+7+d, y:r.minY+2.35)
            case 1: point = CGPoint(x:r.maxX-4.35, y:r.minY+7+d)
            case 2: point = CGPoint(x:r.maxX-7-d, y:r.maxY-4.35)
            default: point = CGPoint(x:r.minX+2.35, y:r.maxY-7-d)
            }
            let offset = [0,w,w+h,2*w+h][side] + 7.3*CGFloat(side) + 3.65
            return Cut(center:point, half:min(5.25,step*0.39), vertical:vertical, phase:(offset+d)/(2*(w+h+14.6)))
        }
    }

    var depth: CGFloat { 2.0 }
    var height: CGFloat { 2.25 }
    func point(_ a:CGFloat,_ b:CGFloat) -> CGPoint {
        CGPoint(x:center.x + (vertical ? b : a), y:center.y + (vertical ? a : b))
    }

    func diamond(_ shift: CGFloat = 0, crown: Bool = false) -> Path {
        var path = Path()
        path.move(to:point(-half,shift))
        path.addLine(to:point(0,shift-height))
        path.addLine(to:point(half,shift))
        path.addLine(to:point(0,shift+(crown ? 0 : height)))
        path.closeSubpath()
        return path
    }

    func draw(_ g: inout GraphicsContext, _ index:Int) {
        // Two toasted edges separated by a dark filling.
        for (i,color) in [0xe18828,0x501503,0xffb74d].enumerated() {
            let top = depth * CGFloat(i)/3
            let bottom = top + depth/3
            var sheet = Path()
            sheet.move(to:point(-half,top))
            sheet.addLine(to:point(0,height+top))
            sheet.addLine(to:point(half,top))
            sheet.addLine(to:point(half,bottom))
            sheet.addLine(to:point(0,height+bottom))
            sheet.addLine(to:point(-half,bottom))
            sheet.closeSubpath()
            g.fill(sheet,with:.color(pigment(color)),style:FillStyle(antialiased:true))
        }
        let crust = [0xffb544,0xb35510,0xef9b29,0x9a3d0b][index%4]
        g.fill(diamond(),with:.linearGradient(Gradient(colors:[0xffce75,crust,0x802702].map(pigment)),
              startPoint:point(-half*0.4,-height),endPoint:point(half*0.3,height)))
        g.stroke(diamond(),with:.color(pigment(0x581803)),lineWidth:0.62)
        for j in 0..<4 {
            let k = CGFloat(index*7+j*31)
            let a = half*0.48*sin(k*1.25)
            let b = 0.82*cos(k*2.3)
            var flake = Path()
            flake.move(to:point(a-0.95,b+0.4))
            flake.addLine(to:point(a+0.8,b-0.56))
            flake.addLine(to:point(a+0.4,b+0.4))
            flake.closeSubpath()
            g.fill(flake,with:.color(pigment(j == 2 ? 0x782202 : 0xffdf89)))
        }
    }

    func heat(_ time: Double) -> Double {
        let lag = SyrupFlow.wrap(time-phase)
        return lag > 1-1e-10 ? 1 : max(0,1-lag/0.31)
    }
}

struct SyrupFlow {
    let r: CGRect
    static func wrap(_ t:Double) -> Double { t-floor(t) }

    func position(_ t:Double) -> CGPoint {
        let rail = r.insetBy(dx:3.35,dy:3.35)
        let w = rail.width, h = rail.height
        let d = Self.wrap(t)*2*(w+h)
        if d < w { return CGPoint(x:rail.minX+d,y:rail.minY) }
        if d < w+h { return CGPoint(x:rail.maxX,y:rail.minY+d-w) }
        if d < 2*w+h { return CGPoint(x:rail.maxX-(d-w-h),y:rail.maxY) }
        return CGPoint(x:rail.minX,y:rail.maxY-(d-2*w-h))
    }

    func draw(_ g: inout GraphicsContext, phase:Double) {
        let head = position(phase)
        let pool = max(0,1-abs(r.maxY-3.35-head.y)/9)
        if pool > 0 {
            let width = min(48,r.width*0.68)*pool
            let x = min(r.maxX-width/2-2,max(r.minX+width/2+2,head.x+width*0.22))
            let y = r.maxY-2.6
            g.fill(Path(ellipseIn:CGRect(x:x-width/2,y:y-3.1,width:width,height:5.9)),
                   with:.linearGradient(Gradient(colors:[0x9b2d00,0xff9800,0xffd749].map(pigment)),
                   startPoint:CGPoint(x:x,y:y-2),endPoint:CGPoint(x:x,y:y+2)))
            g.fill(Path(ellipseIn:CGRect(x:x-width*0.29,y:y+0.3,width:width*0.48,height:1.4)),with:.color(pigment(0xfff6bb)))
        }
        var wake = Path()
        wake.move(to:position(phase-0.29))
        for i in 1...48 { wake.addLine(to:position(phase-0.29+0.275*Double(i)/48)) }
        for (color,width,alpha) in [(0x9a2800,6.4,0.42),(0xff7400,4.9,0.55),(0xffc12a,2.2,0.44)] {
            g.stroke(wake,with:.color(pigment(color).opacity(alpha)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
        }
        let horizontal = min(head.y-r.minY,r.maxY-head.y) < 4
        let rx:CGFloat = horizontal ? 5 : 3.4
        let ry:CGFloat = horizontal ? 3.4 : 5
        let bead = CGRect(x:head.x-rx,y:head.y-ry,width:2*rx,height:2*ry)
        let gleam = CGPoint(x:head.x-1,y:head.y-1.3)
        g.fill(Path(ellipseIn:bead),with:.radialGradient(Gradient(colors:[0xffed94,0xff9d00,0xbf3500,0x602000].map(pigment)),center:gleam,startRadius:0,endRadius:4.75))
        g.stroke(Path(ellipseIn:bead),with:.color(pigment(0xffc548)),lineWidth:0.65)
        g.fill(Path(ellipseIn:CGRect(x:gleam.x-1.4,y:gleam.y-1,width:2.8,height:2)),with:.color(.white))
    }
}

private func plate(_ r: CGRect, _ inset: CGFloat = 0, _ radius: CGFloat = 8) -> Path {
    Path(roundedRect:r.insetBy(dx:inset,dy:inset), cornerRadius:max(0,radius-inset))
}

private func metal(_ r: CGRect, _ horizontal: Bool = false) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:[0x8e4329,0xffcd93,0xbe6336,0x702e1c,0xe49055,0xffdbab,0x9c4425].map(pigment)),
                    startPoint:r.origin,endPoint:CGPoint(x:r.minX+(horizontal ? r.width : 9),y:r.minY+(horizontal ? 9 : r.height)))
}

private func copper(_ g: inout GraphicsContext, _ r: CGRect, _ side: Bool) {
    g.fill(plate(r,0,12),with:.color(pigment(0x531909)))
    g.fill(plate(r,0.45,12),with:metal(r,side))
    g.fill(plate(r,1.25,12),with:.color(pigment(0xffdaa9)))
    g.fill(plate(r,2.45,12),with:.color(pigment(0xca6634)))
    g.fill(plate(r,3.65,12),with:.color(pigment(0x571d0c)))
    g.fill(plate(r,4.8,12),with:.linearGradient(Gradient(colors:[0x8b3920,0xd37b49,0x933914].map(pigment)),
        startPoint:r.origin,endPoint:CGPoint(x:side ? r.maxX : 0,y:side ? 0 : r.maxY)))
    var field = g
    field.clip(to:plate(r,4.8,12))
    for j in 0...Int(r.height/13)+1 {
        for i in 0...Int(r.width/14)+1 {
            let seed = Double(i*129+j*47+i*j)
            let radius = 7.8 + 1.3*sin(seed*7.31)
            let x = Double(i*14 + j%2*7) + 2*sin(seed)
            let y = Double(j*13) + 2*cos(seed*5)
            var face = Path()
            for n in 0..<8 {
                let angle = Double(n) * .pi/4 + seed
                let size = radius*(1+0.08*sin(seed+Double(n)*4))
                let pt = CGPoint(x:x+size*cos(angle),y:y+size*sin(angle))
                if n == 0 { face.move(to:pt) } else { face.addLine(to:pt) }
            }
            face.closeSubpath()
            let shades = Gradient(colors:[pigment(0x60200e).opacity(0.64),pigment(0xad4f29).opacity(0.22),
                                          pigment(0xffc487).opacity(0.78)])
            field.fill(face,with:.linearGradient(shades,startPoint:CGPoint(x:x-radius*0.5,y:y-radius*0.6),
                                               endPoint:CGPoint(x:x+radius*0.5,y:y+radius*0.75)))
        }
    }
}

private func nuts(_ g: inout GraphicsContext, _ r:CGRect) {
    let tones = [0x85892a,0xd6d363,0x60621c,0xb0b843,0xf1dd8c]
    for x in [-1.0,1.0] {
        for y in [-1.0,1.0] {
            var corner = g
            corner.translateBy(x:x < 0 ? r.maxX : r.minX, y:y < 0 ? r.maxY : r.minY)
            corner.scaleBy(x:x,y:y)
            let seed = x*4+y*2+r.width*0.1
            for i in 0..<19 {
                let k = seed+Double(i)*3.42
                let reach = i < 14 ? 4.1+3.1*sin(k) : 7+Double(i-14)*1.5
                let cross = 3.6+2.6*cos(k*3.2)
                var crumb = corner
                crumb.translateBy(x:i%3 == 0 ? cross : reach,y:i%3 == 0 ? reach : cross)
                crumb.rotate(by:.radians(k))
                let size = (i < 9 ? 1.7 : 0.94)+0.47*sin(k*7)
                var p = Path()
                p.move(to:CGPoint(x:-size,y:-0.2*size))
                p.addLine(to:CGPoint(x:0.3*size,y:-0.83*size))
                p.addLine(to:CGPoint(x:size,y:0.41*size))
                p.addLine(to:CGPoint(x:-0.37*size,y:0.78*size))
                p.closeSubpath()
                crumb.fill(p.offsetBy(dx:0.4,dy:0.45),with:.color(pigment(0x412109)))
                crumb.fill(p,with:.color(pigment(tones[i%tones.count])))
            }
        }
    }
}

private func syrup(_ g: inout GraphicsContext, _ r: CGRect) {
    let y = r.maxY-0.7
    let width = min(32,r.width*0.49)
    let x = r.midX + r.width*0.09
    var pool = Path()
    pool.move(to:CGPoint(x:x-width/2,y:y))
    pool.addQuadCurve(to:CGPoint(x:x-2,y:y-1.5),control:CGPoint(x:x-3,y:y-0.2))
    pool.addCurve(to:CGPoint(x:x+2,y:y-1.6),control1:CGPoint(x:x-1,y:y-6.4),control2:CGPoint(x:x+1.6,y:y-6))
    pool.addQuadCurve(to:CGPoint(x:x+width/2,y:y),control:CGPoint(x:x+4,y:y))
    pool.addQuadCurve(to:CGPoint(x:x-width/2,y:y),control:CGPoint(x:x,y:y+1.8))
    g.fill(pool,with:.linearGradient(Gradient(colors:[0xffcf44,0xa73200,0xffa109].map(pigment)),
        startPoint:CGPoint(x:x,y:y-4),endPoint:CGPoint(x:x,y:y+0.6)))
    g.fill(Path(ellipseIn:CGRect(x:x-1,y:y-3.2,width:1.45,height:1.85)),with:.color(pigment(0xffefa6)))
    g.fill(Path(ellipseIn:CGRect(x:x-width*0.3,y:y-0.5,width:width*0.28,height:0.8)),with:.color(pigment(0xffdd72)))
}

private func pastry(_ g: inout GraphicsContext, _ r:CGRect) {
    g.fill(plate(r,-0.55),with:metal(r))
    g.fill(plate(r,0.2),with:.color(pigment(0x290b02)))
    g.fill(plate(r,6.65),with:.linearGradient(Gradient(colors:[0x682a0b,0x451802,0x311004,0x4b1905].map(pigment)),startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY)))
    g.stroke(plate(r,6.65),with:.color(pigment(0xbd6122)),lineWidth:0.6)
    for side in 0..<4 {
        for (i,cut) in Cut.row(r,side:side).enumerated() {
            cut.draw(&g,i)
        }
    }
    syrup(&g,r)
    nuts(&g,r)
}

private struct Tray: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var entered = Date()
    var body: some View {
        let bounds = CGRect(origin:.zero,size:c.size).insetBy(dx:4.8,dy:4.8)
        let frames = c.tiles.map { tile in
            let fit = tile.intersection(bounds)
            return fit.isNull || min(fit.width,fit.height) < 20 ? tile : fit
        }
        ZStack {
            Canvas { g,size in
                copper(&g,CGRect(origin:.zero,size:size),c.edge != .bottom)
                for r in frames { pastry(&g,r) }
                for button in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
                    g.fill(plate(button,0,6),with:.color(pigment(0x421705)))
                    g.stroke(plate(button,0,6),with:metal(button),lineWidth:0.9)
                }
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,_ in
                    for (i,r) in frames.enumerated() {
                        if !reduced {
                            let u = 0.5 + 0.72*sin(t*0.29 + Double(i)*0.6)
                            let x = r.minX + u*r.width
                            let span = max(26,r.width*0.29)
                            let honey = pigment(0xffb943)
                            g.fill(plate(r,6.85),with:.linearGradient(Gradient(colors:[.clear,honey.opacity(0.083),.clear]),startPoint:CGPoint(x:x-span,y:r.midY),endPoint:CGPoint(x:x+span,y:r.midY+span*0.65)))
                        }
                        let pressed = c.pressedIndex == i
                        guard c.hoveredIndex == i || pressed else { continue }
                        g.stroke(plate(r,2),with:.color(pigment(0xff9000).opacity(0.32)),lineWidth:6)
                        g.stroke(plate(r,6.65),with:.color(pigment(0xffcc46)),lineWidth:pressed ? 2 : 1)
                        var rim = plate(r,-0.55)
                        rim.addPath(plate(r,6.85))
                        var light = g
                        light.clip(to:rim, style:FillStyle(eoFill:true))
                        let elapsed = max(0, Date().timeIntervalSince(entered))
                        let phase = elapsed/4.8
                        for side in 0..<4 {
                            for cut in Cut.row(r,side:side) {
                                let heat = reduced || pressed ? 1 : cut.heat(phase-0.022)
                                if heat > 0.05 {
                                    let halo = CGRect(x:cut.center.x-9,y:cut.center.y-9,width:18,height:18)
                                    light.fill(Path(ellipseIn:halo),with:.radialGradient(Gradient(colors:[pigment(0xffbd09).opacity(heat*0.82),.clear]),center:cut.center,startRadius:1,endRadius:9))
                                    var edge = Path()
                                    edge.move(to:cut.point(-cut.half,cut.depth*0.86))
                                    edge.addLine(to:cut.point(0,cut.height+cut.depth*0.86))
                                    edge.addLine(to:cut.point(cut.half,cut.depth*0.86))
                                    g.stroke(edge,with:.color(pigment(0xffed85).opacity(heat)),lineWidth:1)
                                }
                                g.fill(cut.diamond(),with:.color(pigment(0xffcf13).opacity(0.08+heat*0.92)))
                                g.fill(cut.diamond(0,crown:true),with:.color(pigment(0xfffcc6).opacity(0.08+heat*0.92)))
                            }
                        }
                        if pressed { g.fill(plate(r,6.85),with:.color(pigment(0x210700).opacity(0.52))) }
                        nuts(&g,r)
                        if !reduced && !pressed {
                            SyrupFlow(r:r).draw(&light,phase:phase)
                        }
                    }
                }
            }
        }
        .onChange(of: c.hoveredIndex) { _, _ in entered = Date() }
    }
}
