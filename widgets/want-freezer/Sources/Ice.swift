import SwiftUI
import DockMagicKit

struct Ice: View {
    var ready: Bool
    var preview: Bool
    @Environment(\.dmTheme) var t
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var phase: CGFloat = 1
    var body: some View {
        IceArt(ready:ready,phase:reduce ? 1 : phase)
        .task(id:ready) { await animate() }
    }
    func animate() async {
        guard !preview && !reduce else { return }
        phase = 0
        do { try await Task.sleep(for:.milliseconds(35)) } catch { return }
        withAnimation(.easeOut(duration:0.85)) { phase = 1 }
    }
}

struct IceArt: View, Animatable {
    var ready: Bool
    var phase: CGFloat
    var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        Canvas { g, size in
            let unit = min(size.width,size.height)/100
            g.scaleBy(x:size.width/100,y:size.height/100)
            let h: CGFloat = ready ? 79:97
            let white = Color.white
            func line(_ xy:[CGFloat]) -> Path {
                Path { p in
                    for i in stride(from:0,to:xy.count-1,by:2) {
                        let q = CGPoint(x:xy[i],y:xy[i+1])
                        if i==0 { p.move(to:q) } else { p.addLine(to:q) }
                    }
                }
            }
            func stroke(_ p:Path,_ color:Color,_ width:CGFloat) {
                g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
            }
            let shell = Path(roundedRect:CGRect(x:2,y:3,width:96,height:h-3),cornerRadius:13)
            let face = Path(roundedRect:CGRect(x:3,y:14,width:84,height:h-15),cornerRadius:11)
            g.fill(shell,with:.linearGradient(Gradient(colors:[white,sea,deep,sea]),startPoint:.zero,endPoint:CGPoint(x:100,y:h)))
            var glass = g
            glass.clip(to:shell)
            glass.fill(line([0,2,100,0,86,16,0,20]),with:.color(white.opacity(0.65)))
            glass.fill(line([91,16,98,8,98,60,91,75]),with:.color(white.opacity(0.38)))
            g.fill(face,with:.linearGradient(Gradient(colors:[white.opacity(0.95),sea.opacity(0.8),mist.opacity(0.86),sea]),startPoint:CGPoint(x:12,y:13),endPoint:CGPoint(x:56,y:h)))
            var front = g
            front.clip(to:face)
            front.fill(line([0,38,50,12,71,12,0,62]),with:.color(white.opacity(0.23)))
            front.fill(line([39,h,90,h-42,90,h]),with:.color(white.opacity(0.2)))
            stroke(shell,white.opacity(0.8),1.6)
            stroke(face,white.opacity(0.75),1.5)
            stroke(line([8,36,9,25,14,20,33,19]),white,3)
            stroke(line([49,8,81,7]),white,2.5)
            stroke(line([82,h-23,81,h-10,75,h-6,60,h-5]),white.opacity(0.8),2)
            for i in 0..<18 {
                let x = CGFloat((i*29)%72+10)
                let y = CGFloat((i*17)%Int(h-33)+22)
                let r = CGFloat(i%4+1)*0.81
                let bubble = Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
                front.fill(bubble,with:.color(deep.opacity(0.15)))
                front.stroke(bubble,with:.color(white.opacity(0.73)),lineWidth:0.85)
                front.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r,height:r)),with:.color(white))
            }
            if ready {
                let main = line([58,5,33,30,52,39,26,58,41,78]).trimmedPath(from:0,to:min(1,phase*2))
                let fork = line([47,42,66,33,76,43,97,30]).trimmedPath(from:0,to:phase)
                for p in [main,fork] {
                    stroke(p,white,unit<0.5 ? 10:7)
                    stroke(p,deep,unit<0.5 ? 6:4)
                }
                for x: CGFloat in [20,73] {
                    let y = 76 + (x==20 ? 12:23)*phase
                    let drop = Path { p in
                        p.move(to:CGPoint(x:x,y:y-26))
                        p.addCurve(to:CGPoint(x:x,y:y),control1:CGPoint(x:x-2,y:y-17),control2:CGPoint(x:x-18,y:y-2))
                        p.addCurve(to:CGPoint(x:x,y:y-26),control1:CGPoint(x:x+18,y:y-2),control2:CGPoint(x:x+2,y:y-17))
                    }
                    g.fill(drop,with:.color(sea))
                    stroke(drop,white,1.8)
                    stroke(line([x-4,y-7,x-3,y-5]),white,2)
                }
            } else {
                let reach = phase*115
                front.fill(Path(CGRect(x:0,y:99-reach,width:100,height:reach)),with:.linearGradient(Gradient(colors:[white.opacity(0.68),white.opacity(0.16),mist.opacity(0.6)]),startPoint:CGPoint(x:0,y:99),endPoint:CGPoint(x:0,y:0)))
                for i in 0..<54 {
                    let y = CGFloat((i*31)%95+6)
                    let x = CGFloat((i*47)%90+3)
                    let r = min(1,max(0,(reach+y-99)/16)) * CGFloat(2+i%6)
                    if r==0 || (x>19 && x<75 && y>26 && y<80) { continue }
                    var crystal = front
                    crystal.translateBy(x:x,y:y)
                    crystal.rotate(by:.degrees(Double(i*7)))
                    for _ in 0..<3 {
                        crystal.stroke(line([0,-r,0,r,-r*0.36,r*0.55]),with:.color(white.opacity(0.78)),lineWidth:0.85)
                        crystal.rotate(by:.degrees(60))
                    }
                }
            }
        }
    }
}

