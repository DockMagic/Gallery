import SwiftUI

func ink(_ n:Int) -> Color {
    Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
}
let brass = ink(0xf0cb89), velvet = ink(0x0b2226), ivory = ink(0xfff3db)
let lining = LinearGradient(colors:[ink(0x21474a),velvet,ink(0x07191e)],startPoint:.topLeading,endPoint:.bottomTrailing)

struct Stone: View {
    let year:Int
    var raised = false
    var lift: CGFloat = 5
    private var up: Bool { raised && (reduce || lifted) }
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var lifted = false
    var body: some View {
        Canvas { g, size in
            let s = min(size.width,size.height)/100
            g.scaleBy(x:s,y:s)
            let box = CGRect(x:3,y:3,width:94,height:94)
            let cut = Path(roundedRect:box,cornerRadius:19)
            func point(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
            func fill(_ colors:[Int]) {
                g.fill(cut,with:.linearGradient(Gradient(colors:colors.map(ink)),startPoint:.zero,endPoint:point(100,95)))
            }
            func disc(_ x:Double,_ y:Double,_ r:Double)->Path {
                Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
            }
            func line(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ w:Double) {
                var p = Path(); p.move(to:a); p.addLine(to:b)
                g.stroke(p,with:.color(color),lineWidth:w)
            }
            g.clip(to:cut)
            fill([0x386061,0x102225,0x24494b])
            switch year {
            case 40,60,15:
                let colors = year == 40 ? [0x660628,0xff2046,0x930021,0xff9d97,0xca0032,0x460624,0xf73953] :
                    year == 60 ? [0x62859e,0xffffff,0xb8dcff,0xe1ffff,0x365071,0xf9faff,0x95b2cb] :
                    [0x887eb5,0xffffff,0xafa4da,0x686397,0xd8dcff,0xabaaff,0xf7ddff]
                func vertex(_ i:Int,_ r:Double,_ shift:Double=0)->CGPoint {
                    let a = Double(i)*Double.pi/6+shift
                    return point(50+r*cos(a),50+r*sin(a))
                }
                for i in 0..<12 {
                    let a = vertex(i,26,0.26), b = vertex(i+1,26,0.26)
                    let c = vertex(i,47), d = vertex(i+1,47)
                    for (j,v) in [[a,c,d],[a,b,d],[a,b,point(50,50)]].enumerated() {
                        var p = Path(); p.addLines(v); p.closeSubpath()
                        g.fill(p,with:.linearGradient(Gradient(colors:[ink(colors[(i*2+j)%7]),ink(colors[(i+j+4)%7])]),startPoint:v[0],endPoint:v[2]))
                        g.stroke(p,with:.color(.white.opacity(0.38)),lineWidth:0.8)
                    }
                }
            case 30:
                g.fill(disc(50,50,44),with:.radialGradient(Gradient(colors:[.white,ink(0xfff4ed),ink(0xe4caca),ink(0x968ca7),ink(0xffe7cc),ink(0x9a837f)]),center:point(37,30),startRadius:3,endRadius:68))
                g.fill(disc(33,27,7),with:.color(.white))
            case 1,2,3,5:
                if year == 1 { fill([0xffffff,0xeee1c8,0xfffae9]) }
                if year == 2 { fill([0xb4c9d7,0xeefbff,0x799bab]) }
                if year == 3 { fill([0xc57246,0x82341e,0x461b14]) }
                if year == 5 { fill([0x6d3319,0xe79855,0x763219]) }
                for i in 0..<100 {
                    let x = Double(i)
                    if year == 2 && i%5 == 0 {
                        line(point(x,0),point(x,100),.white.opacity(0.6),2)
                        line(point(0,x),point(100,x),.black.opacity(0.25),2)
                    }
                    if year == 5 {
                        var p = Path()
                        p.move(to:point(x,0))
                        p.addCurve(to:point(x-10,100),control1:point(x+23*sin(x/15),35),control2:point(x-9,60))
                        g.stroke(p,with:.color(.black.opacity(0.17+0.16*sin(x*3))),lineWidth:1)
                    }
                    for k in 0..<4 {
                        let a = Double((i*73+k*29)%99), b = Double((i*i*31+17*k+i)%101)
                        let color = (k%2 == 0 ? Color.white : .black).opacity(0.16)
                        if year == 3 { g.fill(disc(a,b,2),with:.color(color)) }
                        else { line(point(a,b),point(a+4,b+sin(x)*4),color,0.8) }
                    }
                }
                if year == 3 { g.stroke(Path(roundedRect:box.insetBy(dx:9,dy:9),cornerRadius:10),with:.color(brass),style:StrokeStyle(lineWidth:2,dash:[6,4])) }
                if year == 1 { var p = Path(); p.addLines([point(60,4),point(60,40),point(96,40)]); g.fill(p,with:.color(ink(0xc9b697))) }
            case 20:
                fill([0xb7d3da,0xffffff,0xe5f4fa])
                let blue = GraphicsContext.Shading.color(ink(0x205095))
                g.stroke(disc(50,50,41),with:blue,lineWidth:4)
                for i in 0..<8 {
                    var h = g
                    h.translateBy(x:50,y:50); h.rotate(by:.degrees(Double(i)*45))
                    h.stroke(Path(ellipseIn:CGRect(x:-6,y:-33,width:12,height:25)),with:blue,lineWidth:3)
                }
                g.fill(disc(50,50,6),with:blue)
            case 10,25,50:
                fill(year == 50 ? [0x975217,0xffdb69,0xfffaaf,0xc67b16,0x91420a,0xffcc51,0xfff5bc] :
                     year == 25 ? [0x698098,0xffffff,0xcddce6,0x65778c,0xf6ffff,0xabbacd] : [0x485455,0xa2aca9,0x707d81,0xd1d9d8])
                for i in 0..<100 {
                    let y = Double(i)
                    line(point(0,y),point(100,y-4),.white.opacity((year == 10 ? 0.32 : 0.12)*abs(sin(y*9))),0.8)
                }
            default:
                for x in [35.0,65.0] {
                    g.stroke(disc(x,50,24),with:.linearGradient(Gradient(colors:[brass,.white,ink(0xb57a32),brass]),startPoint:point(30,20),endPoint:point(70,80)),lineWidth:7)
                }
            }
            g.stroke(cut,with:.color(ivory.opacity(0.6)),lineWidth:3)
        }
        .aspectRatio(1,contentMode:.fit)
        .overlay {
            if raised && !reduce {
                GeometryReader { r in
                    Rectangle().fill(LinearGradient(colors:[.clear,.white.opacity(0.9),.clear],startPoint:.leading,endPoint:.trailing))
                        .frame(width:r.size.width*0.27).rotationEffect(.degrees(24))
                        .offset(x:r.size.width*(lifted ? 1.4 : -0.7))
                }.clipShape(RoundedRectangle(cornerRadius:4)).clipped()
            }
        }
        .shadow(color:.black.opacity(up ? 0.94:0.55),radius:up ? lift*0.72:0.6,y:up ? lift:0.5)
        .offset(y:up ? -lift:0)
        .task(id:raised) {
            lifted = false
            guard raised && !reduce else { return }
            try? await Task.sleep(for:.milliseconds(85))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration:0.72)) { lifted = true }
        }
    }
}

