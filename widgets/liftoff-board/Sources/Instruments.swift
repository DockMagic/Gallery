import SwiftUI
import DockMagicKit

extension Color {
    init(_ hex: Int) {
        self.init(red: Double(hex >> 16 & 255)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
    }
}
let ink = Color(0x142628), ivory = Color(0xfff1cd), amber = Color(0xffac42)
let signal = Color(0x8dffb0), vermilion = Color(0xf05a32)
let enamel = LinearGradient(colors:[Color(0x476468),Color(0x2a474b),Color(0x203638)], startPoint:.top,endPoint:.bottom)

struct Lamp: View {
    var color:Color
    var size:CGFloat = 8
    var body: some View {
        Circle().fill(RadialGradient(colors:[.white.opacity(0.9),color,color.opacity(0.55)],center:UnitPoint(x:0.4,y:0.3),startRadius:0,endRadius:size*0.68))
            .background(Circle().fill(.black)).shadow(color:color.opacity(0.55),radius:size*0.36)
            .overlay(Circle().strokeBorder(.black.opacity(0.5),lineWidth:0.7))
            .frame(width:size,height:size)
    }
}

struct Screw: View {
    var body: some View {
        Circle().fill(LinearGradient(colors:[Color(0xc3c4ae),Color(0x637173)],startPoint:.top,endPoint:.bottom))
            .overlay(Rectangle().fill(ink).frame(width:6,height:1.4).rotationEffect(.degrees(-32)))
            .frame(width:9,height:9).padding(1.5).background(ink,in:Circle())
            .shadow(color:.white.opacity(0.3),radius:0,y:1)
    }
}

struct PadScene: View {
    var phase:Double = 0
    var steam = false
    var lift:Double? = nil
    var body: some View {
        Canvas { g,s in
            let scale = min(s.width/82,s.height/108)
            guard scale > 0 else { return }
            let w = s.width/scale, h = s.height/scale
            g.scaleBy(x:scale,y:scale)
            g.translateBy(x:w/2-41,y:h/2-54)
            let sky = CGRect(x:41-w/2,y:54-h/2,width:w,height:h)
            g.fill(Path(sky),with:.linearGradient(Gradient(colors:[Color(0x071c2c),Color(0x0f5366),Color(0x5bb5b1),Color(0xffcf83)]),startPoint:.zero,endPoint:CGPoint(x:0,y:96)))
            func box(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ color:Color) {
                g.fill(Path(CGRect(x:x,y:y,width:width,height:height)),with:.color(color))
            }
            func dot(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ color:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.color(color))
            }
            func poly(_ p:[CGPoint],_ color:Color) {
                var path = Path()
                path.addLines(p)
                path.closeSubpath()
                g.fill(path,with:.color(color))
            }
            func stroke(_ x:CGFloat,_ y:CGFloat,_ x2:CGFloat,_ y2:CGFloat,_ color:Color,_ width:CGFloat=1) {
                var p = Path()
                p.move(to:CGPoint(x:x,y:y))
                p.addLine(to:CGPoint(x:x2,y:y2))
                g.stroke(p,with:.color(color),lineWidth:width)
            }
            for i in 0..<26 {
                let x = CGFloat((i*43+7)%109)-12, y = CGFloat((i*i*13+5)%56)
                dot(x,y,i%4 == 0 ? 0.95 : 0.58,ivory.opacity(0.85))
            }
            box(64,16,1,7,ivory)
            box(61,19,7,1,ivory)
            for i in 0..<4 {
                let y = CGFloat(69+i*5)
                box(i%2 == 0 ? sky.minX : 62,y,w*0.38,1.3,ivory.opacity(0.45))
            }
            let steel = Color(0x0e262d)
            box(sky.minX,90,w,h,Color(0x19414a))
            box(sky.minX,91,w,2,Color(0x569295))
            box(sky.minX,98,w,h,steel)
            for x in [0,5,10,67,74,80] {
                box(CGFloat(x),CGFloat(89-x%4),7,6,steel)
            }
            // Service gantry, lightning mast and beacon
            box(17,25,2,69,steel)
            box(26,25,2,69,steel)
            box(20,14,1.4,12,steel)
            dot(20.7,14,4,vermilion.opacity(0.23))
            dot(20.7,14,1.8,Color(0xff6038))
            for i in 0..<6 {
                let y = CGFloat(27+11*i)
                stroke(18,y,27,y+11,steel,1.6)
                stroke(27,y,18,y+11,steel,1.6)
                box(15,y-2,15,2,steel)
            }
            for y in [26,47,70] { box(23,CGFloat(y),20,3,steel) }
            box(10,92,55,6,steel)
            box(12,92,51,1.4,ivory.opacity(0.68))
            for i in 0..<5 { box(14+CGFloat(i)*10,95,5,2,amber) }
            let t = max(0,lift ?? 0)
            let rise = CGFloat(t*t*12)
            if lift != nil {
                for i in 0..<15 {
                    let a = CGFloat(i*23%9)+CGFloat(i%4)*2
                    let dx = CGFloat(i%2 == 0 ? -1 : 1)*CGFloat(i)*min(4,t*4)
                    dot(45+dx,94-a,min(14,t*24)*CGFloat(i%4+2)/5,ivory.opacity(max(0,0.84-t*0.21)))
                }
            }
            g.translateBy(x:0,y:-rise)
            if lift != nil {
                let flame = CGFloat(14+6*sin(t*23))+min(67,rise)
                poly([.init(x:38,y:88),.init(x:45,y:90+flame),.init(x:52,y:88)],vermilion)
                poly([.init(x:40,y:88),.init(x:45,y:89+flame*0.76),.init(x:50,y:88)],ivory)
            }
            box(38,84,14,7,steel)
            let white = Color(0xfff9e4)
            for side in [-1.0,1.0] {
                poly([.init(x:45+side*6,y:66),.init(x:45+side*14,y:82),.init(x:45+side*14,y:88),.init(x:45+side*6,y:84)],vermilion)
            }
            var hull = Path()
            hull.move(to:.init(x:37,y:85))
            hull.addLine(to:.init(x:37,y:30))
            hull.addQuadCurve(to:.init(x:45,y:7),control:.init(x:37,y:18))
            hull.addQuadCurve(to:.init(x:53,y:30),control:.init(x:53,y:18))
            hull.addLine(to:.init(x:53,y:85))
            hull.closeSubpath()
            g.fill(hull,with:.linearGradient(Gradient(colors:[Color(0xf0c792),white,white,Color(0x9fb8b8)]),startPoint:.init(x:37,y:0),endPoint:.init(x:53,y:0)))
            g.drawLayer { cap in
                cap.clip(to:hull)
                cap.fill(Path(CGRect(x:36,y:6,width:18,height:15)),with:.color(vermilion))
            }
            box(37,30,16,4,steel)
            box(37,49,16,6,vermilion)
            box(37,74,16,5,steel)
            for i in 0..<4 { box(37+CGFloat(i)*4,i%2==0 ? 74 : 76.5,4,2.5,white) }
            box(43,59,4,10,steel)
            dot(45,41,4,steel)
            dot(44.5,40.5,2.4,Color(0x6cb8c3))
            if steam {
                for i in 0..<9 {
                    let p = (phase*0.41+Double(i)/9).truncatingRemainder(dividingBy:1)
                    dot(52+26*p,53-11*p*p+2*sin(p*9),2+5*p,white.opacity(0.74*(1-p)))
                }
            }
        }.clipped()
    }
}

