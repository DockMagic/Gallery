import DockMagicKit
import SwiftUI

private func dye(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

struct SaddleLeatherSkin: DockSkin {
    let id = "saddle-leather"
    let name = "Saddle Leather"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .black.opacity(0.15),
                   text: dye(0xfff6dc), secondaryText: dye(0xffe5bd), separator: dye(0xffcd89))
    }
    func background(_ c: SkinContext) -> some View { Strap(c: c) }
}

enum Leather {
    // A broad reflection crosses the oiled surface, then stays off the bar.
    static func sheen(_ time: Double, length: CGFloat) -> CGFloat? {
        let phase = time.truncatingRemainder(dividingBy: 32)
        guard phase >= 0, phase < 12 else { return nil }
        return (length * 1.6) * phase / 12 - length * 0.3
    }

    static func railWidth(_ box: CGRect, pin: CGRect?) -> CGFloat {
        let weight = min(3.6,min(box.height,box.width)*0.26)
        guard let pin else { return weight }
        return min(weight,pin.minY-box.minY-0.5,box.maxY-pin.maxY-0.5)
    }

    static func buckle(_ b: CGRect, side: Bool, occupied: [CGRect]) -> CGRect {
        let room = occupied.map { side ? $0.minY : $0.minX }.min() ?? 24
        let depth = min(room, (side ? b.width : b.height)*0.65)
        return side ? CGRect(x:3,y:0.5,width:b.width-6,height:depth-1)
                    : CGRect(x:0.5,y:3,width:depth-1,height:b.height-6)
    }

    static let settle = 0.18
    static let release = 0.32
    static func outline(_ r: CGRect) -> Path {
        Path(roundedRect: r, cornerRadius: min(r.width,r.height)*0.23, style: .continuous)
    }
    static func gaps(_ frames: [CGRect], side: Bool) -> [CGRect] {
        let sorted = frames.sorted { side ? $0.minY < $1.minY : $0.minX < $1.minX }
        return zip(sorted, sorted.dropFirst()).compactMap { a,b in
            let d = side ? b.minY-a.maxY : b.minX-a.maxX
            let span = side ? min(a.maxX,b.maxX)-max(a.minX,b.minX) : min(a.maxY,b.maxY)-max(a.minY,b.minY)
            guard d >= 3.5, span >= 20 else { return nil }
            return side ? CGRect(x:max(a.minX,b.minX),y:a.maxY,width:span,height:d)
                        : CGRect(x:a.maxX,y:max(a.minY,b.minY),width:d,height:span)
        }
    }

    // A repeatable piece of hide, generated once. Broken ridges catch light along one lip.
    static let grain: CGImage = {
        let n = 384
        let ctx = CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:n*4,
                            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        var seed: UInt32 = 53
        func rand() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed >> 8)/16777216
        }
        ctx.setLineCap(.round)
        for _ in 0..<18500 {
            let x = rand()*384, y = rand()*384, len = 1+rand()*5
            let slope = (rand()-0.5)*4
            ctx.setLineWidth(0.6+rand()*1.4)
            for k in 0...1 {
                let v = y+CGFloat(k)
                ctx.setStrokeColor(gray:CGFloat(k),alpha:0.05+rand()*0.13)
                ctx.move(to:CGPoint(x:x,y:v))
                ctx.addQuadCurve(to:CGPoint(x:x+len,y:v+slope),control:CGPoint(x:x+len/2,y:v+slope/2+1))
                ctx.strokePath()
            }
        }
        return ctx.makeImage()!
    }()
}

