import DockMagicKit
import SwiftUI

struct ChaletSnowSkin: DockSkin {
    let id = "chalet-snow"
    let name = "Chalet Snow"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.08), text: .white, secondaryText: .white,
                   separator: .white.opacity(0.48))
    }
    func background(_ c: SkinContext) -> some View { Village(c: c) }
}

private let night = Color(red: 0.025, green: 0.072, blue: 0.17)
private let ice = Color(red: 0.77, green: 0.9, blue: 1)
private let fire = Color(red: 1, green: 0.56, blue: 0.19)
private let gold = Color(red: 1, green: 0.84, blue: 0.51)

struct Lodge {
    let x, y, scale: CGFloat
    let lit: Bool

    let treeSide: CGFloat

    static func row(_ frame: CGRect, base: CGFloat, side: Bool, lit: Bool, index: Int) -> [Lodge] {
        let pair = side && frame.width >= 48 && (index % 5 == 0 || index % 5 == 3)
        let count = side ? (pair ? 2 : 1) : max(1, Int(frame.width / 65))
        let pitch = frame.width / CGFloat(count)
        // Keep the full roof and moving snow inside the lower margin.
        let compact = frame.width <= frame.height * 1.08 && !side
        let clearance = side ? min(16, frame.height * 0.19) : min(compact ? 8 : 12, frame.height * 0.285)
        let limit = min((base - frame.maxY + clearance) / 28, pitch / (pair ? 57 : 83))
        return (0..<count).map { i in
            let j = (index + i) % 5
            let direction: CGFloat = pair ? (i == 0 ? 1 : -1) : [1,-1,-1,1,-1][j]
            let factor: CGFloat = [1,0.94,0.84,0.9,1][j]
            let s = limit * factor
            let center = frame.minX + pitch * (CGFloat(i) + 0.5)
            let offset = pitch * (side || compact ? 0.26 : 0.095)
            let shift = pair ? 0 : min(pitch/2 - 28*s, max(14*s,offset))
            return Lodge(x:center - direction*shift, y:base, scale:s, lit:lit, treeSide:pair ? 0 : direction)
        }
    }
    static func snowPosition(_ elapsed: Double) -> CGPoint {
        let p = slide(elapsed)
        let d = min(1,p*1.42)
        return CGPoint(x:4 + d*12 + max(0,p-0.7)*10,
                       y:-23 + d*12 + pow(max(0,p-0.7),2)*88)
    }
    static func slide(_ elapsed: Double) -> Double {
        pow(min(1, max(0, elapsed / 1.45)), 1.65)
    }
}

private func line(_ xy: [CGFloat]) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: xy[0], y: xy[1]))
    for i in stride(from: 2, to: xy.count, by: 2) {
        p.addLine(to: CGPoint(x: xy[i], y: xy[i+1]))
    }
    return p
}
private func box(_ g: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
    g.fill(Path(CGRect(x:x,y:y,width:w,height:h)), with: .color(color))
}
private func fir(_ g: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
    for i in 0..<3 {
        let top = y - (23 - CGFloat(i)*6)*s
        let r = (4 + CGFloat(i)*1.5)*s
        g.fill(line([x,top,x+r,top+11*s,x-r,top+11*s]), with:.color(night))
        g.fill(line([x,top,x+r*0.67,top+7*s,x,top+5*s,x-r*0.67,top+7*s]), with:.color(ice.opacity(0.74)))
    }
}