struct Flap: View {
    let value:String
    let height:CGFloat
    @State private var old = ""
    @State private var step:Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body:some View {
        Leaf(before:old,after:value,step:step)
            .frame(width:height*0.66,height:height)
            .onChange(of:value) { prev,_ in
                guard !reduced else { return }
                old = prev
                withAnimation(.easeInOut(duration:0.29)) { step += 1 }
            }
    }

    struct Leaf: View, Animatable {
        let before:String
        let after:String
        var step:Double
        var progress:Double { step == floor(step) ? 1 : step - floor(step) }
        var animatableData:Double {
            get { step }
            set { step = newValue }
        }
        func face(_ letter:String,_ h:CGFloat) -> some View {
            Text(verbatim:letter).font(.system(size:h*0.86,weight:.bold,design:.monospaced))
                .foregroundStyle(ivory).frame(width:h*0.66,height:h)
                .background(LinearGradient(colors:[Color(0x454949),Color(0x242828),Color(0x343737)],startPoint:.top,endPoint:.bottom))
        }
        var body:some View {
            GeometryReader { geo in
                let h = geo.size.height
                ZStack {
                    face(after,h)
                    if progress < 1 {
                        face(before,h).mask(alignment:.bottom) { Rectangle().frame(height:h/2) }
                        let first = progress < 0.5
                        face(first ? before : after,h)
                            .mask(alignment:first ? .top : .bottom) { Rectangle().frame(height:h/2) }
                            .rotation3DEffect(.degrees(first ? -180*progress : 180*(1-progress)),axis:(1,0,0),perspective:0.45)
                    }
                    Rectangle().fill(.black.opacity(0.7)).frame(height:max(0.5,h*0.032))
                }.clipShape(RoundedRectangle(cornerRadius:h*0.08))
            }
        }
    }
}

struct Digits: View {
    let text:String
    let h:CGFloat
    var body:some View {
        HStack(spacing:h*0.054) {
            ForEach(Array(text.enumerated()),id:\.offset) { _, char in
                if char == ":" {
                    VStack(spacing:h*0.21) {
                        Circle().fill(ivory)
                        Circle().fill(ivory)
                    }.frame(width:h*0.14,height:h*0.49)
                } else { Flap(value:String(char),height:h) }
            }
        }.fixedSize()
    }
}
