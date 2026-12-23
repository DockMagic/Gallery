import DockMagicKit
import SwiftUI

private func ink(_ n:Int) -> Color {
    Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
}
struct SeaGlassSkin: DockSkin {
    let id = "sea-glass"
    let name = "Sea Glass"
    var colors: SkinColors {
        SkinColors(palette:.lagoon,hover:.clear,pressed:.clear,selected:.clear,
                   text:ink(0x062e48),secondaryText:ink(0x19465b),separator:ink(0x426369))
    }
    func background(_ c:SkinContext) -> some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let bar = CGRect(origin:.zero,size:s)
                g.fill(Path(bar),with:.linearGradient(Gradient(colors:[ink(0xfff4d8),ink(0xead5af),ink(0xfbeaca)]),startPoint:.zero,endPoint:CGPoint(x:0,y:s.height)))
                frost(&g,bar)
                let side = c.edge != .bottom
                let length = side ? s.height:s.width
                let breadth = side ? s.width:s.height
                if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                let order = [0,3,2,1,6,5,1,2,3,0,5,6,2,3,0,1,6,2,5]
                for (j,cell) in paving(length,breadth).enumerated() {
                    let p = worn(cell)
                    let r = p.boundingRect
                    let hue = order[j % order.count]
                    let (milk,tint,deep) = palette(hue)
                    let colors = hue == 2 ? [0x569be5,0x144ebd,0x082f88] : [milk,tint,deep]
                    g.fill(p,with:.linearGradient(Gradient(colors:colors.map(ink)),startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)))
                    var inset = g
                    inset.clip(to:p)
                    inset.stroke(p,with:.color(ink(deep).opacity(0.32)),lineWidth:7)
                    inset.stroke(p,with:.color(.white.opacity(0.47)),lineWidth:4)
                    frost(&inset,r)
                    g.stroke(p,with:.color(ink(0xffedcc)),style:StrokeStyle(lineWidth:1.7,lineJoin:.round))
                }
            }
            ForEach(Array(c.tiles.indices),id:\.self) { i in
                let r = c.tiles[i]
                let side = c.edge != .bottom
                let square = abs(r.width-r.height) < 2
                let w = r.width + (square ? (side ? 2:5) : side ? -3:4)
                let h = r.height + (square ? (side ? 2:4) : side ? -1:-3)
                Pane(i:i,hover:c.hoveredIndex==i,press:c.pressedIndex==i,context:c,side:side)
                    .frame(width:w+10,height:h+10).position(x:r.midX,y:r.midY)
            }
            if let r = c.addButton { button(r,0,c.hoveredControl == .add,c.pressedControl == .add) }
            if let r = c.settingsButton { button(r,2,c.hoveredControl == .settings,c.pressedControl == .settings) }
            if let r = c.pinButton { button(r,3,c.hoveredControl == .pin,c.pressedControl == .pin) }
        }.frame(width:c.size.width,height:c.size.height)
    }
    private func button(_ r:CGRect,_ i:Int,_ hover:Bool,_ press:Bool)->some View {
        Pane(i:i,hover:hover,press:press,context:nil,side:false)
            .frame(width:r.width+10,height:r.height+10).position(x:r.midX,y:r.midY)
    }
}

