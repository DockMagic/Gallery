import SwiftUI
import DockMagicKit

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}
struct ThermalBlanketSkin: DockSkin {
    let id = "thermal-blanket"
    let name = "Thermal Blanket"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: ink(0xb25300).opacity(0.09),
                   text: ink(0x2b1609), secondaryText: ink(0x52301a), separator: ink(0x643509))
    }
    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        ZStack(alignment: .topLeading) {
            Canvas { g,s in blanket(&g,s,side) }
            DMAnimation(c, fps: 6) { time in
                Canvas { g,s in
                    let length = side ? s.height : s.width
                    if side { g.rotate(by: .degrees(90)); g.translateBy(x: 0,y: -s.width) }
                    let x = length * (0.5 + 0.55 * sin(time * 0.039))
                    let b = CGRect(x: 3,y: 3,width: length-6,height: (side ? s.width : s.height)-6)
                    g.fill(Path(b),with: .linearGradient(Gradient(colors: [.clear,.white.opacity(0.34),.clear]),startPoint: CGPoint(x:x-94,y:0),endPoint: CGPoint(x:x+94,y:55)))
                }
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = c.tiles[i]
                let down = c.pressedIndex == i
                let hot = c.hoveredIndex == i
                let lift: CGFloat = down ? -0.42 : (hot ? (c.isPreview ? 0.68 : 1) : 0)
                Cushion(lift: lift, index:i, side:side)
                    .frame(width:r.width,height:r.height)
                    .position(x:r.midX,y:r.midY)
                    .animation(c.isPreview || reduced ? nil : .easeInOut(duration:down ? 0.1 : 0.42),value:lift)
            }
            Canvas { g,_ in
                for r in [c.pinButton,c.settingsButton,c.addButton].compactMap({$0}) {
                    patch(&g,r)
                }
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
    @Environment(\.accessibilityReduceMotion) private var reduced
}

private struct Dice {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 32)/4294967296
    }
}
private func strip(_ a:CGPoint,_ b:CGPoint,_ colors:[Int]) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map(ink)),startPoint:a,endPoint:b)
}
private func polygon(_ pts:[CGPoint]) -> Path {
    Path { p in p.addLines(pts); p.closeSubpath() }
}
func quiltCount(_ span:CGFloat) -> Int { span > 138 ? 4 : 3 }

// Fold the two faces away from a shared, broken ridge.
private func ridge(_ context:GraphicsContext,_ start:CGPoint,_ knee:CGPoint,_ end:CGPoint,_ breadth:CGFloat) {
    for (a,b) in [(start,knee),(knee,end)] {
        let slope = (b.x-a.x)/max(1,b.y-a.y)
        for sign:CGFloat in [-1,1] {
            let dx = sign*breadth
            let edge = polygon([a,b,CGPoint(x:b.x+dx,y:b.y),CGPoint(x:a.x+dx,y:a.y)])
            let color = ink(sign<0 ? 0x7d3100 : 0xfff9b6)
            let grad = Gradient(colors:[color.opacity(0.98),color.opacity(0.54),.clear])
            let run = dx/(1+slope*slope)
            context.fill(edge,with:.linearGradient(grad,startPoint:a,endPoint:CGPoint(x:a.x+run,y:a.y-run*slope)))
        }
    }
}

private func tapeTab(_ context:GraphicsContext, at point:CGPoint, angle:Double, width:CGFloat, length:CGFloat, seed:UInt64) {
    var d = Dice(seed:seed)
    var g = context
    g.translateBy(x:point.x,y:point.y)
    g.rotate(by:.degrees(angle))
    var points = [CGPoint(x:-width/2,y:0),CGPoint(x:width/2,y:0)]
    for i in 0...10 {
        points.append(CGPoint(x:width*(0.5-CGFloat(i)/10),y:length*(0.91+0.09*d.next())))
    }
    let tab = polygon(points)
    var shadow = g
    shadow.addFilter(.blur(radius:1))
    shadow.fill(tab.offsetBy(dx:0.55,dy:0.85),with:.color(ink(0x442000).opacity(0.55)))
    g.opacity = 0.96
    g.fill(tab,with:strip(.zero,CGPoint(x:width*0.28,y:length),[0x959da9,0xe8edf3,0xb7bfcb,0x9fa8b4]))
}

