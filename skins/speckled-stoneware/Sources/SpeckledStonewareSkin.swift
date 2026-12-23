import DockMagicKit
import SwiftUI

private func tone(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}

struct SpeckledStonewareSkin: DockSkin {
    let id = "speckled-stoneware"
    let name = "Speckled Stoneware"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: tone(0x985231).opacity(0.08),
                   text: tone(0x321b11), secondaryText: tone(0x54301d), separator: tone(0x815338))
    }
    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        let scale = min(2, max(0.85, (side ? c.size.width : c.size.height)/48))
        return ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let r = CGRect(origin: .zero, size: size)
                wash(&g, Path(r), r, [0xd49765,0xa85631,0x68351f])
                let slab = r.insetBy(dx: side ? 1.6*scale : 0, dy: 0)
                let top = CGRect(x: slab.minX,y: -2,width: slab.width,height: slab.height+2-3.6*scale)
                let surface = hand(top, 10, 2, 1.6)
                if side {
                    g.fill(surface,with:.linearGradient(Gradient(colors:[0xf8dfbb,0xe3c6a0,0xf3dbbc,0xd9b28a].map(tone)),startPoint:.zero,endPoint:CGPoint(x:size.width,y:0)))
                } else {
                    wash(&g,surface,top,[0xfff1d5,0xe3c6a0,0xd6b48c,0xf0d6b4,0xb88359])
                }
                var clay = g
                clay.clip(to: surface)
                iron(&clay,r,side ? scale : 1,321)
                func button(_ box: CGRect?, _ lit: Bool, _ down: Bool) {
                    guard let b = box else { return }
                    let d = min(b.width,b.height)
                    let seat = CGRect(x:b.midX-d/2,y:b.midY-d/2,width:d,height:d).insetBy(dx:-0.7,dy:-0.7)
                    wash(&g,Path(ellipseIn:seat),seat,[0x885031,0xc28250,0xffebc9])
                    let well = seat.insetBy(dx:1.7,dy:1.7)
                    wash(&g,Path(ellipseIn:well),well,[down ? 0xc89d76 : lit ? 0xebb36a : 0xe4c5a0,0xfff5dd])
                }
                button(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
                button(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
                button(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = c.tiles[i]
                Dish(c:c,index:i,side:side,s:scale,hot:c.hoveredIndex == i || c.pressedIndex == i)
                    .frame(width:r.width,height:r.height).position(x:r.midX,y:r.midY)
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
}

private func wash(_ g: inout GraphicsContext,_ p: Path,_ r: CGRect,_ colors: [Int]) {
    g.fill(p,with:.linearGradient(Gradient(colors:colors.map(tone)),startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
}

// Each side bows independently, with slightly different shoulders.
private func hand(_ rect: CGRect,_ radius: CGFloat,_ seed: Int,_ wobble: CGFloat) -> Path {
    let a = min(radius,min(rect.width,rect.height)*0.47)
    var p = Path()
    let corners = [CGPoint(x:rect.minX,y:rect.minY),CGPoint(x:rect.maxX,y:rect.minY),
                   CGPoint(x:rect.maxX,y:rect.maxY),CGPoint(x:rect.minX,y:rect.maxY)]
    for i in 0..<4 {
        let b = corners[i], e = corners[(i+1)%4]
        let dx = (e.x-b.x)/rect.width, dy = (e.y-b.y)/rect.height
        let phase = CGFloat(seed*17+i*23)
        let w = wobble*sin(phase)
        let len = abs(e.x-b.x)+abs(e.y-b.y)
        func pt(_ t: CGFloat,_ offset: CGFloat = 0) -> CGPoint {
            CGPoint(x:b.x+dx*t-dy*offset,y:b.y+dy*t+dx*offset)
        }
        let start = pt(a*(0.94+0.11*cos(phase)))
        if i == 0 { p.move(to:start) } else { p.addQuadCurve(to:start,control:b) }
        p.addCurve(to:pt(len-a),control1:pt(len*0.31,w),control2:pt(len*0.69,-wobble*cos(phase)))
    }
    p.addQuadCurve(to:CGPoint(x:rect.minX+a*(0.94+0.11*cos(CGFloat(seed*17))),y:rect.minY),control:corners[0])
    p.closeSubpath()
    return p
}

struct Scatter {
    var state: UInt64
    mutating func unit() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1
        return CGFloat(state >> 40)/16777216
    }
    mutating func diameter() -> CGFloat {
        unit() < 0.035 ? 3 : 0.8 + 1.2*unit()
    }
}

private func iron(_ g: inout GraphicsContext,_ r: CGRect,_ s: CGFloat,_ seed: Int, frame: Bool = false) {
    var random = Scatter(state: UInt64(seed+47))
    let pitch = (frame ? 2.25 : 4.35)*s
    let columns = max(1,Int(ceil(r.width/pitch)))
    let rows = max(1,Int(ceil(r.height/pitch)))
    let dx = r.width/CGFloat(columns), dy = r.height/CGFloat(rows)
    var dots = [Path(), Path(), Path()]
    for row in 0..<rows {
        for col in 0..<columns {
            if frame && min(row,rows-row-1,col,columns-col-1) > 2 { continue }
            let x = r.minX+(CGFloat(col)+0.16+0.68*random.unit())*dx
            let y = r.minY+(CGFloat(row)+0.16+0.68*random.unit())*dy
            let d = (frame ? 0.48+0.86*random.unit() : random.diameter())*s
            let shade = Int(random.unit()*3)
            dots[shade].addEllipse(in:CGRect(x:x-d/2,y:y-d/2,width:d,height:d))
        }
    }
    for i in dots.indices {
        let ink = frame && i == 0 ? tone(0xffdeb2) : tone(0x482413)
        g.fill(dots[i],with:.color(ink.opacity((frame ? 0.24 : 0.44)+Double(i)*(frame ? 0.09 : 0.21))))
    }
}

struct Rock {
    static func lift(_ t: CGFloat,_ width: CGFloat,_ s: CGFloat) -> CGFloat {
        let reach = min(2.65*s,1.24*s+width*0.009)
        return reach*sin(2*CGFloat.pi*t)*(1.19-0.86*t)
    }
}

private struct Dish: View {
    let c: SkinContext
    let index: Int
    let side: Bool
    let s: CGFloat
    let hot: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start: Date?
    @State private var from: CGFloat = 0
    @State private var target: CGFloat = 0
    func value() -> CGFloat {
        guard let start else { return target }
        let t = min(1,max(0,-start.timeIntervalSinceNow/1.18))
        return from+(target-from)*t*t*(3-2*t)
    }
    var body: some View {
        Group {
            if start != nil && !reduce && !c.isPreview {
                DMAnimation(c,fps:20) { _ in face(value()) }
            } else { face(hot ? (c.isPreview ? 0.71 : 1) : 0) }
        }
        .onAppear { target = hot ? 1 : 0 }
        .onChange(of:hot) { _, active in
            from = value()
            target = active ? 1 : 0
            start = reduce || c.isPreview ? nil : Date()
        }
        .task(id:start) {
            guard start != nil else { return }
            do { try await Task.sleep(for:.milliseconds(1210)) } catch { return }
            start = nil
        }
    }
    func face(_ t: CGFloat) -> some View {
        Canvas { g, size in
            let down = c.pressedIndex == index
            let wide = !side && size.width > size.height*1.4
            let r = CGRect(origin:.zero,size:size).insetBy(dx:(wide ? -1.85 : side ? 0.6 : 0.3)*s,dy:0.3*s)
            let a = min(13*s,r.height*0.32)
            let tilt = reduce ? 0 : Rock.lift(t,r.width,s)
            g.translateBy(x:r.midX,y:r.midY+(down && !reduce ? 1.25*s : 0))
            g.rotate(by:.radians(Double(2*tilt/r.width)))
            g.translateBy(x:-r.midX,y:-r.midY)
            let rim = hand(r,a,index,1.65*s)
            for i in 1...4 {
                var shadow = g
                let depth = CGFloat(i)/4
                shadow.translateBy(x:r.midX-tilt*0.48*depth+0.45*s,y:r.midY+depth*(down ? 0.9 : 2.45)*s)
                shadow.rotate(by:.radians(-1.55*tilt*depth/r.width))
                shadow.translateBy(x:-r.midX,y:-r.midY)
                shadow.fill(rim,with:.color(tone(0x421e10).opacity(0.19)))
            }
            wash(&g,rim,r,[0xffce98,0xcd8451,0xb6693e,0xb26538,0x934727])
            var grit = g
            grit.clip(to:rim)
            iron(&grit,r,s,index+81,frame:true)
            let inner = r.insetBy(dx:(wide ? 2.10 : side ? 3.9 : 2.8)*s,dy:(side ? 3.4 : 2.7)*s)
            let bowl = hand(inner,a*0.82,index+1,1.55*s)
            g.clip(to:bowl)
            g.fill(bowl,with:.linearGradient(Gradient(stops:[
                .init(color:tone(0xad7752),location:0),.init(color:tone(0xecd4b4),location:0.09),
                .init(color:tone(0xffefd6),location:0.29),.init(color:tone(0xfff4df),location:0.82),
                .init(color:tone(0xfffbed),location:0.97),.init(color:tone(0xe3b786),location:1)
            ]),startPoint:CGPoint(x:0,y:inner.minY),endPoint:CGPoint(x:0,y:inner.maxY)))
            let wall = min(inner.width*0.23,6*s)
            for x in [inner.minX,inner.maxX] {
                let end = x == inner.minX ? x+wall : x-wall
                g.fill(bowl,with:.linearGradient(Gradient(colors:[tone(0x93532e).opacity(wide ? 0.19 : 0.39),.clear]),startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:end,y:0)))
            }
            if down { g.fill(bowl,with:.color(tone(0x975121).opacity(0.14))) }
            if t > 0 {
                let wet = 1-(1-t)*(1-t)
                g.opacity = wet
                let right = CGPoint(x:inner.maxX,y:inner.midY)
                let spread = inner.width*(0.32+0.41*wet)
                let honey = Gradient(colors:[
                    tone(0xeeb455).opacity(0),tone(0xffdf95).opacity(0.29),
                    tone(0xf7bd60).opacity(0.54),tone(0xd58a30).opacity(0.70)
                ])
                g.fill(bowl,with:.linearGradient(honey,startPoint:CGPoint(x:right.x-spread,y:right.y),endPoint:right))
                let foot = CGPoint(x:right.x-inner.width*0.16,y:inner.maxY)
                g.fill(bowl,with:.radialGradient(Gradient(colors:[tone(0xbe691f).opacity(0.27),tone(0xbe691f).opacity(0)]),center:foot,startRadius:0,endRadius:inner.height*0.85))

                // Trace the actual wall so the reflection follows its irregular curve.
                let inset = 2.8*s
                let reflection = hand(inner.insetBy(dx:inset,dy:inset),a*0.82-inset,index+1,1.55*s)
                let corner = CGPoint(x:inner.maxX-7*s,y:inner.minY+3*s)
                let light = Gradient(stops:[
                    .init(color:.white,location:0),
                    .init(color:.white.opacity(0.96),location:0.46),
                    .init(color:.white.opacity(0),location:1)
                ])
                g.stroke(reflection,with:.radialGradient(light,center:corner,startRadius:0,endRadius:min(inner.width*0.52,inner.height*0.72)),lineWidth:2.15*s)
            }
        }
    }
}
