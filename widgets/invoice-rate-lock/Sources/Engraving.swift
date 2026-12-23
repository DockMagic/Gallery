import SwiftUI

extension Color {
    static let ink = Color(red:0.055,green:0.205,blue:0.215)
    static let pine = Color(red:0.025,green:0.38,blue:0.31)
    static let faded = Color(red:0.24,green:0.35,blue:0.32)
    static let rust = Color(red:0.64,green:0.19,blue:0.105)
    static let vellum = Color(red:1,green:0.966,blue:0.85)
    static let gilt = Color(red:0.99,green:0.81,blue:0.46)
    static let binding = Color(red:0.04,green:0.135,blue:0.15)
    static func balance(_ value:Decimal) -> Color { value < 0 ? .rust : .pine }
}
extension Font {
    static func roman(_ n:CGFloat) -> Font { .custom("Georgia-Bold",size:n) }
    static func serial(_ n:CGFloat) -> Font { .system(size:n,weight:.semibold,design:.monospaced) }
}

struct HideCover: View {
    var body:some View {
        ZStack {
            LinearGradient(colors:[.ink,.binding,.ink,.binding],startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { ctx,size in
                var grain = Path()
                for i in 0..<Int(size.width*size.height/14) {
                    let x = CGFloat((i*73)%977)/977*size.width
                    let y = CGFloat((i*137)%991)/991*size.height
                    grain.move(to:CGPoint(x:x,y:y))
                    grain.addLine(to:CGPoint(x:x+1.2,y:y+0.6))
                }
                ctx.stroke(grain,with:.color(.white.opacity(0.085)),lineWidth:0.8)
            }
            RoundedRectangle(cornerRadius:11).stroke(Color.gilt.opacity(0.48),style:StrokeStyle(lineWidth:1,dash:[4,3])).padding(6)
        }
    }
}

struct Stud:View {
    var body:some View {
        Circle().fill(LinearGradient(colors:[.white,.gilt,.brown,.gilt],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Circle().strokeBorder(.black.opacity(0.35),lineWidth:0.8))
            .overlay(Rectangle().fill(.black.opacity(0.55)).frame(height:1).padding(.horizontal,2).rotationEffect(.degrees(-30)))
            .shadow(color:.black.opacity(0.7),radius:1,y:1)
    }
}

struct Rosette: View {
    var color:Color = .pine
    var body:some View {
        Canvas { ctx,s in
            let r = min(s.width,s.height)/2-1
            guard r > 0 else { return }
            ctx.translateBy(x:s.width/2,y:s.height/2)
            let count = r > 14 ? 36 : 18
            for _ in 0..<count {
                let oval = Path(ellipseIn:CGRect(x:-r*0.21,y:-r,width:r*0.42,height:r*1.1))
                ctx.stroke(oval,with:.color(color.opacity(0.9)),lineWidth:r > 20 ? 0.82 : 0.62)
                ctx.rotate(by:.degrees(360/Double(count)))
            }
            for k in [0.6,0.78,0.91] {
                ctx.stroke(Path(ellipseIn:CGRect(x:-r*k,y:-r*k,width:2*r*k,height:2*r*k)),with:.color(color),lineWidth:0.85)
            }
        }
    }
}

struct SecurityPaper:View {
    var large = true
    var body:some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.83,green:0.916,blue:0.828),.vellum,Color(red:0.96,green:0.94,blue:0.8),Color(red:0.77,green:0.88,blue:0.8)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { ctx,s in
                let h = s.height, w = s.width
                let amplitude = min(10,h*(large ? 0.10:0.074))
                for side in [CGFloat(1),-1] {
                    var wave = Path()
                    for k in 0..<(large ? 12 : 5) {
                        for i in stride(from:0,through:Int(w)+2,by:2) {
                            let x = CGFloat(i)
                            let y = amplitude * (0.85 + sin(x*0.095 + CGFloat(k)*0.35)*0.78)
                            let p = CGPoint(x:x,y:side > 0 ? y : h-y)
                            if i == 0 { wave.move(to:p) } else { wave.addLine(to:p) }
                        }
                    }
                    ctx.stroke(wave,with:.color(.pine.opacity(0.22)),lineWidth:0.55)
                }
                var hatch = Path()
                for i in stride(from:-Int(h),to:Int(w),by:4) {
                    hatch.move(to:CGPoint(x:i,y:0))
                    hatch.addLine(to:CGPoint(x:CGFloat(i)+h,y:h))
                }
                ctx.stroke(hatch,with:.color(.pine.opacity(0.042)),lineWidth:0.6)
            }
            if large {
                Rosette().opacity(0.07).padding(12)
                RoundedRectangle(cornerRadius:4).stroke(Color.pine.opacity(0.72),lineWidth:1.4).padding(6)
                RoundedRectangle(cornerRadius:3).stroke(Color.pine.opacity(0.48),lineWidth:0.7).padding(9)
            }
        }
    }
}

