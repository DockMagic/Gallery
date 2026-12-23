import SwiftUI
import DockMagicKit
let ice=Color(red:0.68,green:0.91,blue:1)
let navy=Color(red:0.025,green:0.105,blue:0.17)
let coral=Color(red:1,green:0.67,blue:0.51)
struct Glass:View {
    let frost:Frost
    private var animatedDepth:Double { reduce || context.preview ? 0 : frost.depth }
    private var popup:Bool { if case .popup = context { return true }; return false }
    enum Context {
        case tile(TileContext)
        case popup(PopupContext)

        var preview:Bool {
            switch self {
            case .tile(let c): return c.isPreview
            case .popup(let c): return c.isPreview
            }
        }
    }
    let context:Context
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var started:Date?
    var body:some View {
        ZStack {
            LinearGradient(colors:[navy,Color(red:0.08,green:0.29,blue:0.41),ice],startPoint:.top,endPoint:.bottom)
            Canvas{ g,s in
                let w=s.width,h=s.height
                g.drawLayer { g in
                g.opacity=0.96
                for i in 0..<70 {
                    let x=w*CGFloat(i*73%101)/101,y=h*CGFloat(i*i*17%79)/100
                    let r=CGFloat(i%4+1)*0.34
                    if x<w*0.72 {continue}
                    g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:r,height:r)),with:.color(.white.opacity(0.6)))
                }
                for j in 0...1 {
                    for i in 0...24 {
                        let x=CGFloat(i)*w/24
                        let variation = CGFloat((i*31+j*13)%17) / 115
                        let scale:CGFloat = 0.16 + 0.84 * pow(x/w,5)
                        let a:CGFloat = h * (0.09 + variation + 0.31 * pow(x/w,6)) * scale
                        let y=h*(0.98+CGFloat(j)*0.03)
                        var p=Path()
                        for k in 0...4 {
                            let b=CGFloat(k)*0.16
                            p.move(to:CGPoint(x:x,y:y-a*(1-b)))
                            p.addLine(to:CGPoint(x:x-a*(0.07+b*0.26),y:y-a*(0.63-b)))
                            p.addLine(to:CGPoint(x:x+a*(0.07+b*0.26),y:y-a*(0.63-b)))
                            p.closeSubpath()
                        }
                        g.fill(p,with:.color(navy.opacity(j==0 ? 0.44:0.92)))
                    }
                }
                }
                g.fill(Path(CGRect(x:0,y:h*0.97,width:w,height:h*0.06)),with:.color(ice))
            }
            .blur(radius:frost.strength*1.7)
            frost.crystals()
            .mask(alignment:.leading) {
                if let started, animatedDepth > 0 {
                    switch context {
                    case .tile(let c):
                        DMAnimation(c, fps: 20) { _ in reveal(since: started) }
                    case .popup(let c):
                        DMAnimation(c, fps: 20) { _ in reveal(since: started) }
                    }
                } else {
                    Color.white
                }
            }
            .task(id: animatedDepth) {
                started = nil
                guard animatedDepth > 0 else { return }
                started = Date()
                do {
                    try await Task.sleep(for: .seconds(Self.duration))
                    try Task.checkCancellation()
                    started = nil
                } catch { return }
            }
        }
        .overlay {
            GeometryReader { geo in
                let wide = geo.size.width > 2*geo.size.height && geo.size.height >= 50
                LinearGradient(stops:[
                    .init(color:navy.opacity(0.4),location:0),
                    .init(color:navy.opacity(0.79),location:0.23),
                    .init(color:navy.opacity(0.76),location:popup ? 0.55 : wide ? 0.61 : 0.8),
                    .init(color:navy.opacity(wide ? 0:0.43),location:popup ? 0.66 : wide ? 0.79 : 1)
                ],startPoint:.leading,endPoint:.trailing)
                PaintedFrame(popup:popup)
            }
        }
        .clipped()
    }
    static let duration = 2.2
    static func progress(_ elapsed:TimeInterval) -> CGFloat {
        let t = min(1, max(0, elapsed / duration))
        return t*t*(3-2*t)
    }
    private func reveal(since start:Date) -> some View {
        frostMask(Self.progress(Date().timeIntervalSince(start)))
    }
    private func frostMask(_ amount:CGFloat) -> some View {
        Canvas { g,s in
            let radius = s.width * frost.reach * amount * 1.35
            guard radius > 0 else {return}
            for origin in frost.corners(s) {
                g.fill(Path(CGRect(origin:.zero,size:s)),with:.radialGradient(Gradient(colors:[.white,.clear]),center:origin,startRadius:radius*0.76,endRadius:radius))
            }
        }
    }
}
struct Thermometer:View {
    var low:Double?
    var body:some View {
        Canvas{g,s in
            let h=s.height,w=min(s.width,h*0.34),x=s.width/2
            func rect(_ width:CGFloat,_ top:CGFloat,_ length:CGFloat,_ colors:[Color]){
                let r=CGRect(x:x-width/2,y:top,width:width,height:length)
                g.fill(Path(roundedRect:r,cornerRadius:min(width/2,h*0.09)),with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:r.minX,y:0),endPoint:CGPoint(x:r.maxX,y:0)))
            }
            let small=h<35
            if !small {
                rect(w,0,h,[.brown,.white,Color(red:1,green:0.9,blue:0.7),.brown])
                rect(w*0.86,h*0.018,h*0.964,[.white,Color(red:1,green:0.94,blue:0.78)])
                for i in 0...14{
                    let y=h*(0.16+CGFloat(i)*0.04)
                    for sign:CGFloat in [-1,1]{
                        var p=Path()
                        p.move(to:CGPoint(x:x+w*0.13*sign,y:y))
                        p.addLine(to:CGPoint(x:x+w*(i%2==0 ? 0.36:0.25)*sign,y:y))
                        g.stroke(p,with:.color(navy),lineWidth:h>80 ? 1:0.65)
                    }
                }
                g.fill(Path(ellipseIn:CGRect(x:x-w*0.07,y:h*0.05,width:w*0.14,height:w*0.14)),with:.color(.brown))
            }
            let r=w*(small ? 0.49:0.26)
            let y=h*0.83
            rect(r*0.97,h*0.11,h*0.74,[navy,.white,navy])
            let top=h*CGFloat(min(0.69,max(0.18,0.43-(low ?? 0)*0.015)))
            rect(r*0.59,top,y-top,[.red,.red])
            g.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.radialGradient(Gradient(colors:[.white,.red,Color(red:0.55,green:0.01,blue:0.04)]),center:CGPoint(x:x-r*0.31,y:y-r*0.38),startRadius:0,endRadius:r*1.35))
        }.shadow(color:.black.opacity(0.6),radius:1,x:1,y:1)
    }
}

