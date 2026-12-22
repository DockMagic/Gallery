import SwiftUI
import DockMagicKit

struct FlyingCoin: View {
    let book: Ledger
    let launch: Date?
    let diameter: CGFloat
    var headroom = 0.13
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        Group {
            if let launch, !reduce {
                TimelineView(.explicit((0...41).map { launch.addingTimeInterval(Double($0)/30) })) { time in
                    let f = Flight(time.date.timeIntervalSince(launch),change:(book.rolls.dropLast().last ?? false) != book.side)
                    Coin(side:book.side, design:book.design, f:f)
                        .scaleEffect(1-0.1*f.lift)
                        .rotationEffect(.degrees(f.sway))
                        .offset(y:-diameter*headroom*f.lift)
                }
            } else { Coin(side:book.side, design:book.design) }
        }.frame(width:diameter,height:diameter)
    }
}

struct Coin: View {
    var side: Bool
    var design: Int
    var f = Flight(-1,change:false)
    var body: some View {
        Canvas { g,size in
            let scale = min(size.width,size.height)/104
            g.translateBy(x:size.width/2,y:size.height/2)
            g.scaleBy(x:scale,y:scale)
            let cosine = cos(f.tilt)
            let back = side != (cosine < 0)
            let dark = Color(red:0.22,green:0.087,blue:0.05)
            let brown = Color(red:0.53,green:0.24,blue:0.1)
            let brass = Color(red:0.85,green:0.49,blue:0.21)
            let light = Color(red:1,green:0.9,blue:0.65)
            func metal(_ colors:[Color],_ x:Double = 0) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:-37+x,y:-34),endPoint:CGPoint(x:37+x,y:34))
            }
            func circle(_ r:Double) -> Path {
                Path(ellipseIn:CGRect(x:-r,y:-r,width:2*r,height:2*r))
            }
            let depth = 4+7*abs(sin(f.tilt))
            let h = 46*abs(cosine)
            let rim = CGRect(x:-48,y:-h-depth/2+2,width:96,height:2*h+depth)
            g.fill(Path(roundedRect:rim,cornerSize:CGSize(width:48,height:h+1)),with:
                .linearGradient(Gradient(colors:[dark,brass,brown,dark,brass,dark]),startPoint:.init(x:-48,y:0),endPoint:.init(x:48,y:0)))
            guard abs(cosine)>0.025 else { return }
            g.translateBy(x:0,y:2-depth/2)
            g.scaleBy(x:1,y:abs(cosine))
            let shine = metal([brown,light,brass,brown,gold,brass],f.glint*46)
            g.fill(circle(48),with:shine)
            g.fill(circle(44),with:.color(dark))
            g.fill(circle(42.5),with:metal([brass,brown,dark,brown],f.glint*30))
            if size.width > 29 {
                for _ in 0..<36 {
                    g.fill(Path(ellipseIn:CGRect(x:-1.2,y:-41,width:2.4,height:2.4)),with:.color(gold.opacity(0.88)))
                    g.rotate(by:.degrees(10))
                }
                g.stroke(circle(36),with:.color(brass),lineWidth:1.4)
            }
            var p = Path()
            func point(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
            func polygon(_ points:[CGPoint]) {
                p.addLines(points)
                p.closeSubpath()
            }
            switch (design,back) {
            case (0,false):
                for i in 0..<24 {
                    let a = Double(i)*Double.pi/12
                    let r = i%2 == 0 ? (i%4 == 0 ? 33.0 : 27.0) : 15.5
                    let v = point(r*cos(a),r*sin(a))
                    if i == 0 { p.move(to:v) } else { p.addLine(to:v) }
                }
                p.closeSubpath()
            case (0,true):
                p.move(to:point(1,-28))
                p.addCurve(to:point(26,10),control1:point(-18,0),control2:point(7,20))
                p.addCurve(to:point(1,-28),control1:point(3,55),control2:point(-62,-13))
                polygon([point(14,-23),point(17,-15),point(25,-12),point(17,-9),point(14,-1),point(11,-9),point(3,-12),point(11,-15)])
            case (1,false):
                polygon([point(-31,15),point(-9,-24),point(3,-5),point(13,-17),point(31,15)])
                p.addEllipse(in:CGRect(x:6,y:-29,width:10,height:10))
            case (1,true):
                for y in [-15.0,0,15] {
                    p.move(to:point(-28,y))
                    p.addCurve(to:point(28,y-4),control1:point(-6,y+12),control2:point(4,y-21))
                    p.addCurve(to:point(-28,y),control1:point(9,y-6),control2:point(-7,y+23))
                }
            case (2,false):
                p.move(to:point(22,-25))
                p.addQuadCurve(to:point(-21,19),control:point(-34,-22))
                p.addLine(to:point(8,-10))
                p.addLine(to:point(-16,24))
                p.addQuadCurve(to:point(22,-25),control:point(26,31))
            default:
                p.move(to:point(0,-31))
                p.addCurve(to:point(0,29),control1:point(-3,-13),control2:point(-45,20))
                p.addCurve(to:point(0,-31),control1:point(45,20),control2:point(3,-13))
            }
            g.translateBy(x:0,y:2.6)
            g.stroke(p,with:.color(dark),lineWidth:3)
            g.translateBy(x:0,y:-2.6)
            g.fill(p,with:metal([brass,light,gold,brass,light],f.glint*36))
            if design == 0 && !back {
                g.stroke(circle(11),with:.color(brown),lineWidth:2.5)
            }
        }.aspectRatio(1,contentMode:.fit)
    }
}

struct Velvet: View {
    var body: some View {
        velvet.overlay {
            Canvas { g,s in
                let span = s.width + s.height*0.42
                for (x,w) in [(0.04,0.21),(0.3,0.35),(0.69,0.23),(0.95,0.18)] {
                    let a = CGPoint(x:x*span,y:0)
                    let b = CGPoint(x:(x+w)*span,y:w*span*0.42)
                    g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[.clear,.blue.opacity(0.055),.black.opacity(0.16),.clear]),startPoint:a,endPoint:b))
                }
            }
        }
    }
}