private func patch(_ g:inout GraphicsContext,_ r:CGRect) {
    let box = r.insetBy(dx:0.9,dy:1)
    let p = Path(roundedRect:box,cornerRadius:min(5,box.height*0.32))
    g.fill(p,with:strip(CGPoint(x:0,y:box.minY),CGPoint(x:0,y:box.maxY),
                        [0xd8a446,0xfff3c7,0xffe29a,0xc08836]))
    g.stroke(p,with:.color(ink(0x684118).opacity(0.8)),lineWidth:0.8)
    for sign:CGFloat in [-1,1] {
        let x = box.midX+sign*(box.width/2-2.2)
        let y = box.midY+sign*(box.height/2-2)
        tapeTab(g,at:CGPoint(x:x-1.9,y:y-1.9),angle:-46,width:min(8,box.width*0.52),length:5.5,seed:42)
    }
}
private func blanket(_ g:inout GraphicsContext,_ s:CGSize,_ side:Bool) {
    let w = side ? s.height : s.width
    let h = side ? s.width : s.height
    if side { g.rotate(by:.degrees(90)); g.translateBy(x:0,y:-h) }
    var d = Dice(seed:941)
    var rim = [CGPoint(x:0,y:5)]
    for k in 0..<2 {
        var x:CGFloat = 3
        while x < w-2 {
            let y = d.next()*2
            rim.append(CGPoint(x:k==0 ? x : w-x,y:k==0 ? y : h-y))
            x += 4+d.next()*14
        }
        rim.append(CGPoint(x:k==0 ? w : 0,y:k==0 ? 4 : h-4))
        rim.append(CGPoint(x:k==0 ? w : 0,y:k==0 ? h-4 : 4))
    }
    let outline = polygon(rim)
    g.clip(to:outline)
    g.fill(outline,with:.color(ink(0xc87804)))
    // Irregular intervals between broad bands of reflected light.
    var stops = [Gradient.Stop]()
    let slope:CGFloat = 0.58
    let extent = w+slope*h
    var x:CGFloat = 0
    while x < extent {
        let span = (0.9+1.25*d.next())*h
        let colors = [0x9b4800,0xf39b04,0xffdf56,0xfffac0,0xffc111,0xd87a00,0x8c3b00]
        let offsets:[CGFloat] = [0,0.09,0.26,0.34+0.15*d.next(),0.59,0.86,0.97]
        for (offset,color) in zip(offsets,colors) {
            let location = (x+offset*span)/extent
            if location<=1 { stops.append(.init(color:ink(color),location:location)) }
        }
        x += span
    }
    let run = extent/(1+slope*slope)
    g.fill(outline,with:.linearGradient(Gradient(stops:stops),startPoint:.zero,endPoint:CGPoint(x:run,y:run*slope)))
    x = 7
    while x<w {
        let peak = CGPoint(x:x+(d.next()-0.5)*h,y:h*(0.25+0.48*d.next()))
        let end = CGPoint(x:peak.x+(d.next()-0.5)*h*1.4,y:h)
        ridge(g,CGPoint(x:x,y:0),peak,end,h*(0.26+0.25*d.next()))
        x += h*(0.55+0.68*d.next())
    }
    ridge(g,CGPoint(x:w-58,y:0),CGPoint(x:w-40,y:h*0.42),CGPoint(x:w-53,y:h),h*0.32)
    ridge(g,CGPoint(x:w-16,y:0),CGPoint(x:w-32,y:h*0.55),CGPoint(x:w-9,y:h),h*0.27)
    ridge(g,CGPoint(x:25,y:0),CGPoint(x:5,y:h*0.44),CGPoint(x:26,y:h),h*0.23)
    g.stroke(outline,with:.color(ink(0x934300).opacity(0.38)),lineWidth:5)
    g.stroke(outline,with:.color(ink(0xffed8b)),lineWidth:3.5)
    g.stroke(outline,with:.color(ink(0x934300)),lineWidth:1.6)
    tapeTab(g,at:CGPoint(x:7,y:0),angle:3,width:10,length:19,seed:257)
    tapeTab(g,at:CGPoint(x:w-9,y:h),angle:185,width:10,length:20,seed:264)
    if w>160 {
        tapeTab(g,at:CGPoint(x:w-(side ? 30 : 47),y:0),angle:side ? 3 : -11,width:10,length:19,seed:82)
    }
}

