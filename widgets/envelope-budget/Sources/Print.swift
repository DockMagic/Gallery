import SwiftUI

extension Color {
    init(ink n: Int) {
        self.init(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
    }
}
let forest = Color(ink:0x173f35)
let blackTea = Color(ink:0x34271c)
let sepia = Color(ink:0x755435)
let rust = Color(ink:0x9f3924)
let cream = Color(ink:0xfff6df)
let inks = [forest,rust,Color(ink:0x254868),Color(ink:0x63364b)]
func press(_ size: CGFloat, _ weight:Font.Weight = .bold) -> Font {
    .system(size:size,weight:weight,design:.serif)
}
func type(_ size: CGFloat, _ weight:Font.Weight = .semibold) -> Font {
    .system(size:size,weight:weight,design:.monospaced)
}

struct Paper: View {
    var kraft = false
    var body: some View {
        LinearGradient(colors:kraft ? [Color(ink:0xf1cc90),Color(ink:0xdba860)] : [Color(ink:0xfff8e7), Color(ink:0xf1e3c7)],startPoint:.topLeading,endPoint:.bottomTrailing)
            .overlay {
                Canvas { ctx, sz in
                    var seed: UInt64 = 934
                    func random() -> CGFloat {
                        seed = seed &* 6364136223846793005 &+ 1442695040888963407
                        return CGFloat((seed >> 37) & 65535)/65536
                    }
                    for i in 0..<3 {
                        var flecks = Path()
                        for _ in 0..<Int(min(8000,sz.width*sz.height/9)) {
                            let x = sz.width * random(), y = sz.height * random()
                            flecks.move(to:.init(x:x,y:y))
                            flecks.addLine(to:.init(x:x+random()*1.6,y:y+random()-0.5))
                        }
                        ctx.stroke(flecks,with:.color(i == 0 ? .white.opacity(0.19) : sepia.opacity(kraft ? 0.10 : 0.058)),lineWidth:0.65)
                    }
                }.allowsHitTesting(false)
            }
    }
}

// A fictional currency plate. All of the engraving stays in its own central oval.
struct Vignette: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x:size.width/120,y:size.height/90)
            func point(_ x:Double,_ y:Double) -> CGPoint { CGPoint(x:x,y:y) }
            func line(_ pts:[CGPoint],_ color:Color,_ w:CGFloat = 0.8) {
                var p = Path()
                p.addLines(pts)
                ctx.stroke(p,with:.color(color),lineWidth:w)
            }
            func fill(_ pts:[CGPoint],_ color:Color) {
                var p = Path()
                p.addLines(pts)
                p.closeSubpath()
                ctx.fill(p,with:.color(color))
            }
            let mint = Color(ink:0xc2d7ac)
            for j in 0..<3 {
                var p = Path()
                for k in 0...720 {
                    let t = Double(k)*Double.pi/360
                    let r = 1.0 + 0.05*cos(38*t+Double(j)*1.8)
                    let a = point(60+55*r*cos(t),45+40.5*r*sin(t))
                    if k == 0 { p.move(to:a) } else { p.addLine(to:a) }
                }
                ctx.stroke(p,with:.color(forest),lineWidth:0.65)
            }
            let oval = Path(ellipseIn:CGRect(x:10,y:8,width:100,height:74))
            ctx.stroke(oval,with:.color(forest),lineWidth:3.4)
            ctx.clip(to:oval)
            ctx.fill(oval,with:.color(Color(ink:0xf5efd0)))
            for i in 0..<84 {
                let a = Double(i)*Double.pi/42
                line([point(66+13*cos(a),35+13*sin(a)),point(66+66*cos(a),35+66*sin(a))],forest.opacity(0.64),0.6)
            }
            ctx.fill(Path(ellipseIn:CGRect(x:55,y:24,width:22,height:22)),with:.color(Color(ink:0xc76837)))
            let ridge = [point(4,48),point(26,40),point(35,42),point(48,23),point(57,33),point(64,41),point(82,28),point(98,41),point(112,34),point(115,64),point(4,64)]
            fill(ridge,mint)
            line(ridge,forest,1.4)
            for (x,y) in [(48.0,23.0),(82.0,28.0)] {
                fill([point(x,y),point(x+25,y+26),point(x+9,y+20),point(x+4,y+13),point(x+1,y+15)],forest)
                for k in 0...12 {
                    let d = Double(k)*1.1
                    line([point(x-d,y+d*1.55+2),point(x-d-4,y+d*1.55+10)],forest)
                }
            }
            fill([point(5,43),point(55,56),point(78,49),point(95,51),point(112,44),point(112,62),point(5,62)],forest)
            for x in stride(from:13.0,through:108.0,by:4) {
                let h = 3 + (1+sin(x*3))*4 + abs(x-60)*0.36
                fill([point(x-4,59),point(x,59-h),point(x+4,59)],forest)
            }
            for i in 0..<10 {
                let y = 63.0+Double(i)*2
                line([point(10,y),point(60+sin(y)*10,y)],forest,1.3)
                line([point(76+sin(2*y)*12,y),point(110,y)],forest,1.2)
            }
        }
    }
}

