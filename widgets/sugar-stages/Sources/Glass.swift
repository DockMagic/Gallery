import SwiftUI

func pigment(_ hex:Int) -> Color {
    Color(red:Double(hex>>16)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255)
}
let cream = pigment(0xffefd3), peach = pigment(0xffbc80), water = pigment(0xa1e2e1)
let enamel = LinearGradient(colors:[pigment(0x164750),pigment(0x082732),pigment(0x091e29)],startPoint:.topLeading,endPoint:.bottomTrailing)
let copper = [0x7c341d,0xe89558,0xffdb9e,0xd17a43,0x893c28,0xffb879]
let syrup = [0xba490a,0xff9e0b,0xffed7d,0xffb21d,0xe26b07]

struct Experiment: View {
    let r:Recipe
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { geo in
            let scale = min(geo.size.width/150,geo.size.height/180)
            let tiny = scale < 0.25
            ZStack {
                Canvas { g,size in
                    g.translateBy(x:(size.width-150*scale)/2,y:(size.height-180*scale)/2)
                    g.scaleBy(x:scale,y:scale)
                    func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->Path {
                        Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h))
                    }
                    func bar(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat)->Path {
                        Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:radius)
                    }
                    func metal(_ path:Path,_ colors:[Int]) {
                        let b = path.boundingRect
                        g.fill(path,with:.linearGradient(Gradient(colors:colors.map(pigment)),startPoint:CGPoint(x:b.minX,y:0),endPoint:CGPoint(x:b.maxX,y:0)))
                    }
                    func line(_ x:CGFloat,_ y:CGFloat,_ x2:CGFloat,_ y2:CGFloat,_ color:Color,_ width:CGFloat) {
                        var p = Path()
                        p.move(to:CGPoint(x:x,y:y)); p.addLine(to:CGPoint(x:x2,y:y2))
                        g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
                    }
                    g.fill(oval(6,155,140,20),with:.color(.black.opacity(0.35)))
                    metal(bar(19,4,19,30,10),copper)
                    g.fill(oval(24,9,9,11),with:.color(pigment(0x122932)))
                    metal(bar(8,19,41,150,14),copper)
                    metal(bar(13,25,31,139,10),[0xffcd86,0xfff6d8,0xffe1ad])
                    g.fill(bar(23,32,11,121,6),with:.color(pigment(0x6f4534)))
                    g.fill(bar(25,33,7,115,4),with:.color(.white.opacity(0.75)))
                    if !tiny {
                        for i in 0...24 {
                            let y = CGFloat(38+i*4)
                            line(i%4==0 ? 15:18,y,21,y,.black.opacity(0.75),1.6)
                            line(36,y,i%4==0 ? 42:39,y,.black.opacity(0.75),1.6)
                        }
                    }
                    metal(bar(44,58,15,54,7),copper)
                    metal(bar(40,55,24,16,6),copper)
                    g.fill(oval(48,59,8,8),with:.color(cream))
                    let glass = Path { p in
                        p.move(to:CGPoint(x:57,y:66))
                        p.addLine(to:CGPoint(x:65,y:159))
                        p.addCurve(to:CGPoint(x:136,y:159),control1:CGPoint(x:66,y:174),control2:CGPoint(x:135,y:174))
                        p.addLine(to:CGPoint(x:144,y:66))
                        p.closeSubpath()
                    }
                    metal(glass,[0x7ac1cd,0x327486,0x153745,0x286075,0xade4e6])
                    g.fill(oval(66,147,69,19),with:.color(water))
                    metal(Path { p in
                        p.move(to:CGPoint(x:61,y:88)); p.addLine(to:CGPoint(x:68,y:155))
                        p.addQuadCurve(to:CGPoint(x:133,y:155),control:CGPoint(x:100,y:171))
                        p.addLine(to:CGPoint(x:140,y:88));p.closeSubpath()
                    },[0x54c9de,0x148da9,0x096489,0x168aae,0x60c5ce])
                    g.fill(oval(61,78,79,20),with:.color(pigment(0x61d8e4)))
                    g.stroke(oval(62,79,77,18),with:.color(water),lineWidth:2)
                    g.fill(oval(57,56,87,21),with:.color(pigment(0x214552)))
                    g.stroke(oval(57,56,87,21),with:.color(water),lineWidth:4)
                    g.stroke(glass.trimmedPath(from:0,to:0.75),with:.color(water.opacity(0.78)),lineWidth:3)
                    metal(bar(47,54,23,13,6),copper)
                    metal(bar(57,56,12,27,6),copper)
                    g.fill(oval(49,57,7,7),with:.color(cream))
                    line(65,86,71,144,.white.opacity(0.72),4)
                    line(137,80,134,121,.white.opacity(0.6),2)
                    for (x,y) in [(79,101),(122,144),(83,148),(127,105)] {
                        g.stroke(oval(CGFloat(x),CGFloat(y),4,4),with:.color(water),lineWidth:1.5)
                    }
                }
                let level = CGFloat((r.reading ?? 106)-106)*2
                Capsule().fill(pigment(0xec3722))
                    .frame(width:(tiny ? 15:8)*scale,height:(16+level)*scale)
                    .offset(x:-46.5*scale,y:(52-level/2)*scale)
                    .animation(reduce ? nil:.easeOut(duration:0.16),value:level)
                Circle().fill(RadialGradient(colors:[cream,.red,pigment(0x8b1609)],center:.init(x:0.32,y:0.26),startRadius:0,endRadius:16*scale))
                    .frame(width:23*scale,height:23*scale).offset(x:-46.5*scale,y:60*scale)
                if let shape = r.shape {
                    DropSequence(stage:shape,tiny:tiny,play:!reduce && generation > 0)
                        .id(generation)
                        .frame(width:86*scale,height:180*scale)
                        .offset(x:25*scale)
                }
            }.onChange(of:r.shape) { _, stage in
                generation &+= 1
            }
        }.accessibilityHidden(true)
    }
    @State private var generation = 0
}

