import DockMagicKit
import SwiftUI

struct PapelPicadoSkin: DockSkin {
    let id = "papel-picado"
    let name = "Papel Picado"
    var shell: SkinShell { SkinShell(cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .white.opacity(0.05), pressed: .white.opacity(0.1),
                   selected: .white.opacity(0.08), text: .white,
                   secondaryText: .white, separator: Fiesta.light)
    }
    func background(_ c: SkinContext) -> some View { Fiesta(c: c) }
}

struct Fiesta: View {
    let c: SkinContext
    static let light = Color(red: 1, green: 0.88, blue: 0.57)
    static let ink = Color(red: 0.025, green: 0.046, blue: 0.16)
    static let paper = [Color(red:1,green:0.085,blue:0.43),
                        Color(red:1,green:0.44,blue:0.04),
                        Color(red:0,green:0.88,blue:0.78),
                        Color(red:0.69,green:0.3,blue:1)]
    static func swing(_ time: Double, _ index: Int, _ active: Bool) -> Double {
        let phase = time * 1.64 - Double(index) * 0.83
        return active ? 15 * sin(phase * 1.65) : 3 * sin(phase) + 1.6 * sin(phase * 1.53)
    }
    // Local coordinates use a 24-point top fold and a five-lobed hem.
    static let banner: Path = {
        var p = Path()
        p.move(to: .init(x:-12,y:0))
        p.addLine(to: .init(x:12,y:0))
        p.addLine(to: .init(x:12,y:13))
        for i in 0..<5 {
            let x = 12 - CGFloat(i)*4.8
            p.addQuadCurve(to: .init(x:x-4.8,y:13),control: .init(x:x-2.4,y:18))
        }
        p.closeSubpath()
        return p
    }()
    static let lace: Path = {
        var p = Path()
        p.addEllipse(in: CGRect(x:-1.25,y:6,width:2.5,height:2.5))
        for i in 0..<8 {
            let angle = CGFloat(i) * .pi / 4
            p.addEllipse(in: CGRect(x:-1.08,y:1.65,width:2.16,height:3.7),
                         transform: CGAffineTransform(translationX:0,y:7.25).rotated(by:angle))
        }
        for x: CGFloat in [-9,9] {
            for y: CGFloat in [3.4,7.4,11.4] {
                p.move(to:.init(x:x-1.85,y:y))
                p.addLine(to:.init(x:x,y:y-1.65))
                p.addLine(to:.init(x:x+1.85,y:y))
                p.addLine(to:.init(x:x,y:y+1.65))
                p.closeSubpath()
            }
        }
        return p
    }()
    var bottom: Bool { c.edge == .bottom }
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.25,green:0.17,blue:0.38),
                                   Color(red:0.07,green:0.15,blue:0.33),
                                   Color(red:0.15,green:0.08,blue:0.29)],
                           startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { g,s in
                let n = max(1,Int((bottom ? s.width : s.height)/125))
                for i in 0...n {
                    let u = CGFloat(i)/CGFloat(n)
                    let center = CGPoint(x:bottom ? s.width*u : s.width*0.5,
                                         y:bottom ? 7 : s.height*u)
                    g.fill(Path(CGRect(origin:.zero,size:s)),with:.radialGradient(
                        Gradient(colors:[.orange.opacity(0.68),.pink.opacity(0.24),.clear]),
                        center:center,startRadius:0,endRadius:86))
                }
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,s in
                    garlands(&g,s,t)
                }
            }
            Canvas { g,s in
                plates(&g,s)
            }
        }
    }

    static func count(_ width: CGFloat, pitch: CGFloat) -> Int {
        max(1,Int((width/pitch).rounded()))
    }
    func row(_ g: inout GraphicsContext, _ t: Double, _ x: CGFloat, _ y: CGFloat,
             _ width: CGFloat, _ pitch: CGFloat, _ depth: CGFloat, _ seed: Int,
             target: CGFloat? = nil) {
        guard width >= 10 else { return }
        let count = Self.count(width,pitch:pitch)
        let step = width/CGFloat(count)
        let scale = min(step/30,pitch/28)
        let active = target.map { min(count-1,max(0,Int(($0-x)/step))) }
        var thread = Path()
        thread.move(to:.init(x:x,y:y))
        thread.addQuadCurve(to:.init(x:x+width,y:y),control:.init(x:x+width/2,y:y+2*depth))
        g.stroke(thread,with:.color(Self.light),lineWidth:1)
        for i in 0..<count {
            let u = (CGFloat(i)+0.5)/CGFloat(count)
            let hot = active == i
            var f = g
            f.translateBy(x:x+width*u,y:y+4*depth*u*(1-u))
            f.rotate(by:.radians(atan(4*depth*(1-2*u)/width)))
            let angle = Self.swing(t,i+seed,hot)
            // Shearing about the stitched edge keeps both corners on the cord.
            f.concatenate(CGAffineTransform(a:1,b:0,c:angle/57,d:1-abs(angle)/180,tx:0,ty:0))
            f.scaleBy(x:hot ? min(scale,step/34) : scale,y:scale * 0.9)
            if hot { f.stroke(Self.banner,with:.color(Self.light),lineWidth:3.6) }
            f.fill(Self.banner,with:.color(Self.paper[(i+seed)%4]))
            if scale < 0.72 {
                f.fill(Path(ellipseIn:CGRect(x:-4,y:3,width:8,height:8)),with:.color(Self.light))
            } else {
                f.fill(Self.lace,with:.color(hot ? .white : Self.light))
            }
        }
    }

    func garlands(_ g: inout GraphicsContext,_ s: CGSize,_ t: Double) {
        let w = s.width, h = s.height
        let index = c.pressedIndex ?? c.hoveredIndex
        let tile = c.tiles.enumerated().first { $0.offset == index }?.element
        if bottom {
            let end = c.separator?.minX ?? c.addButton?.minX ?? w
            let pitch = min(42,h*0.69)
            row(&g,t,4,2,end-6,pitch,3,0,target:tile?.midX)
            let span = min((end-30)*0.44,92)
            for x in [CGFloat(19),end-span-8] {
                row(&g,t,x,h-13,span,17,2,2)
            }
            if let button = c.addButton {
                row(&g,t,end+2,h*0.30,button.minX-end-3,24,0,2)
                row(&g,t,button.maxX+1,h*0.30,w-button.maxX-5,24,0,0)
            }
        } else {
            let mid = c.pinButton ?? CGRect(x:w/2,y:0,width:0,height:0)
            row(&g,t,4,3,mid.minX-5,21,1,0)
            row(&g,t,mid.maxX+1,3,w-mid.maxX-5,21,1,2)
            for (i,r) in c.tiles.enumerated() {
                let y = max(i == 0 ? mid.maxY+1 : 1,r.minY-2)
                row(&g,t,2,y,w-4,min(35,r.height*0.50),3,i,
                    target:i == index ? w/2 : nil)
            }
            if let last = c.tiles.last {
                row(&g,t,19,last.maxY-12,w-38,16,1,1)
            }
        }
    }

    func bloom(_ g: inout GraphicsContext,_ x: CGFloat,_ y: CGFloat,_ diameter: CGFloat) {
        guard diameter >= 8 else { return }
        var f = g
        f.translateBy(x:x,y:y)
        f.scaleBy(x:diameter/20,y:diameter/20)
        for _ in 0..<9 {
            f.rotate(by:.degrees(40))
            f.fill(Path(ellipseIn:CGRect(x:-3.2,y:-10,width:6.4,height:9)),with:.color(.orange))
            f.fill(Path(ellipseIn:CGRect(x:-2,y:-7,width:4,height:6)),with:.color(.yellow))
        }
        f.fill(Path(ellipseIn:CGRect(x:-3,y:-3,width:6,height:6)),with:.color(.red))
    }

    func plates(_ g: inout GraphicsContext,_ s: CGSize) {
        let w = s.width, h = s.height
        if bottom {
            bloom(&g,10,h-10,16)
            if let gear = c.settingsButton {
                let d = min(16,w-gear.maxX-2)
                bloom(&g,gear.maxX+1+d/2,h-11,d)
                let start = c.separator?.maxX ?? gear.minX
                let size = min(16,gear.minX-start-2)
                bloom(&g,start+1+size/2,h-11,size)
            }
        } else {
            let end = min(c.separator?.minY ?? h-28, c.addButton?.minY ?? h-28)
            for x in [CGFloat(11),w-11] {
                bloom(&g,x,end-10,15)
            }
        }
        for (i,r) in c.tiles.enumerated() {
            let hot = i == (c.pressedIndex ?? c.hoveredIndex)
            let p = Path(roundedRect:r,cornerRadius:min(9,r.height*0.2))
            let base = hot ? Color(red:0.04,green:0.24,blue:0.35) : Self.ink
            g.fill(p,with:.linearGradient(Gradient(stops:[
                .init(color:base.opacity(0.12),location:0),
                .init(color:base.opacity(0.82),location: min(0.36,20/r.height)),
                .init(color:base.opacity(0.78),location:0.78),
                .init(color:base.opacity(0.29),location:1)]),
                startPoint:.init(x:0,y:r.minY),endPoint:.init(x:0,y:r.maxY)))
            if hot {
                g.stroke(p,with:.color(c.pressedIndex == i ? .white : Self.light),lineWidth:2.6)
            } else {
                g.stroke(p,with:.color(.white.opacity(0.13)),lineWidth:0.7)
            }
        }
        for r in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
            g.fill(Path(roundedRect:r,cornerRadius:5),with:.color(Self.ink.opacity(0.74)))
        }

    }
}
