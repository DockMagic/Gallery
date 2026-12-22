import SwiftUI

let ink = Color(red: 0.14, green: 0.095, blue: 0.068)
let wine = Color(red: 0.56, green: 0.105, blue: 0.094)
let moss = Color(red: 0.10, green: 0.37, blue: 0.26)
let brass = Color(red: 0.59, green: 0.41, blue: 0.20)
let umber = Color(red: 0.40, green: 0.29, blue: 0.20)
let ivory = Color(red: 1, green: 0.977, blue: 0.898)

struct Paper: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.95, green: 0.884, blue: 0.745),ivory,
                                    Color(red: 0.985, green: 0.946, blue: 0.83),
                                    Color(red: 0.935, green: 0.856, blue: 0.70)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { g,s in
                var grain = Path()
                var seed: UInt32 = 42
                func rand() -> CGFloat {
                    seed = seed &* 1664525 &+ 1013904223
                    return CGFloat(seed) / CGFloat(UInt32.max)
                }
                for _ in 0..<Int(s.width*s.height/18) {
                    grain.addRect(CGRect(x: rand()*s.width,y: rand()*s.height,width: 0.5+rand(),height: 0.55))
                }
                g.fill(grain, with: .color(umber.opacity(0.095)))
            }
        }
        .drawingGroup()
    }
}

// Coordinates in staff spaces, origin at the top rule, x through the clef.
enum Engrave {
    static func line(_ g: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat,
                     _ width: CGFloat, _ color: Color) {
        var p = Path()
        p.move(to: CGPoint(x: x, y: y))
        p.addLine(to: CGPoint(x: u, y: v))
        g.stroke(p, with: .color(color), lineWidth: width)
    }
    static func clef(_ g: GraphicsContext, _ type: Clef, _ color: Color = ink) {
        var p = Path()
        func move(_ x: CGFloat,_ y: CGFloat) { p.move(to: CGPoint(x:x,y:y)) }
        func curve(_ a: CGFloat,_ b: CGFloat,_ c: CGFloat,_ d: CGFloat,_ x: CGFloat,_ y: CGFloat) {
            p.addCurve(to: CGPoint(x:x,y:y), control1: CGPoint(x:a,y:b), control2: CGPoint(x:c,y:d))
        }
        if type == .treble {
            move(-0.21,3.66)
            curve(-1.55,2.88,-0.24,1.19,0.95,2.07)
            curve(2.12,3.05,0.91,4.72,-0.62,3.94)
            curve(-1.52,3.51,-1.65,2.45,-1.04,1.60)
            curve(-0.48,0.81,0.69,0.13,0.44,-1.04)
            curve(-0.08,-0.83,-0.33,-0.22,-0.20,0.53)
            curve(-0.06,1.33,0.43,3.71,0.52,4.55)
            curve(0.68,5.93,-1.09,5.87,-0.99,4.89)
            curve(-0.91,4.21,0.04,4.49,-0.17,5.04)
            curve(-0.23,5.23,-0.45,5.32,-0.63,5.25)
            curve(-0.31,5.62,0.51,5.42,0.37,4.57)
            curve(0.21,3.56,-0.13,1.91,-0.38,0.51)
            curve(-0.56,-0.62,-0.24,-1.27,0.30,-1.62)
            curve(0.79,-1.25,0.88,-0.22,0.49,0.52)
            curve(0.11,1.30,-1.63,2.14,-0.99,3.36)
            curve(-0.39,4.52,1.46,4.02,0.96,2.84)
            curve(0.51,1.84,-1.11,2.69,-0.21,3.57)
            p.closeSubpath()
        } else {
            move(-1.28,3.56)
            curve(-0.43,3.11,0.18,2.27,0.18,1.17)
            curve(0.18,-0.42,-1.10,-0.02,-1.12,0.91)
            curve(-0.75,0.49,-0.12,1.02,-0.57,1.47)
            curve(-0.83,1.71,-1.31,1.52,-1.30,1.02)
            curve(-1.30,-0.55,0.91,-0.45,0.91,1.15)
            curve(0.91,2.53,-0.43,3.36,-1.26,3.66)
            p.closeSubpath()
            for y in [0.5,1.5] { p.addEllipse(in: CGRect(x:1.13,y:y-0.19,width:0.38,height:0.38)) }
        }
        g.fill(p, with:.color(color))
    }

    static func staff(_ ctx: GraphicsContext, size: CGSize, clef type: Clef, space: CGFloat,
                      tile: Bool, timed: Bool = false) {
        var g = ctx
        let w = size.width/space
        g.translateBy(x: 0, y: size.height/2-2*space)
        g.scaleBy(x:space,y:space)
        let thin = max(tile ? 0.62/space : 0.065,0.058)
        for n in 0...4 {
            line(g,0,CGFloat(n),w,CGFloat(n),thin,ink.opacity(tile ? 0.75 : 0.86))
        }
        line(g,0,0,0,4,thin,ink)
        line(g,w-0.10,0,w-0.10,4,max(0.20,thin),ink)
        if w > 7 { line(g,w-0.46,0,w-0.46,4,thin,ink) }
        if timed { line(g,4.0,-0.36,4.0,4.36,0.15,wine) }
        if w > 6.25 {
            g.translateBy(x:1.69,y:0)
            clef(g,type)
        }
    }
    static func note(_ ctx: GraphicsContext, pitch: Pitch, x: CGFloat, mid: CGFloat, space: CGFloat,
                     color: Color, tile: Bool, ripple: CGFloat = 0) {
        var g = ctx
        g.translateBy(x:x, y:mid+CGFloat(4-pitch.step)*space/2)
        g.scaleBy(x:space,y:space)
        if ripple > 0 && ripple < 1 {
            for lag: CGFloat in [0,0.24] where ripple > lag {
                let f = (ripple-lag)/(1-lag)
                let r = 0.72 + 1.38*f
                let edge = CGFloat(pitch.step-4)/2
                let y = max(0,abs(edge)+r-3.84)*(edge < 0 ? -1 : 1)
                g.stroke(Path(ellipseIn:CGRect(x:-r,y:y-r,width:2*r,height:2*r)),
                         with:.color(moss.opacity(0.65*(1-f))),lineWidth:0.11)
            }
        }
        if pitch.step == -2 || pitch.step == 10 { line(g,-1.05,0,1.05,0,max(0.11,0.7/space),ink) }
        let sign: CGFloat = pitch.step < 4 ? 1 : -1
        let stem = max(0.115,(tile ? 0.9 : 1.2)/space)
        let sx = sign * (0.67 - stem/2)
        line(g,sx,-0.15*sign,sx,(tile ? -3.45 : -3.12)*sign,stem,color)
        g.rotate(by:.degrees(-23))
        g.fill(Path(ellipseIn: CGRect(x:-0.70,y:-0.46,width:1.4,height:0.92)),with:.color(color))
    }
}

struct ClefMark: View {
    let clef: Clef
    var body: some View {
        Canvas { g,s in
            let a = s.height / (clef == .treble ? 7.4 : 5.2)
            g.translateBy(x:s.width/2,y:s.height/2-a*(clef == .treble ? 2 : 1.75))
            g.scaleBy(x:a,y:a)
            Engrave.clef(g,clef)
        }.frame(width:15,height:26)
    }
}

struct Rule: View {
    var body: some View {
        HStack(spacing:5) {
            Rectangle().frame(height:0.65)
            Rectangle().frame(width:4,height:4).rotationEffect(.degrees(45))
        }.foregroundStyle(brass.opacity(0.8))
    }
}