private struct Strap: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let bounds = CGRect(origin:.zero,size:c.size)
        let side = c.edge != .bottom
        let buttons = [c.addButton,c.settingsButton,c.pinButton]
        let frames = c.tiles + buttons.compactMap { $0 }
        let blocked = frames + [c.separator].compactMap { $0 }
        let buckle = Leather.buckle(bounds,side:side,occupied:blocked.filter { $0 != c.pinButton })
        let radius = min(c.size.width,c.size.height)*0.29
        let lead = min(radius,side ? buckle.height*0.55 : buckle.width*0.8)
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let end = side ? CGPoint(x:s.width,y:0) : CGPoint(x:0,y:s.height)
                let tones = [0x783414,0xe59850,0xb6632c,0xc87537,0x9f4c20,0xe39349,0x64250f]
                g.fill(Path(bounds),with:.linearGradient(Gradient(colors:tones.map(dye)),startPoint:.zero,endPoint:end))
                let tile = Image(decorative:Leather.grain,scale:2)
                for x in stride(from:0,to:s.width,by:192) {
                    for y in stride(from:0,to:s.height,by:192) {
                        g.draw(tile,in:CGRect(x:x,y:y,width:192,height:192))
                    }
                }
            }
            if !reduce {
                DMAnimation(c, fps: 8) { t in
                    let length = side ? bounds.height : bounds.width
                    if let u = Leather.sheen(t,length:length) {
                        let spread = length * 0.22
                        let tilt = min(spread*0.4, 18)
                        let from = side ? CGPoint(x:0,y:u-spread) : CGPoint(x:u-spread,y:0)
                        let to = side ? CGPoint(x:tilt,y:u+spread) : CGPoint(x:u+spread,y:tilt)
                        Canvas { g,_ in
                            let oil = dye(0xffdf9e)
                            let light = [0.0,0.04,0.17,0.09,0.0].map { oil.opacity($0) }
                            g.fill(Path(bounds),with:.linearGradient(Gradient(colors:light),startPoint:from,endPoint:to))
                        }
                    }
                }
            }
            Canvas { g,_ in
                for r in frames {
                    let p = Leather.outline(r)
                    g.fill(p,with:.color(dye(0x301000).opacity(0.53)))
                    g.stroke(p,with:.color(dye(0x582004).opacity(0.6)),lineWidth:0.8)
                }

                for gap in Leather.gaps(c.tiles,side:side) where !blocked.contains(where:{$0.intersects(gap.insetBy(dx:0.1,dy:0.1))}) {
                    scroll(g,gap,side)
                }
                stitch(&g,bounds,side,side ? buckle.maxY : buckle.maxX)
                fittings(&g,bounds,blocked,side,buckle)
            }
            ForEach(frames.indices,id:\.self) { i in
                let r = frames[i]
                let down = c.pressedIndex == i || (i >= c.tiles.count && (
                    (r == c.addButton && c.pressedControl == .add) ||
                    (r == c.settingsButton && c.pressedControl == .settings) ||
                    (r == c.pinButton && c.pressedControl == .pin)))
                let active = down || c.hoveredIndex == i || (i >= c.tiles.count && (
                    (r == c.addButton && c.hoveredControl == .add) ||
                    (r == c.settingsButton && c.hoveredControl == .settings) ||
                    (r == c.pinButton && c.hoveredControl == .pin)))
                Burnish(down:down)
                    .frame(width:r.width,height:r.height)
                    .opacity(active ? 1 : 0)
                    .animation(reduce ? nil : .easeOut(duration:active ? Leather.settle : Leather.release),value:active)
                    .position(x:r.midX,y:r.midY)
            }
        }.frame(width:c.size.width,height:c.size.height)
         .clipShape(UnevenRoundedRectangle(topLeadingRadius:lead,bottomLeadingRadius:side ? radius : lead,
                                           bottomTrailingRadius:radius,topTrailingRadius:side ? lead : radius))
    }

    func stitch(_ g: inout GraphicsContext,_ b:CGRect,_ side:Bool,_ start:CGFloat) {
        let length = side ? b.height : b.width
        let width = side ? b.width : b.height
        for edge in [CGFloat(1),-1] {
            func point(_ u:CGFloat,_ v:CGFloat) -> CGPoint {
                let cross = edge > 0 ? v : width-v
                return side ? CGPoint(x:cross,y:u) : CGPoint(x:u,y:cross)
            }
            let n = max(1,Int((length-start-16)/7))
            let pitch = (length-start-16)/CGFloat(n)
            var seam = Path()
            for j in 0..<n {
                let u = start+2+CGFloat(j)*pitch
                seam.move(to:point(u+0.9,side ? 1.65 : 2.55))
                seam.addLine(to:point(u+pitch-1,side ? 1.15 : 1.95))
            }
            g.stroke(seam,with:.color(dye(0x501c08)),style:StrokeStyle(lineWidth:2.2,lineCap:.round))
            g.stroke(seam,with:.color(dye(0xffedc6)),style:StrokeStyle(lineWidth:1.25,lineCap:.round))
        }
    }

    func scroll(_ context:GraphicsContext,_ r:CGRect,_ side:Bool) {
        var g = context
        g.translateBy(x:r.midX,y:r.midY)
        let cross = min(9,min(r.width,r.height))
        let span = min(52,max(r.width,r.height))
        let unit = min((cross-0.85)/6,span/20)
        func p(_ x:CGFloat,_ y:CGFloat)->CGPoint {
            side ? CGPoint(x:y*span/40,y:x*unit) : CGPoint(x:x*unit,y:y*span/40)
        }
        var blossom = Path()
        var tendril = Path()
        for a in [CGFloat(-1),1] {
            // Paired lanceolate leaves and a central petal at each end of the flower.
            for sign in [CGFloat(-1),1] {
                blossom.move(to:p(0,0))
                blossom.addCurve(to:p(3*sign,7*a),control1:p(3*sign,a),control2:p(3*sign,3*a))
                blossom.addQuadCurve(to:p(0,0),control:p(0.5*sign,5*a))
            }
            blossom.move(to:p(0,2*a))
            blossom.addQuadCurve(to:p(0,10*a),control:p(-2.3,6*a))
            blossom.addQuadCurve(to:p(0,2*a),control:p(2.3,6*a))
            tendril.move(to:p(1.7*a,8*a))
            tendril.addCurve(to:p(-2*a,16*a),control1:p(2.5*a,12*a),control2:p(-2*a,11*a))
            tendril.addCurve(to:p(2*a,16*a),control1:p(-2*a,20*a),control2:p(2*a,20*a))
            tendril.addQuadCurve(to:p(0,15*a),control:p(2*a,13*a))
        }
        var lip = g
        lip.translateBy(x:side ? 0.65 : 0.45,y:side ? 0.45 : 0.8)
        let glint = GraphicsContext.Shading.color(dye(0xffd78c))
        let cut = GraphicsContext.Shading.color(dye(0x401202))
        lip.fill(blossom,with:glint)
        g.fill(blossom,with:cut)
        let line = StrokeStyle(lineWidth:min(1.65,unit*1.55),lineCap:.round)
        lip.stroke(tendril,with:glint,style:line)
        g.stroke(tendril,with:cut,style:line)
    }

    func fittings(_ g:inout GraphicsContext,_ b:CGRect,_ blocked:[CGRect],_ side:Bool,_ box:CGRect) {
        let weight = Leather.railWidth(box,pin:c.pinButton)
        if weight >= 0.9 {
            let rail = box.insetBy(dx:weight/2,dy:weight/2)
            let loop = Path(roundedRect:rail,cornerRadius:min(6,min(rail.width,rail.height)/2))
            let gold = [0x995415,0xffeb91,0xce8622,0xffdc65,0xfff6b0,0xa66011,0xf5c15a]
            let brass = GraphicsContext.Shading.linearGradient(Gradient(colors:gold.map(dye)),
                startPoint:box.origin,endPoint:CGPoint(x:box.maxX,y:box.maxY))
            func metal(_ path:Path,_ thickness:CGFloat) {
                g.stroke(path,with:.color(dye(0x351303)),style:StrokeStyle(lineWidth:thickness+1,lineCap:.round))
                g.stroke(path,with:brass,style:StrokeStyle(lineWidth:thickness,lineCap:.round))
                var lip = g
                lip.translateBy(x:-0.35,y:-0.45)
                lip.stroke(path,with:.color(dye(0xffefac).opacity(0.8)),lineWidth:0.65)
            }
            metal(loop,weight)
            let hinge = side ? min(c.pinButton?.minX ?? rail.midX,rail.midX)-3 : rail.maxX
            var tongue = Path()
            if side {
                tongue.move(to:CGPoint(x:hinge,y:rail.minY))
                tongue.addLine(to:CGPoint(x:hinge,y:rail.maxY))
                metal(tongue,weight*0.72)
                tongue = Path()
            }
            if !side {
                let pivot = rail.midY - rail.height*0.09
                tongue.move(to:CGPoint(x:rail.minX,y:pivot))
                tongue.addLine(to:CGPoint(x:rail.maxX,y:pivot))
                metal(tongue,weight)
                tongue = Path()
                tongue.move(to:CGPoint(x:rail.midX,y:pivot))
                tongue.addQuadCurve(to:CGPoint(x:rail.midX,y:rail.maxY),
                                    control:CGPoint(x:rail.midX+weight*0.65,y:rail.midY+rail.height*0.2))
            } else {
                tongue.move(to:CGPoint(x:hinge,y:rail.midY))
                tongue.addQuadCurve(to:CGPoint(x:rail.minX,y:rail.midY+1.5),
                                control:CGPoint(x:(hinge+rail.minX)/2,y:rail.midY-2))
            }
            metal(tongue,weight*0.85)
        }
        let tail = blocked.map { side ? $0.maxY : $0.maxX }.max() ?? (side ? b.height-10 : b.width-12)
        let room = (side ? b.height : b.width)-tail
        let d = min(6,room-2)
        guard d >= 3.5 else { return }
        for j in -1...1 {
            let offset = CGFloat(j)*(d+3)
            let x = side ? b.midX+offset : tail+room/2
            let y = side ? tail+room/2 : b.midY+offset
            let r = CGRect(x:x-d/2,y:y-d/2,width:d,height:d)
            g.fill(Path(ellipseIn:r.offsetBy(dx:0,dy:0.75)),with:.color(dye(0xffb666)))
            g.fill(Path(ellipseIn:r),with:.color(dye(0x361104)))
            g.fill(Path(ellipseIn:r.insetBy(dx:1,dy:1)),with:.color(dye(0x170904)))
        }
    }
}

