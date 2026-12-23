import SwiftUI

let ink = Color(red:0.09,green:0.19,blue:0.22)
let linen = Color(red:0.985,green:0.936,blue:0.806)
let sea = Color(red:0.015,green:0.48,blue:0.49)
let rust = Color(red:0.84,green:0.25,blue:0.12)
let sun = Color(red:1,green:0.73,blue:0.14)
func poster(_ size:CGFloat) -> Font { .custom("Georgia-Bold",size:size) }

struct Cloth: View {
    var body: some View {
        Canvas { ctx,s in
            ctx.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[linen,Color(red:0.94,green:0.85,blue:0.68)]),startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)))
            for i in stride(from:0,to:Int(s.width),by:3) {
                ctx.fill(Path(CGRect(x:i,y:0,width:1,height:Int(s.height))),with:.color(.brown.opacity(i%5 == 0 ? 0.1:0.05)))
            }
            for j in stride(from:0,to:Int(s.height),by:3) {
                ctx.fill(Path(CGRect(x:0,y:j,width:Int(s.width),height:1)),with:.color(.white.opacity(0.27)))
                for i in stride(from:(j*13)%17,to:Int(s.width),by:17) {
                    ctx.fill(Path(CGRect(x:i,y:j,width:3,height:1)),with:.color(ink.opacity(0.09)))
                }
            }
        }.drawingGroup()
    }
}
struct Rail:View {
    var body: some View {
        HStack {
            ForEach(0..<3) { i in
                if i == 1 { Spacer() }
                else { Circle().fill(LinearGradient(colors:[linen,sun,.brown],startPoint:.topLeading,endPoint:.bottomTrailing)).frame(width:7,height:7).shadow(color:.black.opacity(0.7),radius:1,y:1) }
            }
        }.padding(.horizontal,24).frame(height:15)
        .background(LinearGradient(colors:[ink,Color.brown,Color(red:0.42,green:0.21,blue:0.1),ink],startPoint:.top,endPoint:.bottom))
    }
}
struct Chart: View {
    var match: Match?
    var big = false
    var preview = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var progress: CGFloat = 0
    var body: some View {
        Tracks(m:match,big:big,t:reduce || preview || match == nil ? 1 : progress)
            .onAppear {
                if !reduce && !preview && match != nil { withAnimation(.linear(duration:0.9)) { progress = 1 } }
            }
    }
}
struct GapLayout {
    let first, second, gap: CGFloat
    init(_ m:Match,width:CGFloat,big:Bool) {
        let minimum = min(big ? 14:8,width * 0.38)
        let reserve = min(big ? 20:6,width - minimum*2)
        let scale = (width - 2*minimum - reserve) / CGFloat(max(1,max(m.a.end,m.b.end)-min(m.a.start,m.b.start)))
        first = minimum + scale * CGFloat(m.a.end-m.a.start)
        second = minimum + scale * CGFloat(m.b.end-m.b.start)
        gap = width-first-second
    }
}
struct Tracks: View, Animatable {
    var m: Match?
    var big: Bool
    var t: CGFloat
    var animatableData: CGFloat { get { t } set { t = newValue } }
    var body: some View {
        Canvas { ctx,s in
            let w = s.width, h = s.height
            let inset: CGFloat = big ? 6:1
            let width = max(1,w-2*inset)
            let top: CGFloat = big ? 17:0
            let space = max(1,h-top)
            let thick = max(2,space * 0.31)
            func box(_ x:CGFloat,_ y:CGFloat,_ dx:CGFloat,_ dy:CGFloat,_ color:Color) {
                ctx.fill(Path(CGRect(x:x,y:y,width:dx,height:dy)),with:.color(color))
            }
            let count = max(2,Int(width/(big ? 9:5)))
            for i in 0...count {
                let x = inset + width*CGFloat(i)/CGFloat(count)
                if big {
                    box(x,0,1.3,i%5 == 0 ? 13:6,ink.opacity(0.65))
                    if i%5 == 0 { box(x,top,1,h-top,ink.opacity(0.12)) }
                } else if h > 12 { box(x,h*0.41,1,h*0.15,ink.opacity(0.42)) }
            }
            let low = min(m?.a.start ?? 0,m?.b.start ?? 0)
            let high = max(m?.a.end ?? 1,m?.b.end ?? 1)
            func pos(_ v:Int) -> CGFloat { inset + width * CGFloat(v-low)/CGFloat(max(1,high-low)) }
            let light = max(0,min(1,3*t-2))
            var band: CGRect?
            if let m, m.years >= 0, light > 0 {
                let span = min(width,max(big ? 5:2,pos(Life.index(m.to))-pos(Life.index(m.from))))
                let x = min(pos(Life.index(m.from)),inset+width-span)
                band = CGRect(x:x,y:top,width:span*light,height:space)
                box(x,top,span*light,space,sun.opacity(0.84))
            }
            let split = m.flatMap { $0.years < 0 ? GapLayout($0,width:width,big:big) : nil }
            if let split, let m {
                let left = inset + (m.a.start < m.b.start ? split.first:split.second)
                let right = left + split.gap
                let mid = top + space*0.485
                let cap = min(big ? 7:3,space*0.22)
                var line = Path()
                line.move(to:CGPoint(x:left,y:mid))
                line.addLine(to:CGPoint(x:right,y:mid))
                ctx.stroke(line,with:.color(ink),style:StrokeStyle(lineWidth:big ? 2:1.2,dash:[big ? 6:3,2]))
                for x in [left,right] { box(x-0.7,mid-cap,1.4,2*cap,ink) }
            }
            for i in 0...1 {
                let p = i == 0 ? m?.a:m?.b
                let y = top + space*(i == 0 ? 0.07:0.59)
                let color = i == 0 ? sea:rust
                let length = split.map { i == 0 ? $0.first:$0.second } ?? min(width,max(big ? 5:2,p.map{pos($0.end)-pos($0.start)} ?? width*0.67))
                let x = split != nil && p?.start != low ? inset+width-length : min(inset+width-length,p.map{pos($0.start)} ?? (inset + (i == 0 ? 0:width*0.33)))
                let dx = length*min(1,t*1.5)
                guard dx > 0 else { continue }
                let rect = CGRect(x:x,y:y,width:dx,height:thick)
                let path = Path(roundedRect:rect,cornerRadius:min(2,thick/5))
                if p == nil {
                    ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:big ? 2:1,dash:[big ? 7:3,2]))
                    continue
                }
                var layer = ctx
                layer.clip(to:path)
                let soft = min(0.43,(big ? 21:6)/dx)
                let stops: [Gradient.Stop] = [
                    .init(color:color.opacity(p?.early == true ? 0:1),location:0),
                    .init(color:color,location:soft),
                    .init(color:color,location:1-soft),
                    .init(color:color.opacity(p?.late == true ? 0:1),location:1)]
                layer.fill(path,with:.linearGradient(Gradient(stops:stops),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x+dx,y:y)))
                if let band {
                    layer.fill(Path(band),with:.color(sun.opacity(0.38)))
                    if big || thick >= 5 {
                        var hatch = Path()
                        for v in stride(from:band.minX-thick,through:band.maxX,by:big ? 8:5) {
                            hatch.move(to:CGPoint(x:v,y:y+thick))
                            hatch.addLine(to:CGPoint(x:v+thick,y:y))
                        }
                        var stripe = layer
                        stripe.clip(to:Path(band))
                        stripe.stroke(hatch,with:.color(linen.opacity(0.52)),lineWidth:big ? 2:1)
                    }
                }
                let edge = min(dx*0.42,big ? 18:4)
                let left = p?.early == true ? edge:0
                let right = p?.late == true ? edge:0
                layer.fill(Path(CGRect(x:x+left,y:y,width:dx-left-right,height:thick)),with:.linearGradient(Gradient(colors:[.white.opacity(0.35),.clear,.clear,.black.opacity(0.26)]),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x,y:y+thick)))
                if big && dx > 19 {
                    for end in [true,false] where (end ? p?.early:p?.late) != true {
                        let cx = end ? x+8:x+dx-8
                        layer.fill(Path(ellipseIn:CGRect(x:cx-3,y:rect.midY-3,width:6,height:6)),with:.color(ink.opacity(0.7)))
                        layer.fill(Path(ellipseIn:CGRect(x:cx-2,y:rect.midY-3,width:4,height:4)),with:.color(linen))
                    }
                }
            }
        }
    }
}