func plate(_ size:CGSize,_ side:Bool,_ lift:CGFloat) -> CGRect {
    let long = size.width > size.height*1.55
    let dx:CGFloat = side ? 3.85 : long ? -2.95 : 1.6
    let dy: CGFloat = side ? 1.25 : size.width < size.height*1.15 ? 0.3 : 2.15
    return CGRect(origin:.zero,size:size).insetBy(dx:dx-(long ? 0 : lift*1.55),dy:dy-max(-0.3,lift*1.95))
}

func faceRect(_ size:CGSize,_ side:Bool,_ lift:CGFloat) -> CGRect {
    let t:CGFloat = side ? 3.9 : 3.25
    let wide = size.width > size.height*1.55
    return plate(size,side,lift).insetBy(dx:wide ? 1.45 : t,dy:t)
}

private struct Cushion: View, Animatable {
    var lift: CGFloat
    let index:Int
    let side:Bool
    var animatableData:CGFloat {
        get { lift }
        set { lift = newValue }
    }
    var body:some View {
        Canvas { g,size in
            let tile = CGSize(width:size.width-16,height:size.height-16)
            g.translateBy(x:8,y:8)
            let r = plate(tile,side,lift)
            let wide = tile.width > tile.height*1.55
            let t:CGFloat = side ? 3.9 : 3.25
            let outer = Path(roundedRect:r,cornerRadius:1.3)
            let inner = faceRect(tile,side,lift)
            let face = Path(roundedRect:inner,cornerRadius:2+max(0,lift)*4)
            g.fill(outer.offsetBy(dx:0,dy:1.2+lift),with:.color(ink(0x512100).opacity(0.7)))
            var tape = g
            tape.clip(to:outer)
            // Two end strips run beneath the diagonal cuts in the long strips.
            tape.fill(outer,with:.color(ink(0xd0cfc5)))
            for x in [r.minX,inner.maxX-4] {
                let band = CGRect(x:x,y:r.minY,width:inner.minX-r.minX+4,height:r.height)
                tape.fill(Path(band),with:strip(CGPoint(x:x,y:r.minY),CGPoint(x:x,y:r.maxY),
                                               [0x969da6,0xc9ced3,0xa3aab1]))
            }
            for sign:CGFloat in [-1,1] {
                let y = r.midY+sign*r.height/2
                let edge = y-sign*t
                let band = polygon([CGPoint(x:r.minX,y:y),CGPoint(x:r.maxX,y:y),
                                    CGPoint(x:r.maxX-t-2,y:edge),CGPoint(x:r.minX+t+2,y:edge)])
                tape.fill(band,with:strip(CGPoint(x:r.minX,y:y),CGPoint(x:r.maxX,y:edge),
                                           [0xbfc5ca,0xe1e3e3,0xc2c7cc]))
                tape.stroke(band,with:.color(ink(0x505761).opacity(0.52)),lineWidth:0.6)
            }
            g.stroke(outer,with:.color(ink(0x67421a).opacity(0.75)),lineWidth:0.65)
            g.fill(face,with:strip(CGPoint(x:0,y:inner.minY),CGPoint(x:0,y:inner.maxY),
                [0xe2b763,0xffedb9,0xfff2cd,0xffebbb,0xffdf96,0xd09e50]))
            var folds = g
            folds.clip(to:face)
            var d = Dice(seed:UInt64(index+37))
            let vertical = inner.height > inner.width
            let span = max(inner.width,inner.height)
            let depth = min(inner.width,inner.height)
            let count = quiltCount(span)
            let pitch = span/CGFloat(count)
            for sign:CGFloat in [-1,1] {
                var edge = folds
                edge.translateBy(x:inner.midX,y:inner.midY)
                if vertical { edge.rotate(by:.degrees(90)) }
                edge.scaleBy(x:1,y:sign)
                edge.translateBy(x:0,y:-depth/2)
                for j in 0..<count {
                    let x = -span/2+(CGFloat(j)+0.5)*pitch
                    let smooth = min(1,max(0,2*lift-abs(x)*2/span))
                    var puff = edge
                    puff.translateBy(x:x,y:1)
                    puff.opacity = 0.58*Double(1-smooth)
                    puff.scaleBy(x:pitch*0.65,y:7+2*d.next())
                    let bounds = Path(CGRect(x:-1,y:-1,width:2,height:2))
                    let glow = Gradient(colors:[.white.opacity(0.84),ink(0xfff5c8).opacity(0.55),.clear])
                    puff.fill(bounds,with:.radialGradient(glow,center:.zero,startRadius:0,endRadius:1))
                    if j>0 {
                        var valley = edge
                        valley.translateBy(x:x-pitch/2,y:0)
                        valley.opacity = puff.opacity
                        valley.scaleBy(x:min(6,pitch*0.22),y:7)
                        let shade = Gradient(colors:[ink(0x995310).opacity(0.47),.clear])
                        valley.fill(bounds,with:.radialGradient(shade,center:.zero,startRadius:0,endRadius:1))
                    }
                }
            }
            let seat = wide ? 2.05 : t*0.73
            for sx:CGFloat in [-1,1] {
                for sy:CGFloat in [-1,1] {
                    var corner = folds
                    corner.translateBy(x:r.midX-sx*(r.width/2-seat),y:r.midY-sy*(r.height/2-seat))
                    corner.scaleBy(x:sx,y:sy)
                    corner.opacity = 0.74*(1-max(0,2*Double(lift)-1))
                    for angle in [-72.0,-47,-22] {
                        var ray = corner
                        ray.rotate(by:.degrees(angle))
                        let tip = CGPoint(x:0,y:wide ? 6 : 9+2*d.next())
                        let line = polygon([CGPoint(x:-1.1,y:0),CGPoint(x:1.1,y:0),tip])
                        ray.fill(line,with:.linearGradient(Gradient(colors:[ink(0x8c4800),.clear]),startPoint:.zero,endPoint:tip))
                    }
                }
            }
            if lift>0 {
                var dome = folds
                dome.translateBy(x:inner.midX,y:inner.midY)
                dome.scaleBy(x:inner.width/2,y:inner.height/2)
                dome.opacity = lift
                dome.fill(Path(CGRect(x:-1,y:-1,width:2,height:2)),with:.radialGradient(Gradient(colors:[.white,ink(0xfff9cd),ink(0xffd060).opacity(0.36),.clear]),center:CGPoint(x:0,y:-0.2),startRadius:0,endRadius:1.5*lift))
            }
            if lift < 0 { g.fill(face, with:.color(ink(0xab5400).opacity(-lift*0.38))) }
            g.stroke(face,with:.color(ink(0x744417).opacity(0.58)),lineWidth:0.7)
            for x in [r.minX+seat,r.maxX-seat] {
                for y in [r.minY+seat,r.maxY-seat] {
                    let radius = wide ? 1.45 : t*0.45
                    let stud = Path(ellipseIn:CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius))
                    g.fill(stud,with:strip(CGPoint(x:x-1,y:y-radius),CGPoint(x:x+1,y:y+radius),[0xf0efe9,0xabaeb1]))
                    g.stroke(stud,with:.color(ink(0x453b32)),lineWidth:0.65)
                }
            }
        }.padding(-8)
    }
}