struct Drift {
    var seed:UInt64
    mutating func next()->CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40)/16777216
    }
}
private let dust:CGImage? = {
    var rng = Drift(seed:81)
    var bytes = [UInt8]()
    for _ in 0..<(256*256) {
        let v = rng.next()
        let a = UInt8(abs(v-0.5)*(v>0.5 ? 128:50))
        let c:UInt8 = v>0.5 ? a:0
        bytes.append(contentsOf:[c,c,c,a])
    }
    guard let data = CGDataProvider(data:Data(bytes) as CFData) else { return nil }
    return CGImage(width:256,height:256,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:1024,
                   space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                   provider:data,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
}()
private func frost(_ g:inout GraphicsContext,_ r:CGRect) {
    guard let dust else { return }
    let image = Image(decorative:dust,scale:1.35)
    g.fill(Path(r),with:.tiledImage(image))
}
private func palette(_ i:Int)->(Int,Int,Int) {
    switch i%8 {
    case 2: return (0xc5e5ff,0x508ce2,0x103f9c)
    case 3,6: return (0xd6f6cd,0x69c49a,0x13795e)
    case 0,5: return (0xc1f5e7,0x50c7b6,0x007e84)
    default: return (0xbceff0,0x42bbce,0x006194)
    }
}

// Four independently worn shoulders with a slight bow along each fracture.
func shard(_ r:CGRect,_ i:Int,rounding:CGFloat = 0)->Path {
    var gen = Drift(seed:UInt64(i+7)*813)
    let v = min(r.width,r.height)
    let q = r.insetBy(dx:v*0.045,dy:v*0.045)
    let corners = [CGPoint(x:q.minX,y:q.minY),CGPoint(x:q.maxX,y:q.minY),
                   CGPoint(x:q.maxX,y:q.maxY),CGPoint(x:q.minX,y:q.maxY)]
    var p = Path()
    var first = CGPoint.zero
    for k in 0..<4 {
        let a = corners[k], b = corners[(k+1)%4]
        let dx:CGFloat = [1,0,-1,0][k], dy:CGFloat = [0,1,0,-1][k]
        let radii:[CGFloat] = [0.53,0.16,0.39,0.25]
        let stretch:CGFloat = dx != 0 && r.width > r.height*1.45 ? 1.06:1
        let m = v*stretch*(radii[(i+k)%4]+rounding+gen.next()*0.04)
        let n = v*stretch*(radii[(i+k+1)%4]+rounding+gen.next()*0.04)
        let start = CGPoint(x:a.x+dx*m,y:a.y+dy*m)
        let end = CGPoint(x:b.x-dx*n,y:b.y-dy*n)
        if k==0 { first = start; p.move(to:start) } else { p.addQuadCurve(to:start,control:a) }
        let rise = v*(0.025+gen.next()*0.063)
        let f = 0.28+gen.next()*0.44
        p.addQuadCurve(to:end,control:CGPoint(x:start.x+(end.x-start.x)*f+dy*rise,y:start.y+(end.y-start.y)*f-dx*rise))
    }
    p.addQuadCurve(to:first,control:corners[0])
    p.closeSubpath()
    return p
}

func fronts(_ time:Double)->(CGFloat,CGFloat) {
    (min(1,max(0,time/1.2)),min(1,max(0,(time-1.2)/1.6)))
}
private struct Pane:View {
    let i:Int, hover:Bool, press:Bool, context:SkinContext?, side:Bool
    private var visible:Bool { context?.dockVisible ?? true }
    private var preview:Bool { context?.isPreview ?? true }
    private var canAnimate:Bool { visible && !preview && !reduce }
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start:Date?
    var body:some View {
        ZStack {
            Canvas { g,s in
                let r = CGRect(origin:.zero,size:s).insetBy(dx:5,dy:5)
                let p = shard(r,i)
                g.stroke(p,with:.color(ink(0xfbeac7)),lineWidth:min(3.4,r.height*0.1))
                g.drawLayer { shadow in
                    shadow.addFilter(.shadow(color:ink(0x553913).opacity(0.55),radius:1.5,x:0.6,y:1.5))
                    shadow.fill(p,with:.color(ink(palette(i).1)))
                }
                g.clip(to:p)
                glass(&g,r,false,0)
                frost(&g,r)
            }
            if press || (hover && (preview || reduce)) {
                film(press ? 1.2 : preview ? 0.76:1.2)
            } else if let start, let context, canAnimate {
                DMAnimation(context, fps:30) { _ in
                    film(Date.now.timeIntervalSince(start))
                }
            }
        }
        .onChange(of:canAnimate && hover,initial:true) { _,active in
            if active { start = Date() }
        }
        .onChange(of:canAnimate) { _,allowed in if !allowed { start = nil } }
        .task(id:start) {
            guard start != nil else { return }
            do { try await Task.sleep(for:.milliseconds(2800)) } catch { return }
            start = nil
        }
    }
    func film(_ t:Double)->some View {
        Canvas { g,s in
            let r = CGRect(origin:.zero,size:s).insetBy(dx:5,dy:5)
            let (head,tail) = fronts(t)
            let d = min(17,r.width*0.2,r.height*0.26)
            func x(_ f:CGFloat)->CGFloat { r.minX-d+f*(r.width+2*d) }
            func wave(_ f:CGFloat)->Path {
                let a = x(f)
                var p = Path()
                p.move(to:CGPoint(x:-20,y:r.minY))
                p.addLine(to:CGPoint(x:a+d,y:r.minY))
                p.addCurve(to:CGPoint(x:a-d,y:r.maxY),control1:CGPoint(x:a-d*0.8,y:r.minY+r.height*0.25),control2:CGPoint(x:a+d*0.8,y:r.maxY-r.height*0.25))
                p.addLine(to:CGPoint(x:-20,y:r.maxY))
                p.closeSubpath()
                return p
            }
            g.clip(to:shard(r,i))
            g.clip(to:wave(head))
            g.clip(to:wave(tail),style:FillStyle(),options:.inverse)
            glass(&g,r,true,press || reduce ? r.midX:x(head)-d*1.35+tail*d*1.35)
        }
    }
    func glass(_ g:inout GraphicsContext,_ r:CGRect,_ wet:Bool,_ glint:CGFloat) {
        let (milk,tint,deep) = palette(i)
        let h = min(r.width,r.height)
        
        let wide = r.width > 1.45*r.height
        let square = abs(r.width-r.height) < 3 && h > 32
        let depth = min(h*0.23,side ? 14:12)
        let dx:CGFloat = square ? 5 : wide ? 3.6:depth
        let dy:CGFloat = square ? 5 : side ? min(depth,10):depth
        let aqua = [0x7ee7d9,0x74e1ea,0x91d9ff,0x95e8cb,0x74e1ea,0x7ee7d9,0x95e8cb,0x74e1ea][i%8]
        let face = wet ? aqua:milk
        let a = CGPoint(x:r.midX,y:r.minY), b = CGPoint(x:r.midX,y:r.maxY)
        // The first coat is opaque so all the grain disappears under the water.
        let top = wet ? tint:0xf3fffa
        let bottom = wet ? deep:tint
        g.fill(Path(r),with:.linearGradient(Gradient(colors:[ink(top),ink(wet ? deep:tint),ink(bottom)]),startPoint:a,endPoint:b))
        for k in 1...16 {
            let f = CGFloat(k)/16
            let p = shard(r.insetBy(dx:dx*f,dy:dy*f),i,rounding:f*(square ? 0.064:0.035))
            let alpha = k == 16 ? 1.0 : 0.05+0.32*Double(f)
            g.fill(p,with:.color(ink(face).opacity(alpha)))
        }
        if wet {
            let w = min(11,h*0.18)
            let start = CGPoint(x:glint-w,y:r.midY-w*min(0.38,1.9*r.width*0.2/r.height))
            let end = CGPoint(x:glint+w,y:r.midY+w*min(0.38,1.9*r.width*0.2/r.height))
            let sheen = Gradient(colors:[.clear,.white.opacity(0.07),.white.opacity(0.38),.white.opacity(0.07),.clear])
            g.fill(Path(r),with:.linearGradient(sheen,startPoint:start,endPoint:end))
        }
    }
}
