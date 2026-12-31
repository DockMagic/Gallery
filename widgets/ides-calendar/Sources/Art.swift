import CoreText
import DockMagicKit
import SwiftUI

extension Color {
    static let parchment=Color(red:1,green:0.91,blue:0.72)
    static let honey=Color(red:1,green:0.76,blue:0.42)
    static let wine=Color(red:0.29,green:0.045,blue:0.03)
}
struct Tablet:View {
    let rim:CGFloat
    var body:some View{
        GeometryReader { g in
            let w=g.size.width,h=g.size.height
            let outer=RoundedRectangle(cornerRadius:rim*0.85)
            let inner=RoundedRectangle(cornerRadius:rim*0.42)
            ZStack {
                outer.fill(LinearGradient(colors:[Color.brown,.honey,Color(red:0.57,green:0.26,blue:0.1),.brown,.honey,.brown],startPoint:.topLeading,endPoint:.bottomTrailing))
                Canvas { ctx,s in
                    for i in 0..<Int(h*1.35){
                        let y=CGFloat(i)*0.75
                        var line=Path()
                        line.move(to:.init(x:0,y:y))
                        line.addCurve(to:.init(x:w,y:y+sin(y)*2),control1:.init(x:w*0.32,y:y+cos(y)*4),control2:.init(x:w*0.7,y:y-3))
                        ctx.stroke(line,with:.color(i%3==0 ? .black.opacity(0.26):.yellow.opacity(0.11)),lineWidth:0.55)
                    }
                }.clipShape(outer)
                outer.strokeBorder(.black.opacity(0.55),lineWidth:1)
                outer.inset(by:1).strokeBorder(Color.honey.opacity(0.75),lineWidth:0.8)
                inner.fill(RadialGradient(colors:[Color(red:0.52,green:0.105,blue:0.075),Color(red:0.21,green:0.026,blue:0.023)],center:.init(x:0.38,y:0.23),startRadius:0,endRadius:max(w,h)*0.89))
                    .overlay(LinearGradient(stops:[
                        .init(color:.black.opacity(0.26),location:0),
                        .init(color:.white.opacity(0.14),location:0.12),
                        .init(color:.orange.opacity(0.045),location:0.22),
                        .init(color:.clear,location:0.46),
                        .init(color:.white.opacity(0.05),location:0.82),
                        .init(color:.black.opacity(0.18),location:1)
                    ],startPoint:.topLeading,endPoint:.bottomTrailing).clipShape(inner))
                    .overlay(Canvas {ctx,s in
                        for i in 1...max(1,Int(s.width*s.height/32)){
                            let x=abs(sin(Double(i)*39.71))*s.width
                            let y=abs(sin(Double(i)*13.34))*s.height
                            ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:CGFloat(i%9)+1,height:0.65)),with:.color(i%2==0 ? .black.opacity(0.11):.honey.opacity(0.09)))
                        }
                    }.clipShape(inner))
                    .overlay(inner.strokeBorder(.black.opacity(0.54),lineWidth:max(1,rim*0.17)))
                    .overlay(inner.inset(by:rim*0.3).strokeBorder(Color.honey.opacity(0.33),lineWidth:0.6))
                    .padding(rim)
                ForEach([0.24,0.76],id:\.self){ t in
                    Circle().fill(.black.opacity(0.8)).overlay(Circle().strokeBorder(Color.honey,lineWidth:0.6))
                        .frame(width:rim*0.72,height:rim*0.72).position(x:rim/2,y:h*t)
                }
            }
        }
    }
}
struct Stylus:View{
    var body:some View {
        Canvas {ctx,s in
            let w=s.width,h=s.height
            var p=Path()
            p.move(to:.init(x:0,y:h*0.5))
            for (x,y) in [(0.17,0.22),(0.82,0.27),(1.0,0.0),(1.0,1.0),(0.82,0.73),(0.17,0.78)] {
                p.addLine(to:.init(x:x*w,y:y*h))
            }
            p.closeSubpath()
            ctx.fill(p,with:.linearGradient(Gradient(colors:[.brown,.parchment,.honey,.brown,.black]),startPoint:.zero,endPoint:.init(x:0,y:h)))
            for x in [0.14,0.17,0.77,0.8] {
                ctx.fill(Path(CGRect(x:x*w,y:0.16*h,width:max(0.6,w*0.009),height:h*0.68)),with:.color(.wine))
            }
        }.shadow(color:.black.opacity(0.7),radius:0.6,y:1)
    }
}