struct GardenScale:View {
    let low:Double?
    let limit:Int

    var range:Double { max(20,ceil(max(abs(low ?? 0),abs(Double(limit)))/10)*10) }
    func position(_ value:Double)->CGFloat { 0.425 - value/range*0.295 }

    var body:some View {
        Canvas { g,s in
            let h=s.height
            let plate=Path(roundedRect:CGRect(origin:.zero,size:s),cornerRadius:8)
            let cream=Color(red:1,green:0.93,blue:0.78)
            g.fill(plate,with:.linearGradient(Gradient(colors:[.brown,cream,.white,cream,.brown]),startPoint:.zero,endPoint:CGPoint(x:s.width,y:0)))
            g.stroke(plate,with:.color(.white),lineWidth:1)
            func line(_ x:CGFloat,_ y:CGFloat,_ end:CGFloat,_ bottom:CGFloat,_ color:Color,_ width:CGFloat){
                var p=Path()
                p.move(to:CGPoint(x:x,y:y))
                p.addLine(to:CGPoint(x:end,y:bottom))
                g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
            }
            for i in -10...10 {
                let v=Double(i)*range/10
                let y=h*position(v)
                let major=i%5==0
                line(major ? 29:32,y,35,y,navy,major ? 1.3:0.7)
                if major {
                    let label=Text(String(Int(v))).font(.system(size:10,weight:.bold)).foregroundColor(navy)
                    g.draw(label,at:CGPoint(x:26,y:y),anchor:.trailing)
                }
            }
            let bulb=h*0.85
            line(40,h*0.10,40,bulb,navy,7)
            line(40,h*0.10,40,bulb,.white,5)
            if let low {line(40,h*position(low),40,bulb,.red,4)}
            g.fill(Path(ellipseIn:CGRect(x:32,y:bulb-8,width:16,height:16)),with:.radialGradient(Gradient(colors:[.white,.red,.red,.brown]),center:CGPoint(x:37,y:bulb-3),startRadius:0,endRadius:11))
            let y=h*position(Double(limit))
            var flag=Path()
            flag.move(to:CGPoint(x:44,y:y))
            flag.addLine(to:CGPoint(x:56,y:y-5))
            flag.addLine(to:CGPoint(x:56,y:y+5))
            flag.closeSubpath()
            g.fill(flag,with:.color(Color(red:0.91,green:0.31,blue:0.06)))
            g.stroke(flag,with:.color(navy),lineWidth:1)
            g.draw(Text("°C").font(.system(size:11,weight:.bold)).foregroundColor(navy),at:CGPoint(x:18,y:bulb))
        }.frame(width:58,height:111).shadow(color:navy,radius:2,y:2)
            .help("Warn below "+degrees(Double(limit))+"C")
    }
}
