import SwiftUI
import DockMagicKit

private struct Brush {
    var seed: UInt64 = 87
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40)/16777216
    }
}
func poly(_ xy:[CGFloat]) -> Path {
    var p = Path()
    for i in stride(from:0,to:xy.count,by:2) {
        let point = CGPoint(x:xy[i],y:xy[i+1])
        if i == 0 {p.move(to:point)} else {p.addLine(to:point)}
    }
    p.closeSubpath()
    return p
}
struct WindowScene: View {
    var body: some View {
        Canvas { g,s in
            var b = Brush()
            g.scaleBy(x:s.width/440,y:s.height/200)
            func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Int) {
                g.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(Color(color)))
            }
            g.fill(Path(CGRect(x:0,y:0,width:440,height:200)),with:.linearGradient(Gradient(colors:[Color(0x86bdbe),Color(0xffe7ab),Color(0xffba76)]),startPoint:.zero,endPoint:CGPoint(x:42,y:166)))
            g.fill(Path(ellipseIn:CGRect(x:335,y:18,width:55,height:55)),with:.color(Color(0xfff7c7)))
            for i in 0..<290 {
                let x = b.next()*490-30
                let y = 118+30*sin(x/54)+b.next()*42
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:24+b.next()*45,height:b.next()*30+10)),with:.color(Color(i%2==0 ? 0x748c77:0xc0b669).opacity(0.34)))
            }
            for x:CGFloat in [0,141,286,426] {
                rect(x,0,14,170,0xd89660)
                rect(x+4,0,10,166,0xffdb99)
                rect(x+11,0,3,166,0xfff2bd)
            }
            rect(0,149,440,19,0xffd795)
            rect(0,151,440,5,0xffedb3)
            rect(0,165,440,35,0xffc57b)
            rect(0,191,440,9,0xbc6846)
            rect(0,189,440,3,0xffedb0)
            for _ in 0..<(s.width>160 ? 4800:100) {
                let x = b.next()*440, y = b.next()*200
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:b.next()*(y>165 ? 35:9),height:b.next()*2.6)),with:.color((b.next()>0.5 ? Color.white:Color(0x733923)).opacity(0.08)))
            }
        }
    }
}
struct SunShade: View {
    let c: PopupContext
    var body: some View {
        DMAnimation(c,fps:2) { time in
            Canvas { g,s in
                let d = 34*sin(Double(time)*0.069)
                for x in [-95.0,47,192,332,475] {
                    g.fill(poly([x+d,0,x+d+32,0,x+d-64,s.height,x+d-97,s.height]),with:.color(Color(0x674357).opacity(0.14)))
                }
            }
        }.clipped()
    }
}

struct Portrait: View, Animatable {
    var kind: Int
    var droop: CGFloat
    var animatableData: CGFloat {
        get { droop }
        set { droop = newValue }
    }
    var body: some View {
        Canvas { g,s in
            var b = Brush()
            let k = min(s.width/130,s.height/170)
            g.translateBy(x:s.width/2,y:s.height-170*k)
            g.scaleBy(x:k,y:k)
            func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(color))
            }
            oval(-6,163,108,12,Color(0x85433d).opacity(0.44))
            oval(0,119,77,15,Color(0xffac6a))
            oval(0,119,69,10,Color(0x65372a))
            let greens = [0x114f43,0x27765a,0x69a251,0x3c895b,0x94b84e]
            if kind >= 0 {
                for i in 0..<(kind == 1 ? 11:9) {
                    let side:CGFloat = i%2==0 ? -1:1
                    let row = CGFloat(i/2)
                    let spike = kind == 1
                    let round = kind == 0
                    let fern = kind == 3
                    let x = side*(i==0 ? 3:14+row*4+b.next()*5)
                    let y = (spike ? 120:(round ? 24:47)+row*(round ? 17:12)) + (spike ? 0:droop*(round ? 24:19))
                    if !spike {
                        var stem = Path()
                        stem.move(to:CGPoint(x:0,y:121))
                        stem.addQuadCurve(to:CGPoint(x:x,y:y),control:CGPoint(x:x*0.32,y:y-8-droop*16))
                        g.stroke(stem,with:.color(Color(0x456034)),lineWidth:2.6)
                    }
                    var l = g
                    l.translateBy(x:spike ? x*0.27:x,y:y)
                    let angle = spike ? row*0.193+droop*0.145 : 0.34+row*0.42+droop*0.89
                    l.rotate(by:.radians(Double(side*angle)))
                    let length:CGFloat = spike ? 101-row*14:round ? 34:fern ? 40:43
                    let w:CGFloat = spike ? 12:round ? 18:fern ? 9:15
                    var leaf = Path()
                    if round {
                        leaf.addEllipse(in:CGRect(x:-w,y:-length*0.57,width:w*2,height:length))
                    } else {
                        leaf.move(to:.zero)
                        for sign:CGFloat in [1,-1] {
                            let a:CGFloat = sign==1 ? 0.22:0.72
                            leaf.addCurve(to:CGPoint(x:0,y:sign==1 ? -length:0),control1:CGPoint(x:sign*w*1.4,y:-length*a),control2:CGPoint(x:sign*w,y:-length*(1-a)))
                        }
                    }
                    l.fill(leaf,with:.color(Color(greens[(i*3+kind)%5])))
                    l.clip(to:leaf)
                    l.fill(poly([0,18,-24,18,-24,-110,2,-110]),with:.color(Color(0x073d39).opacity(0.24)))
                    for j in 0..<(k>0.45 ? 48:1) {
                        let x = b.next()*w*2-w
                        let y = b.next()*length-length*(round ? 0.57:1)
                        l.fill(Path(ellipseIn:CGRect(x:x,y:y,width:2,height:7)),with:.color(Color(0xffea83).opacity(j%4==0 ? 0.2:0.07)))
                    }
                    l.fill(poly([-1,1,1,1,0,-length*0.84]),with:.color(Color(0xffeb92).opacity(0.7)))
                    if round { l.fill(Path(ellipseIn:CGRect(x:-2,y:-2,width:4,height:4)),with:.color(Color(0xf3d572))) }
                }
            }
            let pot = poly([-35,124,35,124,27,161,20,164,-20,164,-27,161])
            g.fill(pot,with:.color(Color(0xcd5731)))
            g.fill(poly([-35,124,-6,127,-13,164,-26,161]),with:.color(Color(0x9a3929)))
            g.fill(poly([15,126,34,126,26,160,10,163]),with:.color(Color(0xed8043)))
            g.fill(poly([-36,126,35,126,32,135,-33,139]),with:.color(Color(0x823022).opacity(0.65)))
            g.fill(poly([-39,119,-16,123,17,123,39,119,38,130,9,133,-20,132,-38,130]),with:.color(Color(0xe8733b)))
            g.fill(poly([4,123,39,119,38,123,14,125]),with:.color(Color(0xffba68)))
            for _ in 0..<(k>0.45 ? 230:0) {
                oval(b.next()*52-26,b.next()*36+125,1+b.next()*4,1,Color(0xffdf91).opacity(0.19))
            }
        }
    }
}