private struct Burnish: View {
    let down:Bool
    var body: some View {
        Canvas { g,s in
            let r = CGRect(origin:.zero,size:s)
            let p = Leather.outline(r.insetBy(dx:0.8,dy:0.8))
            let shadow = dye(0x180501)
            let patina = dye(0x341002).opacity(down ? 0.94 : 0.65)
            g.fill(p,with:.linearGradient(Gradient(colors:[shadow,patina,patina,shadow.opacity(0.88)]),
                                          startPoint:.zero,endPoint:CGPoint(x:0,y:s.height)))
            g.stroke(p,with:.linearGradient(Gradient(colors:[dye(0x250901),dye(0x9b4816),dye(0xffbd65)]),startPoint:.zero,endPoint:CGPoint(x:0,y:s.height)),lineWidth:1.6)
            g.clip(to:p)
            g.stroke(p,with:.color(.black.opacity(0.32)),lineWidth:6)
            guard min(s.width,s.height) >= 28 else { return }
            // A tooling wheel leaves paired curved impressions in each corner.
            var tooling = Path()
            for x in [CGFloat(-1),1] {
                for y in [CGFloat(-1),1] {
                    func pt(_ a: CGFloat,_ b: CGFloat) -> CGPoint {
                        CGPoint(x:r.midX+x*(r.midX-a),y:r.midY+y*(r.midY-b))
                    }
                    tooling.move(to:pt(3,13))
                    tooling.addCurve(to:pt(13,3),control1:pt(3,5),control2:pt(5,3))
                    tooling.move(to:pt(6,6))
                    tooling.addQuadCurve(to:pt(17,3),control:pt(9,2))
                }
            }
            g.stroke(tooling,with:.color(dye(0xf2a858)),style:StrokeStyle(lineWidth:1.1,lineCap:.round))
        }
    }
}