struct Banknote: View {
    var large = false
    func drawFrame(ctx:inout GraphicsContext,s:CGSize) {
        let w = s.width, h = s.height
        let rect = CGRect(origin:.zero,size:s)
        for (d,width) in [(2.5,1.0),(5.0,0.6),(8.0,1.6)] {
            ctx.stroke(Path(roundedRect:rect.insetBy(dx:d,dy:d),cornerRadius:d),with:.color(forest),lineWidth:width)
        }
        for side in [false,true] {
            for k in 0..<3 {
                var wave = Path()
                for i in 0...max(0,Int(w-16)) {
                    let angle = Double(i)*0.53 + Double(k)*2.0
                    let v = CGFloat(5.3 + 2.2*sin(angle))
                    let p = CGPoint(x:8+CGFloat(i),y:side ? h-v : v)
                    if i == 0 { wave.move(to:p) } else { wave.addLine(to:p) }
                }
                ctx.stroke(wave,with:.color(forest),lineWidth:0.5)
            }
        }
        for x:CGFloat in [10.0,w-10] {
            for y:CGFloat in [10.0,h-10] {
                for r:CGFloat in [7.0,5,3] {
                    let p = Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
                    ctx.fill(p,with:.color(r == 5 ? cream : forest))
                }
            }
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack {
                Color(ink:0xbfd4ab)
                Canvas { ctx,s in drawFrame(ctx:&ctx,s:s) }
                Vignette().frame(width:h*1.22,height:h*0.93)
                if !large {
                    HStack {
                        ForEach(0..<2) { i in
                            if i == 1 { Spacer() }
                            Text("1").font(press(h*0.42,.black)).foregroundStyle(forest)
                        }
                    }.padding(.horizontal, w*0.12)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:4))
    }
}

struct Stamp: View {
    let label:String
    var ink:Color = rust
    var size:CGFloat = 12
    var body: some View {
        ViewThatFits(in:.horizontal) {
            Text(label.uppercased()).font(type(size,.heavy)).tracking(0.7).fixedSize()
            Text(label.uppercased()).font(.system(size:11,weight:.black)).fontWidth(.condensed).fixedSize()
            Text(label.uppercased()).font(.system(size:10,weight:.bold)).fontWidth(.compressed)
                .multilineTextAlignment(.center).lineLimit(2).fixedSize(horizontal:false,vertical:true)
        }
            .padding(.horizontal,8).padding(.vertical,4)
            .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(ink,lineWidth:1.6))
            .overlay(RoundedRectangle(cornerRadius:2).inset(by:3).strokeBorder(ink.opacity(0.65),lineWidth:0.5))
            .foregroundStyle(ink).rotationEffect(.degrees(-3))
    }
}

// The two back folds end above the printed face.
struct Sleeve: View {
    let lip: CGFloat
    var body: some View {
        Paper(kraft:true)
            .overlay {
                Canvas { ctx,sz in
                    let w = sz.width
                    var p = Path()
                    p.addLines([.zero,CGPoint(x:w*0.46,y:lip-1),CGPoint(x:w*0.54,y:lip-1),CGPoint(x:w,y:0)])
                    ctx.fill(p,with:.color(Color(ink:0xae713c)))
                    ctx.stroke(p,with:.color(cream.opacity(0.86)),lineWidth:1)
                    for x in [0.0,w] {
                        var fold = Path()
                        fold.addLines([CGPoint(x:x,y:lip+4), CGPoint(x:x == 0 ? w*0.24:w*0.76,y:lip*0.52)])
                        ctx.stroke(fold,with:.color(sepia.opacity(0.48)),lineWidth:0.8)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius:5))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(sepia.opacity(0.55),lineWidth:0.8))
    }
}

struct CashArt: View {
    let funded: Bool
    var flying = false
    var lift = false
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height, top = h*0.16
            ZStack(alignment:.top) {
                RoundedRectangle(cornerRadius:6).fill(Color(ink:0x996133)).padding(.top,top-3)
                if funded {
                    ForEach(0..<2) { i in
                        Banknote().frame(width:w*0.85,height:w*0.40)
                            .shadow(color:blackTea.opacity(0.34),radius:1,y:1)
                            .rotationEffect(.degrees(flying ? (i == 0 ? -14:9) : (i == 0 ? -5:4)))
                            .offset(x:flying ? w * (i == 0 ? -0.28:0.32) : 0,
                                    y:flying ? -h*0.47 : (lift ? -4:4))
                            .animation(.easeOut(duration:0.66).delay(Double(i)*0.10),value:flying)
                            .opacity(flying ? 0:1)
                            .animation(.easeIn(duration:0.32).delay(0.36+Double(i)*0.10),value:flying)
                    }
                }
                Sleeve(lip: h*0.103).padding(.top,top)
            }
        }
        .shadow(color:blackTea.opacity(0.2),radius:2,y:2)
    }
}