private struct DropSequence:View {
    let stage:Stage
    let tiny:Bool
    let play:Bool
    @State private var progress:CGFloat = 0
    var body:some View {
        Candy(stage:stage,tiny:tiny,phase:play ? progress:1)
            .onAppear {
                if play { withAnimation(.linear(duration:0.74)) { progress = 1 } }
            }
    }
}

struct Pour {
    let phase:CGFloat
    func segment(_ start:CGFloat,_ end:CGFloat)->CGFloat {
        min(1,max(0,(phase-start)/(end-start)))
    }
    var fall:CGFloat { let t = segment(0,0.35); return 22+66*t*t }
    var ripple:CGFloat { segment(0.35,0.7) }
    var sink:CGFloat { let t = segment(0.35,0.78); return t*(2-t) }
    var set:CGFloat { let t = segment(0.68,1); return t*t*(3-2*t) }
}

struct Candy:View, Animatable {
    let stage:Stage
    let tiny:Bool
    var phase:CGFloat
    var animatableData:CGFloat {
        get { phase }
        set { phase = newValue }
    }
    var body:some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/86,y:s.height/180)
            g.translateBy(x:43,y:0)
            let motion = Pour(phase:phase)
            let wave = motion.ripple
            let depth = motion.sink
            let finish = motion.set
            func ellipse(_ x:CGFloat,_ y:CGFloat,_ rx:CGFloat,_ ry:CGFloat)->Path {
                Path(ellipseIn:CGRect(x:x-rx,y:y-ry,width:2*rx,height:2*ry))
            }
            func amber(_ path:Path) {
                let b = path.boundingRect
                let focus = CGPoint(x:b.minX+b.width*0.36,y:b.minY+b.height*0.28)
                g.fill(path,with:.radialGradient(Gradient(colors:[pigment(0xfff08a),pigment(0xffbe1a),pigment(0xf67905),pigment(0x922804)]),center:focus,startRadius:0,endRadius:max(b.width*0.56,b.height*0.76)))
                g.stroke(path,with:.color(peach),lineWidth:1.3)
                g.fill(ellipse(focus.x,focus.y,b.width*0.115,b.height*0.08),with:.color(cream))
            }
            if wave > 0 && wave < 1 {
                let radius = 9+28*wave
                g.stroke(ellipse(0,88,radius,radius*0.24),with:.color(.white.opacity(1-wave)),lineWidth:tiny ? 6:3)
                for sign:CGFloat in [-1,1] {
                    let lift = 4*wave*(1-wave)
                    g.fill(ellipse(sign*radius,88-22*lift,3*lift,5*lift),with:.color(water))
                }
            }
            if depth < 0.48 {
                let y = motion.fall+36*depth
                let tail = 10+10*(1-min(1,depth/0.48))
                var p = Path()
                p.move(to:.init(x:0,y:y-tail))
                p.addCurve(to:.init(x:0,y:y+10),control1:.init(x:-1,y:y-8),control2:.init(x:-22,y:y+9))
                p.addCurve(to:.init(x:0,y:y-tail),control1:.init(x:22,y:y+9),control2:.init(x:1,y:y-8))
                amber(p)
                return
            }
            let spread = (depth-0.48)/0.52
            let gold = GraphicsContext.Shading.linearGradient(Gradient(colors:syrup.map(pigment)),startPoint:.init(x:-24,y:148),endPoint:.init(x:25,y:109))
            switch stage {
            case .thread,.bend:
                for i in -1...1 {
                    let x = CGFloat(i)*15*spread
                    var p = Path()
                    p.move(to:.init(x:x,y:105))
                    if stage == .bend {
                        let bow = spread*(42-14*finish)
                        p.addQuadCurve(to:.init(x:x-8*spread,y:112+38*spread),control:.init(x:x+bow,y:107+22*spread))
                    } else {
                        let curl = 23*spread
                        p.addCurve(to:.init(x:x,y:111+41*spread),control1:.init(x:x+curl,y:108+11*spread),control2:.init(x:x-curl,y:109+27*spread))
                    }
                    let width:CGFloat = stage == .bend ? 8:(tiny ? 7:4)
                    g.stroke(p,with:gold,style:StrokeStyle(lineWidth:width,lineCap:.round))
                }
            case .snap:
                if finish < 0.2 { amber(ellipse(0,105+20*spread,9,10)) }
                let burst = 1-(1-finish)*(1-finish)
                for triangle in [[(-27,108),(-10,119),(-11,152)],[(-10,102),(10,99),(2,133)],[(27,109),(18,151),(0,144)]] {
                    var p = Path()
                    p.addLines(triangle.map { CGPoint(x:CGFloat($0.0)*burst,y:125+CGFloat($0.1-125)*burst) })
                    p.closeSubpath()
                    g.fill(p,with:gold)
                    g.stroke(p,with:.color(cream),lineWidth:2)
                }
            case .soft,.firm,.hard:
                let radius = 10+13*spread
                let base = 115+43*spread
                if stage == .soft {
                    var p = Path()
                    let w = radius+6*finish
                    let h = radius*(2-1.1*finish)
                    p.move(to:.init(x:-w,y:base-h*0.22))
                    p.addCurve(to:.init(x:w,y:base-h*0.2),control1:.init(x:-w*0.72,y:base-h*1.36),control2:.init(x:w*0.5,y:base-h*1.15))
                    p.addCurve(to:.init(x:-w,y:base-h*0.22),control1:.init(x:w,y:base+3),control2:.init(x:-w,y:base+2))
                    amber(p)
                } else {
                    let squash = stage == .firm ? 5*finish:0
                    amber(ellipse(0,base-radius+squash,radius+squash*0.72,radius-squash))
                    if stage == .hard {
                        g.stroke(ellipse(0,base-radius,radius-3,radius-3).trimmedPath(from:0.02,to:0.22),with:.color(cream.opacity(0.8)),lineWidth:2)
                    }
                }
            }
        }
    }
}