struct Perforation: Shape {
    var vertical = false
    func path(in rect:CGRect) -> Path {
        var p = Path()
        p.move(to:.zero)
        p.addLine(to:CGPoint(x:vertical ? 0:rect.width,y:vertical ? rect.height:0))
        return p
    }
}

struct Signature: Shape {
    func path(in r:CGRect) -> Path {
        func p(_ x:CGFloat,_ y:CGFloat) -> CGPoint { CGPoint(x:x*r.width,y:y*r.height) }
        var path = Path()
        path.move(to:p(0.03,0.68))
        path.addCurve(to:p(0.22,0.81),control1:p(0.76,-0.55),control2:p(0.26,0.04))
        path.addCurve(to:p(0.42,0.49),control1:p(0.2,1),control2:p(0.57,0.1))
        path.addCurve(to:p(0.68,0.51),control1:p(0.32,1),control2:p(0.56,0.33))
        path.addQuadCurve(to:p(0.94,0.27),control:p(0.69,0.68))
        path.move(to:p(0.1,0.91))
        path.addQuadCurve(to:p(0.95,0.68),control:p(0.6,0.67))
        return path
    }
}

struct RateLine: Shape {
    let values:[Double]
    func path(in rect:CGRect) -> Path {
        var path = Path()
        guard let low = values.min(), let high = values.max() else { return path }
        for (i,n) in values.enumerated() {
            let x = CGFloat(i)/CGFloat(max(1,values.count-1))*rect.width
            let y = rect.height * (high == low ? 0.5 : (high-n)/(high-low))
            if i == 0 { path.move(to:CGPoint(x:x,y:y)) }
            else { path.addLine(to:CGPoint(x:x,y:y)) }
        }
        return path
    }
}
struct Plot: View {
    let values:[Double]
    let color:Color
    var progress:CGFloat = 1
    var body:some View {
        GeometryReader { g in
            let line = RateLine(values:values)
            let h = max(0,g.size.height-6)
            let low = values.min() ?? 0, high = values.max() ?? 0
            let end = values.last ?? low
            let y = high == low ? h/2 : h*(high-end)/(high-low)
            ZStack(alignment:.topLeading) {
                if values.count > 1 {
                    line.trim(from:0,to:progress).stroke(color,style:StrokeStyle(lineWidth:h > 16 ? 2.4:1.75,lineCap:.round,lineJoin:.round))
                        .padding(3)
                }
                if progress == 1, !values.isEmpty {
                    Circle().fill(color).frame(width:5,height:5).position(x:values.count > 1 ? g.size.width-3:g.size.width/2,y:y+3)
                }
            }.frame(width:g.size.width,height:g.size.height)
        }
    }
}

struct Seal: View {
    var paid:Bool
    var animate:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var drop:CGFloat = 1
    @State private var ink:CGFloat = 1
    @State private var pressing = false
    var body:some View {
        let color:Color = paid ? .rust : .pine
        ZStack {
            Rosette(color:color).opacity(0.36)
            ZStack {
                Circle().strokeBorder(color,lineWidth:2).padding(5)
                Circle().strokeBorder(color,lineWidth:1).padding(9)
                Text(paid ? "PAID":"OPEN").font(.roman(14)).tracking(1)
                    .padding(.horizontal,6).padding(.vertical,3).background(Color.vellum)
                    .overlay(Rectangle().stroke(color,lineWidth:1.6))
            }.frame(width:70,height:70).foregroundStyle(color).compositingGroup().mask(Circle().scaleEffect(ink*1.45))
            if pressing {
                Circle().fill(LinearGradient(colors:[.rust,.binding],startPoint:.top,endPoint:.bottom))
                    .overlay(Circle().strokeBorder(Color.gilt,lineWidth:3))
                    .overlay(Circle().fill(.brown.gradient).padding(16))
                    .shadow(radius:4,y:3)
                    .offset(y:-54*(1-drop))
            }
        }.frame(width:70,height:70).rotationEffect(.degrees(-11))
        .task {
            guard animate && !reduce else { return }
            pressing = true
            drop = 0
            ink = 0
            try? await Task.sleep(for:.milliseconds(20))
            withAnimation(.easeIn(duration:0.3)) { drop = 1 }
            try? await Task.sleep(for:.milliseconds(300))
            pressing = false
            withAnimation(.easeOut(duration:0.2)) { ink = 1 }
        }
    }
}
