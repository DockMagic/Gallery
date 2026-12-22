import DockMagicKit
import SwiftUI

func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

struct MangroveShallowsSkin: DockSkin {
    let id = "mangrove-shallows"
    let name = "Mangrove Shallows"
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: ink(0x98ffcc).opacity(0.09),
                   pressed: ink(0xffcf78).opacity(0.16), selected: ink(0x68dfbb).opacity(0.1),
                   text: ink(0xfff4d6), secondaryText: ink(0xe4dfbc), separator: ink(0xbce3bb).opacity(0.5))
    }
    func background(_ c: SkinContext) -> some View {
        Shore(c: c)
    }
}

struct Shore: View {
    let c: SkinContext
    var bottom: Bool { c.edge == .bottom }
    var active: Int? { c.pressedIndex ?? c.hoveredIndex }

    static func phase(_ time: Double, _ period: Double) -> Double {
        let cycles = time / period
        return cycles - floor(cycles)
    }
    static func step(_ t: Double) -> Double {
        let u = min(1, max(0, t / 0.65))
        return u*u*(3-2*u)
    }
    static func frame(_ r: CGRect) -> Path {
        Path(roundedRect: r, cornerRadius: min(10, min(r.width,r.height)*0.23))
    }

    var body: some View {
        ZStack {
            Canvas { g, s in
                landscape(&g,s)
                for r in c.occupied {
                    g.fill(Self.frame(r), with: .color(ink(0x031e20).opacity(0.76)))
                }
                if let i = active, c.tiles.indices.contains(i) {
                    let r = c.tiles[i]
                    g.stroke(Self.frame(r), with: .color(ink(0xffe1a0)), lineWidth: 1.45)
                }
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, s in
                    tide(&g,s,t)
                }
            }.id(active)
        }.clipped()
    }

    func landscape(_ g: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        let unit = min(86, bottom ? h : w)
        let beach = unit * 0.075
        g.fill(Path(CGRect(origin:.zero,size:s)), with: .linearGradient(
            Gradient(colors:[ink(0x082d22),ink(0x155442),ink(0x25947a),ink(0x69bf93)]),
            startPoint:.zero,endPoint:CGPoint(x:0,y:h)))

        // Two scalloped banks, with a narrow wet rim.
        for layer in 0...1 {
            var bank = Path()
            bank.move(to: CGPoint(x:0,y:h))
            for x in stride(from: CGFloat(0), through:w+3, by:3) {
                let y = h - beach*(1.06 + 0.29*sin(x/17) + 0.18*cos(x/7) - CGFloat(layer)*0.4)
                bank.addLine(to:CGPoint(x:x,y:y))
            }
            bank.addLine(to:CGPoint(x:w+3,y:h))
            g.fill(bank,with:.color(ink(layer == 0 ? 0xf6dda1 : 0xc18d56)))
        }
        for i in 0..<Int(w/4) {
            let x = CGFloat(i)*4.0
            let y = h - beach*(0.4+0.28*cos(x*7))
            g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:1.6,height:0.85)),with:.color(ink(0x81562f)))
        }

        func tree(_ x: CGFloat, _ y: CGFloat, _ scale: CGFloat, _ sign: CGFloat) {
            var a = g
            a.translateBy(x:x,y:y)
            a.scaleBy(x:scale*sign,y:scale)
            func root(_ points: [CGFloat], _ width: CGFloat) {
                var p = Path()
                p.move(to:CGPoint(x:points[0],y:points[1]))
                for i in stride(from:2,to:points.count,by:6) {
                    p.addCurve(to:CGPoint(x:points[i+4],y:points[i+5]),control1:CGPoint(x:points[i],y:points[i+1]),control2:CGPoint(x:points[i+2],y:points[i+3]))
                }
                for (color,d) in [(0x301f18,width+1),(0x995330,width),(0xd88b4c,width*0.27)] {
                    a.stroke(p,with:.color(ink(color)),style:StrokeStyle(lineWidth:d,lineCap:.round))
                }
                let foot = p.currentPoint ?? .zero
                a.stroke(Path(ellipseIn:CGRect(x:foot.x-5,y:foot.y-0.8,width:10,height:1.8)),with:.color(ink(0xa7eaca)),lineWidth:0.6)
            }
            root([-3,-3,-7,13,15,4,17,19,19,29,29,23,31,37],3)
            root([1,5,-1,18,-19,9,-21,26,-22,32,-26,30,-28,35],3.5)
            root([0,-2,7,16,-5,16,-4,24,-3,32,-12,32,-10,41],4.3)
            root([0,14,-1,24,9,20,8,31,7,37,14,36,15,39],2.7)
            root([-4,23,-6,31,1,29,0,38],2.1)
        }
        func leaves(_ x: CGFloat, _ y: CGFloat, _ n: Int) {
            var a = g
            a.translateBy(x:x,y:y)
            a.scaleBy(x:1.15,y:1.25)
            a.rotate(by:.degrees(Double(n%2 == 0 ? 29 : 143) + 13*sin(Double(n))))
            var p = Path()
            p.move(to:.zero)
            p.addQuadCurve(to:CGPoint(x:12,y:0),control:CGPoint(x:6,y:-6))
            p.addQuadCurve(to:.zero,control:CGPoint(x:5,y:5))
            a.fill(p,with:.color(ink([0x227047,0x387b39,0x175539,0x599545,0x206339][n%5])))
            a.stroke(Path(CGRect(x:1,y:0,width:8,height:0.25)),with:.color(ink(0xb5ca72).opacity(0.55)),lineWidth:0.35)
        }
        // Short reflected strokes break up the water between roots.
        for i in 0..<Int((bottom ? w : h)/6) {
            let k = CGFloat(i)
            let x = bottom ? k*6 : (w-12)*(0.5+0.5*sin(k*15))
            let y = bottom ? h-beach-1.8+1.6*sin(k*4) : k*6
            g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:6+5*cos(k*7),height:0.8)),with:.color(ink(0xc6ffd2).opacity(0.55)))
        }
        if bottom {
            for (i,r) in c.tiles.enumerated() {
                tree(r.minX-1,0,h/50,i%2 == 0 ? 1 : -1)
            }
            tree(c.tiles.last?.maxX ?? w/2,0,h/52,-1)
        } else {
            for (i,r) in c.tiles.enumerated() {
                let left = i%2 == 0
                let x = left ? 3 : w-3
                tree(x,r.minY-2,r.height/48,left ? 1 : -1)
                for j in 0...5 { leaves(x,r.minY-4+CGFloat(j)*1.4,i+j) }
            }
        }
        for i in 0...Int(w/4) {
            leaves(CGFloat(i*4),CGFloat(i%4)-1,i)
        }
    }

    func tide(_ g: inout GraphicsContext, _ s: CGSize, _ t: Double) {
        func ring(_ x: CGFloat, _ y: CGFloat, _ u: Double) {
            let radius = 3 + 18*u
            let rect = CGRect(x:x-radius,y:y-radius*0.17,width:radius*2,height:radius*0.34)
            g.stroke(Path(ellipseIn:rect),with:.color(ink(0xb3ffdd).opacity(0.9*(1-u))),lineWidth:0.95)
        }
        for (i,r) in c.tiles.enumerated() {
            let hot = i == active
            let y = bottom ? s.height-5 : r.maxY+2
            let x = bottom ? r.maxX-13 : r.midX
            let phase = Self.phase(t+Double(i)*3.71,9)
            if hot {
                let u = Self.phase(t,3.6)
                let shift = Self.step(u*3.6) - Self.step(u*3.6-1.8)
                let cx = x + (bottom ? -1 : 1)*(shift-0.5)*min(16,r.width*0.3)
                let wave = Self.phase(t,1.8)
                ring(cx,y,wave)
                ring(cx,y,Self.phase(t+0.9,1.8))
                crab(&g,cx,y-2+0.55*sin(t*22),1)
            } else if phase < 0.2 && i%3 != 0 {
                ring(x,y,phase*5)
            } else if i%3 == 0 {
                crab(&g,bottom ? r.maxX : r.minX+11,y-2,0.78)
            }
        }
    }

    func crab(_ g: inout GraphicsContext,_ x: CGFloat,_ y: CGFloat,_ scale: CGFloat) {
        var a = g
        a.translateBy(x:x,y:y)
        a.scaleBy(x:scale,y:scale)
        func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ rgb:Int) {
            a.fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(ink(rgb)))
        }
        oval(0,2,14,3,0x124439)
        for side: CGFloat in [-1,1] {
            for j in 0...1 {
                var p = Path()
                let d = CGFloat(j)*1.8
                p.move(to:CGPoint(x:side*3,y:0))
                p.addQuadCurve(to:CGPoint(x:side*(5+d),y:3-d),control:CGPoint(x:side*(5+d),y:-2))
                a.stroke(p,with:.color(ink(0xff8041)),lineWidth:1.1)
            }
            oval(side*6,-2.2,3.6,3.6,0xff7036)
        }
        oval(0,0,9,5.4,0xfa542a)
        oval(-0.6,-0.8,6.8,2.7,0xff9860)
        for side: CGFloat in [-1,1] {
            oval(side*2,-2.7,2.5,2.8,0xfff3ce)
            oval(side*2,-2.6,1.3,1.6,0x2a1715)
        }
    }
}