let deep = Color(red:0.025,green:0.16,blue:0.26)
let sea = Color(red:0.32,green:0.83,blue:0.99)
let mist = Color(red:0.81,green:0.97,blue:1)

struct Chamber: View {
    var radius: CGFloat = 12
    var body: some View {
        RoundedRectangle(cornerRadius:radius)
            .fill(LinearGradient(colors:[sea.opacity(0.5),deep,Color(red:0.06,green:0.29,blue:0.42),sea.opacity(0.46)],startPoint:.top,endPoint:.bottom))
            .background(deep,in:RoundedRectangle(cornerRadius:radius))
            .overlay {
                Canvas { g,s in
                    for i in 0..<Int(s.width*1.8) {
                        let x = CGFloat((i*7919)%10007)/10007*s.width
                        let d = CGFloat((i*i)%37)/37
                        let y = d*d*min(10,s.height*0.045)
                        let r = min(1,s.height/85)*(0.7+CGFloat(i%5)*0.46)
                        g.fill(Path(ellipseIn:CGRect(x:x,y:i%3==0 ? s.height-y-r:y,width:r,height:r)),with:.color(mist.opacity(0.44)))
                    }
                }.clipShape(RoundedRectangle(cornerRadius:radius))
            }
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(mist.opacity(0.52),lineWidth:1))
    }
}

struct Shelf: View {
    var body: some View {
        Capsule().fill(LinearGradient(colors:[.white,mist,sea.opacity(0.55),deep],startPoint:.top,endPoint:.bottom))
            .frame(height:8).shadow(color:.black.opacity(0.48),radius:4,y:5)
    }
}

struct Jar: View {
    let count: Int
    let total: Int64
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var falling = false
    var body: some View {
        VStack(spacing:-4) {
            Capsule().fill(mist.gradient).frame(width:78,height:9)
            Capsule().fill(sea.gradient).frame(width:76,height:7)
            ZStack(alignment:.bottom) {
                let glass = RoundedRectangle(cornerRadius:24)
                glass.fill(LinearGradient(colors:[mist.opacity(0.46),sea.opacity(0.09),mist.opacity(0.23),sea.opacity(0.06),mist.opacity(0.39)],startPoint:.leading,endPoint:.trailing))
                ForEach(0..<max(0,min(count,24)),id:\.self) { i in
                    let last = i==count-1 && falling && !reduce
                    Capsule().fill(LinearGradient(colors:[.yellow,.orange,.yellow],startPoint:.top,endPoint:.bottom))
                        .overlay(Capsule().stroke(.yellow,lineWidth:1))
                        .frame(width:35,height:7)
                        .rotationEffect(.degrees(last ? 32:Double(i%3-1)*3))
                        .offset(x:last ? 0:(i%2==0 ? -18:18),y:last ? -151:CGFloat(-12-9*(i/2)))
                }
                glass.strokeBorder(mist.opacity(0.84),lineWidth:2)
                Capsule().fill(.white.opacity(0.74)).frame(width:4,height:65).offset(x:-41,y:-54)
                Capsule().fill(.white.opacity(0.6)).frame(width:3,height:27).offset(x:42,y:-27)
            }.frame(width:104,height:146)
        }.shadow(color:.black.opacity(0.25),radius:5,y:6)
        .onChange(of:total) { old,new in
            guard new>old && !reduce else { return }
            falling = true
            }
        .task(id:total) {
            guard falling else { return }
            do { try await Task.sleep(for:.milliseconds(45)) } catch { return }
            withAnimation(.easeIn(duration:0.48)) { falling = false }
        }
    }
}
