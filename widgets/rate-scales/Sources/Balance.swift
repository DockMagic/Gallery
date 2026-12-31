import SwiftUI

let cream = Color(red:1,green:0.94,blue:0.79)
let brass = Color(red:0.94,green:0.74,blue:0.4)
let ink = Color(red:0.20,green:0.095,blue:0.05)
let patina = Color(red:0.08,green:0.33,blue:0.29)
struct Walnut: View {
    func draw(_ g: GraphicsContext,_ s: CGSize) {
        let box = Path(CGRect(origin:.zero,size:s))
        let glow = Gradient(colors:[Color(red:0.35,green:0.175,blue:0.095),ink,Color(red:0.11,green:0.047,blue:0.03)])
        g.fill(box,with:.radialGradient(glow,center:CGPoint(x:s.width/2,y:s.height*0.33),startRadius:0,endRadius:s.height*0.78))
        for i in 0...Int(s.width/3) {
            var p = Path()
            for j in 0...24 {
                let wave: Double = sin(Double(j)*0.4+Double(i)*0.13)
                let x: Double = Double(i*3)+wave*3
                let pt = CGPoint(x:x,y:CGFloat(j)*s.height/24)
                if j == 0 { p.move(to:pt) } else { p.addLine(to:pt) }
            }
            let grain: Color = i%3 == 0 ? brass.opacity(0.055) : .black.opacity(0.09)
            g.stroke(p,with:.color(grain),lineWidth:1+sin(Double(i)))
        }
    }
    var body: some View {
        Canvas { g,s in draw(g,s) }
    }
}

struct Balance: View, Animatable {
    var left, right, phase: Double
    var small = false
    var animatableData: AnimatablePair<Double,AnimatablePair<Double,Double>> {
        get { .init(phase,.init(left,right)) }
        set { phase = newValue.first; left = newValue.second.first; right = newValue.second.second }
    }
    static func tilt(_ a: Double,_ b: Double,_ t: Double) -> Double {
        let x = t - floor(t)
        return 12*tanh(3*log((b+0.001)/(a+0.001))) + 12*sin(x*5 * .pi)*exp(-4*x)*(1-x)
    }
    var body: some View {
        Canvas { g,s in
            let w = small ? 280.0 : 360.0
            let k = min(s.width/w,s.height/168)
            g.translateBy(x:s.width/2,y:(s.height-168*k)/2)
            g.scaleBy(x:k,y:k)
            let dark = Color(red:0.56,green:0.30,blue:0.09)
            let gold = Gradient(colors:[dark,brass,cream,brass,dark])
            func metal(_ p:Path,vertical:Bool = false) {
                let r = p.boundingRect
                let a = CGPoint(x:r.minX,y:r.minY)
                let b = CGPoint(x:vertical ? r.minX:r.maxX,y:vertical ? r.maxY:r.minY)
                g.fill(p,with:.linearGradient(gold,startPoint:a,endPoint:b))
                g.stroke(p,with:.color(brass),lineWidth:small ? 3 : 0.7)
            }
            func bar(_ x:Double,_ y:Double,_ width:Double,_ h:Double) {
                metal(Path(roundedRect:CGRect(x:x-width/2,y:y,width:width,height:h),cornerRadius:min(h/2,4)))
            }
            func knob(_ x:Double,_ y:Double,_ r:Double) {
                metal(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2)))
            }
            func line(_ x:Double,_ y:Double,_ u:Double,_ v:Double,_ width:Double,_ color:Color) {
                var p = Path()
                p.move(to:.init(x:x,y:y)); p.addLine(to:.init(x:u,y:v))
                g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
            }
            bar(0,14,small ? 16:10,135)
            knob(0,13,7)
            bar(0,128,21,20)
            bar(0,144,48,9)
            bar(0,153,74,8)
            if !small {
                for y in [56.0,61,119,124,137] { bar(0,y,24,4) }
                for i in -5...5 {
                    let a = Double(i)*0.15
                    line(36*sin(a),36-30*cos(a),41*sin(a),36-35*cos(a),1.6,brass)
                }
            }
            let dy = Self.tilt(left,right,phase)
            let arm = small ? 88.0 : 106.0
            for sign in [-1.0,1.0] {
                let x = sign*arm, y = 36+sign*dy
                let pan = y+86
                line(0,36,x,y,small ? 15:8,dark)
                line(0,34,x,y-2,small ? 11:4,brass)
                if !small { line(0,33,x,y-3,1.2,cream) }
                for side in [-1.0,1.0] {
                    line(x,y,x+side*44,pan,small ? 7:1.8,brass)
                }
                knob(x,y,small ? 10:5)
                if !small {
                    let n = sign < 0 ? left:right
                    let peak = max(left,right)
                    let height = min(13,2.4*log1p(peak))
                    let count = n > 0 ? max(1,Int((height*n/peak).rounded())) : 0
                    for i in 0..<count {
                        let cx = x+sin(Double(i)*2)*1.25
                        let cy = pan-6-Double(i)*4
                        let rect = CGRect(x:cx-14,y:cy,width:28,height:6)
                        g.fill(Path(roundedRect:rect,cornerRadius:2),with:.linearGradient(gold,startPoint:.init(x:cx-14,y:cy),endPoint:.init(x:cx+14,y:cy)))
                        line(cx-12,cy,cx+12,cy,1,cream)
                        line(cx-12,cy+5,cx+12,cy+5,1,dark)
                    }
                }
                var bowl = Path()
                bowl.move(to:.init(x:x-46,y:pan))
                bowl.addCurve(to:.init(x:x+46,y:pan),control1:.init(x:x-36,y:pan+26),control2:.init(x:x+36,y:pan+26))
                bowl.closeSubpath()
                metal(bowl,vertical:true)
                line(x-46,pan,x+46,pan,small ? 9:4,brass)
            }
            knob(0,36,small ? 17:12)
            g.fill(Path(ellipseIn:CGRect(x:-7,y:29,width:14,height:14)),with:.color(patina))
            knob(0,36,3)
        }
    }
}

struct Weigh: View {
    var amount: Double
    var rate: Double
    var pair: String
    var small = false
    @State private var phase = 0.0
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        Balance(left:amount,right:amount*rate,phase:phase,small:small)
            .animation(reduced ? nil : .easeOut(duration:0.32),value:[amount,rate])
            .onChange(of:"\(pair)-\(amount)-\(rate)") { _,_ in
                if !reduced { withAnimation(.linear(duration:1.15)) { phase += 1 } }
            }
    }
}