private extension Lodge {
    func draw(_ ctx: GraphicsContext) {
        var g = ctx
        g.translateBy(x:x,y:y)
        g.scaleBy(x:scale*1.12,y:scale)
        let wood = Color(red:0.38,green:0.17,blue:0.105)
        if lit {
            g.fill(Path(ellipseIn:CGRect(x:-33,y:-23,width:66,height:23)),
                   with:.radialGradient(Gradient(colors:[fire.opacity(0.85),.clear]),
                                        center:CGPoint(x:0,y:-4),startRadius:9,endRadius:32))
        }
        // Receding snow plane and a lit side wall.
        box(g,-22,-10,10,10,Color(red:0.23,green:0.10,blue:0.09))
        box(g,-20,-8,4,6,lit ? gold : fire)
        g.fill(line([-24,-10,-9,-25,0,-25,-14,-10]),with:.color(Color(red:0.48,green:0.69,blue:0.94)))
        box(g,-12,-24,4,11,wood)
        box(g,-13,-25,6,2,ice)
        g.fill(line([-13,0,-13,-10,0,-24,13,-10,13,0]),with:.color(wood))
        for i in 1...3 { box(g,-13,-CGFloat(i)*3,26,0.75,fire.opacity(0.2)) }
        let roof = line([-16,-9,0,-25,16,-9])
        g.stroke(roof,with:.color(night),style:StrokeStyle(lineWidth:6,lineCap:.round,lineJoin:.round))
        g.stroke(roof,with:.color(lit ? .white : ice),style:StrokeStyle(lineWidth:4.2,lineCap:.round,lineJoin:.round))
        box(g,-2.5,-16,5,5,lit ? gold : fire)
        box(g,-2,-8,4,8,night)
        for a: CGFloat in [-7,7] {
            g.fill(Path(ellipseIn:CGRect(x:a-11,y:-15,width:22,height:22)),
                   with:.radialGradient(Gradient(colors:[fire.opacity(lit ? 1 : 0.34),.clear]), center:CGPoint(x:a,y:-4), startRadius:1,endRadius:11))
            box(g,a-3.7,-8.5,7.4,7.5,lit ? .white : Color(red:1,green:0.66,blue:0.22))
            box(g,a-0.55,-8,1.1,7,wood.opacity(0.65))
            box(g,a-3,-1.8,6,1,lit ? gold : fire)
        }
    }
    func drift(_ ctx: GraphicsContext, _ t: Double, _ elapsed: Double) {
        var g = ctx
        g.translateBy(x:x,y:y)
        g.scaleBy(x:scale*1.12,y:scale)
        for i in 0..<5 {
            let u = (t/5 + x*0.17 + Double(i)/5).truncatingRemainder(dividingBy:1)
            let r = 2.2 + 3.2*u
            let dx = 10*u*u + sin(t*1.2 - u*6 + x)*2*u
            let puff = CGRect(x:-10+dx-r,y:-25-18*u-r,width:r*2,height:r*1.6)
            g.fill(Path(ellipseIn:puff),with:.color(ice.opacity(0.18*(1-u))))
        }
        if lit && elapsed < 1.8 {
            for i in 0..<3 {
                let age = elapsed - Double(i)*0.13
                let p = Lodge.slide(age)
                let point = Lodge.snowPosition(age)
                let patch = line([point.x-2,point.y-2,point.x+1,point.y+1])
                g.stroke(patch,with:.color(.white.opacity(min(1,(1-p)*5))),style:StrokeStyle(lineWidth:4.8,lineCap:.round))
            }
        }
    }
}