let rim = LinearGradient(colors:[ivory,ink(0xa06c37),brass,ink(0x664223),brass],startPoint:.topLeading,endPoint:.bottomTrailing)

struct Well: View {
    let year: Int
    let size: CGFloat
    var raised = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:size*0.19)
        let rise = min(7,max(3,size*0.115))
        ZStack {
            shape.fill(LinearGradient(colors:[ink(0x030d13),ink(0x082125),ink(0x366059)],startPoint:.top,endPoint:.bottom))
                .overlay(shape.strokeBorder(rim,lineWidth:max(0.8,size*0.038)))
                .shadow(color:.black.opacity(0.85),radius:1,y:1)
            Stone(year:year,raised:raised,lift:rise)
                .frame(width:size*0.78,height:size*0.78)
                .offset(y:raised ? rise*0.48:0)
        }.frame(width:size,height:size)
    }
}

struct SampleStrip: View {
    let year:Int
    let size:CGFloat
    var body: some View {
        let keys = samples.keys.sorted()
        let before = keys.last(where:{$0 < year}) ?? 60
        let after = keys.first(where:{$0 > year}) ?? 1
        HStack(spacing:size*0.065) {
            Well(year:before,size:size*0.92).brightness(-0.22)
            Well(year:year,size:size,raised:year > 0)
            Well(year:after,size:size*0.92).brightness(-0.22)
        }
        .fixedSize()
        .frame(width:size*1.58,height:size*1.13)
        .background(ink(0x06181b))
        .clipShape(RoundedRectangle(cornerRadius:size*0.14))
        .overlay(RoundedRectangle(cornerRadius:size*0.14).strokeBorder(rim,lineWidth:max(1,size*0.032)))
    }
}