struct Inscription:View {
    enum Context {
        case tile(TileContext)
        case popup(PopupContext)
    }
    let context: Context
    let lines:[String]
    let font:CGFloat
    let trigger:String
    var sampleStep:Double {
        let example:String?
        switch context {
        case .tile(let c): example = c.isPreview ? c.previewExample:nil
        case .popup(let c): example = c.isPreview ? c.previewExample:nil
        }
        return example=="Smoothing" ? 6 : example=="Writing" ? 15.5 : 24
    }
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var prior:[String]=[]
    @State private var start: Date?
    var body: some View {
        Group {
            if let start, !reduced {
                switch context {
                case .tile(let c):
                    DMAnimation(c, fps: 30) { _ in frame(step: phase(start)) }
                case .popup(let c):
                    DMAnimation(c, fps: 30) { _ in frame(step: phase(start)) }
                }
            } else {
                frame(step: sampleStep)
            }
        }
        .task(id: trigger) {
            guard !prior.isEmpty, !reduced else {
                prior = lines
                start = nil
                return
            }
            start = Date()
            do { try await Task.sleep(for: .milliseconds(800)) } catch { return }
            guard !Task.isCancelled else { return }
            prior = lines
            start = nil
        }
    }

    private func phase(_ start: Date) -> Double {
        min(24, max(0, Date().timeIntervalSince(start) * 30))
    }

    private func frame(step: Double) -> some View {
        Canvas { ctx, size in
            let smoothing = step < 10
            let moving = step < 24
            let text = smoothing && !prior.isEmpty ? prior : lines
            guard !text.isEmpty else { return }
            let w = size.width, h = size.height
            let small = w < 38 && h < 26
            let thickness = min(11,max(2,h*0.11))
            let bounds = CGRect(x:0,y:0,width:w-(small ? 3:0),height:h-(small ? 0:thickness+2))
            let row = (bounds.height-1) / CGFloat(text.count)
            let position = (step-10)/14 * Double(text.count)
            let active = Int(floor(position))
            let sweep = w * step/10
            var contact = CGPoint(x:sweep,y:bounds.midY)
            for (i,line) in text.enumerated() {
                if !smoothing && i > active && moving { continue }
                let area = CGRect(x:bounds.minX,y:0.75+CGFloat(i)*row,width:bounds.width,height:row)
                let cut = WaxCut(line,area:area,font:small && i==0 ? font+2:font)
                var layer = ctx
                if smoothing {
                    layer.clip(to:Path(CGRect(x:sweep,y:0,width:w-sweep,height:h)))
                } else if moving && i == active {
                    contact = cut.contact(position-Double(i))
                    layer.clip(to:Path(CGRect(x:0,y:0,width:contact.x,height:h)))
                }
                cut.draw(in:&layer)
            }
            if smoothing {
                let band = CGRect(x:0,y:1,width:sweep,height:max(1,bounds.height-2))
                ctx.fill(Path(band),with:.linearGradient(Gradient(colors:[.honey.opacity(0.035),.honey.opacity(0.24)]),startPoint:.zero,endPoint:CGPoint(x:sweep,y:0)))
                for i in 1...7 {
                    let y = band.height*CGFloat(i)/8
                    ctx.fill(Path(ellipseIn:CGRect(x:sweep*0.14,y:y,width:sweep*0.86,height:0.65)),with:.color(.parchment.opacity(0.18)))
                }
            }
            guard let pen = ctx.resolveSymbol(id:0) else {return}
            if !moving {
                ctx.translateBy(x:small ? w-1.3:w/2,y:small ? h/2:h-thickness/2-1)
                if small {ctx.rotate(by:.degrees(90))}
                let length = small ? h*0.81:min(w*0.66,h*2.4)
                ctx.draw(pen,in:CGRect(x:-length/2,y:-thickness/2,width:length,height:thickness))
                return
            }
            if !smoothing {
                for i in 1...5 {
                    let t = CGFloat(i)
                    let r = min(1.6,h*0.03)*(1+t/10)
                    let x = contact.x-r*t*1.5
                    let y = contact.y+sin(t*4+step)*r*2
                    if x>1 && y>1 && y+r<h {
                        ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:r*1.4,height:r)),with:.color(i%2==0 ? .honey:.parchment))
                    }
                }
            }
            // Both tool ends are anchored at the exact cut coordinate.
            let turn = min(1,max(0,(contact.x/max(1,w)-0.36)/0.28))
            let lean = smoothing ? 31 : 26+5*sin(step*2)
            let tilt = lean + (180-2*lean)*turn*turn*(3-2*turn)
            let room = max(1,h-contact.y-thickness*0.48)
            let length = min(w*0.34,h*1.16,room/sin(tilt * .pi/180))
            ctx.translateBy(x:contact.x,y:contact.y)
            ctx.rotate(by:.degrees(tilt))
            if smoothing {ctx.scaleBy(x:-1,y:1)}
            ctx.draw(pen,in:CGRect(x:smoothing ? -length:0,y:-thickness/2,width:length,height:thickness))
        } symbols: {
            ForEach([0],id:\.self) {_ in Stylus().frame(width:160,height:16)}
        }.accessibilityLabel(lines.joined(separator:" "))
    }
}

