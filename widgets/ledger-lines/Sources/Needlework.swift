import SwiftUI

extension Color {
    init(thread hex: Int) {
        self.init(red:Double(hex >> 16)/255, green:Double((hex >> 8)&255)/255, blue:Double(hex&255)/255)
    }
    static let pine = Color(thread:0x143e37)
    static let cream = Color(thread:0xfff3d7)
    static let honey = Color(thread:0xffcf72)
    static let cocoa = Color(thread:0x442d27)
    static let dew = Color(thread:0xb8d8bc)
}

extension GraphicsContext {
    func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: Color) {
        fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(color))
    }
    func thread(_ p: Path, _ color: Color, _ width: CGFloat, _ dash: [CGFloat] = []) {
        stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round,dash:dash))
    }
    func line(_ a: CGPoint,_ b: CGPoint,_ color: Color,_ width: CGFloat, _ dash: [CGFloat] = []) {
        var p = Path()
        p.move(to:a)
        p.addLine(to:b)
        thread(p,color,width,dash)
    }
    func petal(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ angle: Double,_ color: Color) {
        var g = self
        g.translateBy(x:x,y:y)
        g.rotate(by:.degrees(angle))
        g.oval(0,0,w,h,color)
    }
    // A scalloped wool silhouette built of quadratic lobes with an inset running stitch.
    func fleece(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ lobes: Int, tiny: Bool) {
        func shell(_ inset: CGFloat) -> Path {
            func point(_ i: Double,_ bump: CGFloat) -> CGPoint {
                let a = (i/Double(lobes))*2*Double.pi
                return CGPoint(x:x+CGFloat(cos(a))*(w/2+bump-inset),y:y+CGFloat(sin(a))*(h/2+bump-inset))
            }
            var p = Path()
            p.move(to:point(0,0))
            for j in 1...lobes {
                p.addQuadCurve(to:point(Double(j),0),control:point(Double(j)-0.5,w*0.117))
            }
            p.closeSubpath()
            return p
        }
        let p = shell(0)
        thread(p,Color(thread:0x725139),tiny ? 3 : 2.1)
        fill(p,with:.linearGradient(Gradient(colors:[.white,Color(thread:0xfff6df),Color(thread:0xecd3a9)]),
                                    startPoint:CGPoint(x:x,y:y-h*0.25),endPoint:CGPoint(x:x,y:y+h*0.6)))
        if !tiny { thread(shell(w*0.049),Color(thread:0xc99c72),1.35,[3,3.6]) }
    }
    func lamb(at center: CGPoint, size: CGFloat, flip: Bool = false, joy: Bool = false) {
        var g = self
        let tiny = size < 30
        let fur = Color(thread:0x382b2c)
        g.translateBy(x:center.x,y:center.y)
        g.scaleBy(x:(flip ? -1 : 1)*size/100,y:size/100)
        g.translateBy(x:-50,y:-51)
        for x:CGFloat in [33,44,68,79] {
            g.petal(x,78,8.4,19,x < 50 ? 9 : -8,fur)
        }
        g.oval(90,42,16,17,.cream)
        g.fleece(57,49,70,57,11,tiny:tiny)
        g.petal(12,43,20,12,-39,fur)
        g.petal(51,42,22,13,39,fur)
        g.petal(53,43,13,6,43,Color(thread:0xd28b78))
        g.oval(30,52,38,39,fur)
        g.fleece(30,33,33,16,7,tiny:true)
        for x: CGFloat in [22,38] {
            if joy {
                var p = Path()
                p.move(to:CGPoint(x:x-3,y:53))
                p.addQuadCurve(to:CGPoint(x:x+3,y:53),control:CGPoint(x:x,y:47))
                g.thread(p,.cream,2.4)
            } else {
                g.oval(x,51,tiny ? 6 : 4.8,tiny ? 7 : 5.8,.white)
            }
            g.oval(x + (x < 30 ? -3 : 3),58,6.4,3.8,Color(thread:0xff9e88))
        }
        var smile = Path()
        smile.move(to:CGPoint(x:26,y:60))
        smile.addQuadCurve(to:CGPoint(x:34,y:60),control:CGPoint(x:30,y:65))
        g.thread(smile,.cream,1.9)
        if !tiny {
            for (x,y) in [(62,40),(76,51),(58,60)] {
                var curl = Path()
                curl.addArc(center:CGPoint(x:x,y:y),radius:3.4,startAngle:.degrees(10),endAngle:.degrees(175),clockwise:false)
                g.thread(curl,Color(thread:0xdcbf98),1.8)
            }
        }
    }
    func flower(_ center: CGPoint, _ r: CGFloat, _ color: Color) {
        var g = self
        g.translateBy(x:center.x,y:center.y)
        for _ in 0..<6 {
            g.oval(0,-r*0.62,r*0.48,r*0.92,color)
            g.rotate(by:.degrees(60))
        }
        g.oval(0,0,r*0.76,r*0.76,Color(thread:0xc27830))
        g.oval(0,-r*0.05,r*0.59,r*0.59,.honey)
    }
    func sprig(_ c: CGPoint, _ r: CGFloat) {
        var g = self
        g.translateBy(x:c.x,y:c.y)
        g.scaleBy(x:r/10,y:r/10)
        g.petal(-4,2,4,11,-46,Color(thread:0x4c8355))
        g.petal(4,1,4.8,14,38,Color(thread:0x4b8252))
        g.petal(-1,-3,3.2,10,-12,Color(thread:0x619854))
        g.petal(4,0,1.4,9,38,Color(thread:0xa4c77b))
    }
}

struct Wool: View {
    var body: some View {
        Canvas { g, size in
            var rng = FlockRandom(seed:431)
            for i in 0...3 {
                var p = Path()
                for _ in 0..<Int(size.width*size.height/23) {
                    let x = CGFloat(rng.next(Int(size.width)+1)), y = CGFloat(rng.next(Int(size.height)+1))
                    p.move(to:CGPoint(x:x,y:y))
                    p.addLine(to:CGPoint(x:x+CGFloat(rng.next(5)-2)*0.65,y:y+CGFloat(rng.next(4)-1)*0.6))
                }
                g.thread(p,(i<2 ? Color.white : Color.black).opacity(i%2 == 0 ? 0.09 : 0.055),0.85)
            }
        }.clipped().allowsHitTesting(false)
    }
}

struct Sheep: View {
    var joy = false
    var body: some View {
        Canvas { g,s in
            g.lamb(at:CGPoint(x:s.width/2,y:s.height/2),size:min(s.width,s.height*1.23),joy:joy)
        }
    }
}

extension Font {
    static func sewn(_ size:CGFloat, _ weight:Weight = .bold) -> Font {
        .system(size:size,weight:weight,design:.rounded)
    }
}