private struct Village: View {
    let c: SkinContext
    @State private var entered = Date()
    var side: Bool { c.edge != .bottom }
    var active: Int? { c.pressedIndex ?? c.hoveredIndex }
    var body: some View {
        let houses = c.tiles.enumerated().flatMap { i, f in
            Lodge.row(f,base:side ? f.maxY+2.4 : c.size.height-1,side:side,lit:i == active,index:i)
        }
        ZStack {
            Canvas { g, size in
                let w = size.width, h = size.height
                let sky = Gradient(colors:[night,Color(red:0.14,green:0.32,blue:0.54)])
                g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(sky,startPoint:.zero,endPoint:CGPoint(x:side ? w : 0,y:side ? 0 : h)))
                for f in side ? c.tiles : [CGRect(origin:.zero,size:size)] {
                    let b = f.maxY, a = min(f.height,80)
                    for x in stride(from:f.minX,through:f.maxX,by:a*1.5) {
                        let peak = f.minY+a*0.23
                        g.fill(line([x-a,b,x,peak,x+a,b]),with:.color(ice.opacity(0.09)))
                        g.fill(line([x,peak,x+a*0.48,peak+a*0.37,x+a*0.16,peak+a*0.31,x,peak+a*0.41]),with:.color(ice.opacity(0.10)))
                    }
                }
                if !side {
                    box(g,0,h-2,w,2,ice)
                    if let sep = c.separator {
                        let space = w-sep.maxX
                        let s = min(space/55,h/52)
                        fir(g,sep.maxX+10*s,h-2,s)
                        fir(g,w-9*s,h-2,s*0.75)
                    }
                } else {
                    box(g,0,h-3,w,3,ice)
                    if let a = c.addButton, let b = c.settingsButton {
                        let margin = min(min(a.minX,b.minX),w-max(a.maxX,b.maxX))
                        let s = min(margin/16,(h-max(a.minY,b.minY)-3)/24)
                        if s >= 0.54 {
                            fir(g,margin/2,h-3,s)
                            fir(g,w-margin/2,h-3,s)
                        }
                    }
                }
                for (i,f) in c.tiles.enumerated() {
                    let plate = Path(roundedRect:f,cornerRadius:7)
                    let shade = Gradient(colors:[night.opacity(0.68),night.opacity(0.53),night.opacity(i == active ? 0.01 : 0.19)])
                    g.fill(plate,with:.linearGradient(shade,startPoint:CGPoint(x:f.midX,y:f.maxY-15),endPoint:CGPoint(x:f.midX,y:f.maxY)))
                    if i == active {
                        let r = f.insetBy(dx:-1.2,dy:-1.3)
                        let y = r.minY+3
                        let halo = line([r.minX,y,r.midX-min(15,r.width/3),y,r.midX,r.minY-0.6,r.midX+min(15,r.width/3),y,r.maxX,y,r.maxX,r.maxY-4,r.maxX-4,r.maxY,r.minX+4,r.maxY,r.minX,r.maxY-4,r.minX,y])
                        g.fill(halo,with:.linearGradient(Gradient(colors:[fire.opacity(0.04),fire.opacity(0.16)]),startPoint:CGPoint(x:r.midX,y:y),endPoint:CGPoint(x:r.midX,y:r.maxY)))
                        g.stroke(halo,with:.color(c.pressedIndex == nil ? gold : .white),style:StrokeStyle(lineWidth:2,lineJoin:.round))
                    }
                }
                for l in houses {
                    let s = l.scale
                    if l.treeSide != 0 { fir(g,l.x+l.treeSide*37*s,l.y,s*1.2) }
                    if l.treeSide > 0 || (side && l.treeSide < 0) {
                        fir(g,l.x+l.treeSide*48*s,l.y,s*0.88)
                    }
                    l.draw(g)
                }
                for (button,kind) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    if let f = button {
                        let p = Path(ellipseIn:f)
                        g.fill(p,with:.color(night.opacity(0.55)))
                        if c.hoveredControl == kind || c.pressedControl == kind {
                            g.stroke(p,with:.color(gold),lineWidth:2)
                        }
                    }
                }
            }
            DMAnimation(c,fps:8) { t in
                Canvas { g,size in
                    for frame in [c.separator,c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
                        g.clip(to:Path(frame),style:FillStyle(),options:.inverse)
                    }
                    let elapsed = Date().timeIntervalSince(entered)
                    for l in houses { l.drift(g,t,elapsed) }
                    let w = size.width, h = size.height
                    for i in 0..<Int(w*h/510) {
                        let n = Double(i)
                        let y = (n*73.37+t*(5+n.truncatingRemainder(dividingBy:6))).truncatingRemainder(dividingBy:h+4)-2
                        let x = (n*147.61+w+sin(t*0.63+n)*4).truncatingRemainder(dividingBy:w)
                        let d = i%3 == 0 ? 2.2 : 1.5
                        let overContent = c.tiles.contains { $0.insetBy(dx:1,dy:3).contains(CGPoint(x:x,y:y)) }
                        g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:d,height:d)),with:.color(.white.opacity(overContent ? 0.11 : 0.4)))
                    }
                }
            }
        }.onChange(of:active) { _,_ in entered = Date() }
    }
}