struct LeatherTie:View {
    var body:some View {
        ZStack {
            VStack(spacing:6) {
                ForEach(0..<2,id:\.self){_ in
                    Capsule().fill(.black).frame(width:23,height:9)
                        .overlay(Capsule().strokeBorder(Color.honey.opacity(0.6)))
                }
            }
            RoundedRectangle(cornerRadius:3)
                .fill(LinearGradient(colors:[.black,.brown,Color(red:0.34,green:0.13,blue:0.05),.black],startPoint:.leading,endPoint:.trailing))
                .frame(width:15,height:21)
                .overlay(RoundedRectangle(cornerRadius:3).inset(by:2).stroke(Color.honey.opacity(0.6),style:StrokeStyle(lineWidth:0.7,dash:[2,2])))
        }
    }
}

// Use the same outlines for engraving, measuring and finding the stylus tip.
struct WaxCut {
    let path:Path
    let box:CGRect
    private let letters:[Path]
    init(_ line:String,area:CGRect,font:CGFloat) {
        let face = CTFontCreateWithName("Baskerville-Bold" as CFString,100,nil)
        var raw = Path()
        var shapes = [Path]()
        var x:CGFloat = 0
        for (index,code) in line.utf16.enumerated() {
            var unit = code
            var glyph:CGGlyph = 0
            guard CTFontGetGlyphsForCharacters(face,&unit,&glyph,1) else {continue}
            if let outline = CTFontCreatePathForGlyph(face,glyph,nil) {
                let jitter = sin(Double(index)*4.2)
                let transform = CGAffineTransform(translationX:x,y:jitter*0.95).rotated(by:jitter*0.014)
                let shape = Path(outline).applying(transform)
                shapes.append(shape)
                raw.addPath(shape)
            }
            x += CTFontGetAdvancesForGlyphs(face,.horizontal,&glyph,nil,1)
        }
        let b = raw.boundingRect
        let sy = min(font/100,area.height*0.8/max(1,b.height))
        let sx = min(sy,max(1,area.width-2)/max(1,b.width))
        let scaleY = min(sy,sx*1.32)
        let fit = CGAffineTransform(translationX:area.midX,y:area.midY)
            .scaledBy(x:sx,y:-scaleY).translatedBy(x:-b.midX,y:-b.midY)
        letters = shapes.map { $0.applying(fit) }
        path = raw.applying(fit)
        box = path.boundingRect
    }

    func contact(_ fraction:Double)->CGPoint {
        let x = box.minX + fraction*box.width
        let aim = box.midY + sin(fraction*45)*box.height*0.42
        // Skip the space between letters and pick the nearest stroke on the reveal edge.
        for letter in letters {
            let rect = letter.boundingRect
            guard rect.maxX >= x else { continue }
            let center = min(rect.maxY,max(rect.minY,aim))
            for column in stride(from:max(x,rect.minX),to:rect.maxX,by:0.25) {
                for delta in stride(from:0.0,through:Double(rect.height),by:0.25) {
                    for y in [center+delta,center-delta] {
                        let point = CGPoint(x:column,y:y)
                        if letter.contains(point) {return point}
                    }
                }
            }
        }
        return CGPoint(x:box.maxX,y:box.midY)
    }

    func draw(in ctx:inout GraphicsContext) {
        let depth = min(1.45,max(0.38,box.height*0.063))
        let top = CGPoint(x:box.midX,y:box.minY)
        let bottom = CGPoint(x:box.midX,y:box.maxY)
        ctx.stroke(path,with:.color(.black.opacity(0.62)),lineWidth:depth*1.4)
        ctx.fill(path.offsetBy(dx:0,dy:depth*0.85),with:.color(.parchment))
        ctx.fill(path,with:.color(Color(red:0.16,green:0.022,blue:0.01)))
        ctx.clip(to:path)
        ctx.fill(path.offsetBy(dx:depth*0.22,dy:depth),with:.linearGradient(
            Gradient(colors:[Color(red:0.78,green:0.38,blue:0.18),.parchment,.honey,Color(red:0.94,green:0.58,blue:0.3),.parchment]),startPoint:top,endPoint:bottom))
        if box.height > 10 {
            for i in 1...Int(max(1,box.width/2)) {
                let x = box.minX+CGFloat(i)*2
                let y = box.midY+sin(CGFloat(i)*83)*box.height/2
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:depth*3,height:depth*0.65)),with:.color(.wine.opacity(0.22)))
            }
        }
    }
}
