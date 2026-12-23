import DockMagicKit
import SwiftUI

struct ClayCourtSkin: DockSkin {
    let id = "clay-court"
    let name = "Clay Court"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 3) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .white.opacity(0.025), pressed: .black.opacity(0.16),
                   selected: .black.opacity(0.08), text: .white, secondaryText: .white, separator: .white.opacity(0.8))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let side = c.edge != .bottom
                let bounds = CGRect(origin: .zero, size: size)
                clay(&g, bounds, side)
                let span = side ? size.width : size.height
                windscreen(&g, c, side)
                for r in c.tiles {
                    tape(&g, r, side, span)
                }
                if let i = c.pressedIndex, c.tiles.indices.contains(i) {
                    g.fill(Path(c.tiles[i]), with:.color(.black.opacity(0.15)))
                }
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                let r = c.tiles[i]
                Sweep(c:c, side:c.edge != .bottom)
                    .frame(width:r.width+6,height:r.height+6)
                    .offset(x:r.minX-3,y:r.minY-3).id(i)
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
}

func rgb(_ hex:Int) -> Color {
    Color(red:Double(hex >> 16)/255,green:Double((hex >> 8)&255)/255,blue:Double(hex&255)/255)
}

struct Dust {
    var seed:UInt64 = 452
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40)/16777216
    }
}

func windscreen(_ g:inout GraphicsContext,_ c:SkinContext,_ side:Bool) {
    let w = c.size.width
    let h = c.size.height
    let span = side ? w : h
    let depth = min(15,span*0.17)
    var mesh = Path()
    // The hems open out into wider fabric panels beyond the service boxes.
    if side {
        let first = c.tiles.map(\.minY).min() ?? 0
        let last = c.tiles.map(\.maxY).max() ?? h
        mesh.addRect(CGRect(x:0,y:0,width:w,height:max(0,first-4)))
        mesh.addRect(CGRect(x:0,y:last+4,width:w,height:max(0,h-last-4)))
        for x in [CGFloat.zero,w-depth] {
            mesh.addRect(CGRect(x:x,y:0,width:depth,height:h))
        }
    } else {
        let last = c.tiles.map(\.maxX).max() ?? w
        mesh.addRect(CGRect(x:last+6,y:0,width:max(0,w-last-6),height:h))
        mesh.addRect(CGRect(x:0,y:h-0.85,width:w,height:0.85))
        mesh.addRect(CGRect(x:0,y:0,width:min(8,w),height:h))
    }
    g.drawLayer { cloth in
        cloth.clip(to:mesh)
        cloth.fill(mesh,with:.linearGradient(Gradient(colors:[rgb(0x0b674b),rgb(0x003f30),rgb(0x076047)]),
            startPoint:.zero,endPoint:CGPoint(x:side ? w : 0,y:side ? 0 : h)))
        for sign in [CGFloat(-1),1] {
            var threads = Path()
            let run = min(w,h)
            for i in stride(from:-run,through:max(w,h)+run,by:4) {
                if side {
                    threads.move(to:CGPoint(x:0,y:i))
                    threads.addLine(to:CGPoint(x:w,y:i+sign*w))
                    continue
                }
                threads.move(to:CGPoint(x:i,y:0))
                threads.addLine(to:CGPoint(x:i+sign*h,y:h))
            }
            cloth.stroke(threads,with:.color(.black.opacity(0.35)),lineWidth:1.45)
            cloth.stroke(threads.offsetBy(dx:1,dy:0),with:.color(rgb(0x72dfab).opacity(0.34)),lineWidth:0.83)
        }
        let blocked = c.occupied + [c.separator].compactMap { $0 }
        let radius = min(3.6,span*0.042)
        for x in [CGFloat(4.6),w-4.6] {
            for y in [CGFloat(4.6),h-4.6] {
                let hole = CGRect(x:x-radius,y:y-radius,width:radius*2,height:radius*2)
                guard !blocked.contains(where: { $0.intersects(hole) }) else { continue }
                cloth.fill(Path(ellipseIn:hole),with:.linearGradient(Gradient(colors:[.white,rgb(0x997f50),rgb(0xf8d998)]),startPoint:hole.origin,endPoint:CGPoint(x:x,y:y+radius)))
                cloth.fill(Path(ellipseIn:hole.insetBy(dx:1.6,dy:1.6)),with:.color(rgb(0x00271c)))
            }
        }
    }
}

func clay(_ g:inout GraphicsContext,_ rect:CGRect,_ side:Bool) {
    var rng = Dust()
    g.fill(Path(rect),with:.color(rgb(0xdd6936)))
    let span = side ? rect.width : rect.height
    let length = side ? rect.height : rect.width
    var d:CGFloat = 0
    while d < span {
        let w = 2.6 + rng.next()*2.5
        let band = side ? CGRect(x:d,y:0,width:w,height:length) : CGRect(x:0,y:d,width:length,height:w)
        g.fill(Path(band),with:.linearGradient(Gradient(colors:[.black.opacity(0.2),.clear,.white.opacity(0.19)]),
            startPoint:band.origin,endPoint:CGPoint(x:side ? band.maxX : 0,y:side ? 0 : band.maxY)))
        d += w
    }
    for _ in 0..<Int(span*1.6) {
        let d = rng.next()*span
        let a = rng.next()*length
        let len = 35+rng.next()*210
        let line = side ? CGRect(x:d,y:a,width:0.85,height:len) : CGRect(x:a,y:d,width:len,height:0.85)
        g.fill(Path(line),with:.color(rng.next() > 0.5 ? rgb(0xffcf91).opacity(0.17) : rgb(0x812509).opacity(0.14)))
    }
    if let grain = CourtGrain.image {
        g.fill(Path(rect),with:.tiledImage(Image(decorative:grain,scale:2)))
    }
}

enum CourtGrain {
    static let image: CGImage? = {
        let n = 384
        guard let bitmap = CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:n*4,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        var rng = Dust()
        for _ in 0..<23500 {
            let light = rng.next() > 0.5
            bitmap.setFillColor(red:light ? 1 : 0.25,green:light ? 0.73 : 0.06,blue:light ? 0.48 : 0.01,alpha:0.28)
            let s = 0.5+rng.next()*1.55
            bitmap.fill(CGRect(x:rng.next()*384,y:rng.next()*384,width:s,height:s))
        }
        return bitmap.makeImage()
    }()
}

func tape(_ g:inout GraphicsContext,_ r:CGRect,_ side:Bool,_ span:CGFloat) {
    let margin = min(side ? r.minX : r.minY,span - (side ? r.maxX : r.maxY))
    let along = side ? CGFloat(2.5) : 3.2
    let cross = max(0,min(margin*(side ? 0.82 : 0.52),side ? 6 : 4.5))
    let x = side ? cross : along
    let y = side ? along : cross
    let outer = r.insetBy(dx:-x,dy:-y)
    var ring = Path(outer)
    ring.addRect(r)
    g.fill(ring,with:.color(rgb(0x6a2211)),style:FillStyle(eoFill:true))
    var face = Path(outer)
    face.addRect(r.insetBy(dx:-0.12,dy:-0.25))
    g.fill(face,with:.linearGradient(Gradient(colors:[rgb(0xfffdf1),rgb(0xfffae9),rgb(0xf8efd9)]),
        startPoint:outer.origin,endPoint:CGPoint(x:outer.minX,y:outer.maxY)),style:FillStyle(eoFill:true))
    var dust = Dust(seed: UInt64(abs(r.midX+r.midY)*100))
    for _ in 0..<max(2,Int(r.width/55)) {
        let x = r.minX+r.width*dust.next()
        let y = dust.next() < 0.5 ? outer.minY+0.3 : outer.maxY-1.2
        g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:1.8,height:0.9)),with:.color(rgb(0xa34520).opacity(0.36)))
    }
    // Let the direction of the drag marks carry through the compacted clay.
    g.fill(Path(r),with:.color(rgb(0x862413).opacity(0.94)))
    let breadth = side ? r.width : r.height
    for offset in stride(from:CGFloat(0),to:breadth,by:8) {
        let band = side
            ? CGRect(x:r.minX+offset,y:r.minY,width:min(8,breadth-offset),height:r.height)
            : CGRect(x:r.minX,y:r.minY+offset,width:r.width,height:min(8,breadth-offset))
        let end = CGPoint(x:side ? band.maxX : band.minX,y:side ? band.minY : band.maxY)
        let marks = Gradient(colors:[rgb(0xff964f).opacity(offset == 0 ? 0.16 : 0.065),.clear,.black.opacity(0.055)])
        g.fill(Path(band),with:.linearGradient(marks,startPoint:band.origin,endPoint:end))
    }
    g.drawLayer { g in
        g.clip(to:Path(r))
        for offset in [CGFloat(1),2.4,4.5] {
            var lip = Path()
            lip.move(to:CGPoint(x:r.minX,y:r.maxY))
            lip.addLine(to:r.origin)
            lip.addLine(to:CGPoint(x:r.maxX,y:r.minY))
            g.stroke(lip,with:.color(.black.opacity(0.1)),lineWidth:offset*2)
        }
    }
    for a in [r.minX-x/2,r.maxX+x/2] {
        for b in [r.minY-y/2,r.maxY+y/2] {
            let center = CGPoint(x:a, y:side ? (b < r.midY ? r.minY-y : r.maxY+y) : b)
            let radius = min(1.12,x/2,y/2)
            let head = CGRect(x:center.x-radius,y:center.y-radius,width:2*radius,height:2*radius)
            g.fill(Path(ellipseIn:head),with:.color(rgb(0x867969)))
            g.fill(Path(ellipseIn:head.insetBy(dx:0.26,dy:0.26).offsetBy(dx:0,dy:-0.17)),with:.color(rgb(0xbfb6a4)))
        }
    }
}

func brushPosition(_ width:CGFloat, _ time:Double, preview:Bool) -> CGFloat {
    preview ? width*2/3 : (width+30)*progress(time)-15
}

func chalkPhase(_ time:Double, preview:Bool) -> CGFloat {
    preview ? 0.31 : (time-1.13)/1.37
}

func progress(_ t:Double) -> CGFloat {
    let u = max(0,min(1,t/1.45))
    return u*u*(3-2*u)
}

struct Sweep: View {
    let c:SkinContext
    let side:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start = Date()
    @State private var done = false
    var body:some View {
        if c.isPreview {
            frame(0.89)
        } else if done || reduce {
            frame(2.6)
        } else {
            DMAnimation(c,fps:12) { _ in
                frame(Date().timeIntervalSince(start))
            }.task {
                do {
                    try await Task.sleep(for:.seconds(2.6))
                    done = true
                } catch {}
            }
        }
    }
    func frame(_ time:Double) -> some View {
        Canvas { g,size in
            if side {
                g.translateBy(x:size.width,y:0)
                g.rotate(by:.degrees(90))
            }
            let w = side ? size.height : size.width
            let h = side ? size.width : size.height
            let x = brushPosition(w,time,preview:c.isPreview)
            g.drawLayer { layer in
                layer.clip(to:Path(CGRect(x:3,y:3,width:w-6,height:h-6)))
                var rng = Dust()
                var y:CGFloat = 3
                while y < h-3 {
                    let pitch = 1.7 + rng.next()*2.1
                    let end = x-5-rng.next()*8
                    let stripe = CGRect(x:3,y:y,width:max(0,end-3),height:pitch)
                    let tint = rgb(0xff9c58).opacity(0.24+0.16*rng.next())
                    let tones = Gradient(colors:[.black.opacity(0.07),tint,rgb(0xff8351).opacity(0.1),.black.opacity(0.07)])
                    layer.fill(Path(stripe),with:.linearGradient(tones,startPoint:stripe.origin,endPoint:CGPoint(x:3,y:y+pitch)))
                    y += pitch
                }
            }
            if time < 1.45 {
                drawBrush(&g,x,h)
            }
            let u = chalkPhase(time,preview:c.isPreview)
            if u > 0 && u < 1 {
                var rng = Dust()
                let rise = 4*u*(1-u)
                for _ in 0..<16 {
                    let drift = (4+rng.next()*32)*sqrt(u)
                    let lift = (4+rng.next()*18)*rise
                    let radius = (7+rng.next()*7)*sqrt(rise)
                    let center = CGPoint(x:w-3-(side ? lift : drift),y:h-3-(side ? drift : lift))
                    let cloud = CGRect(x:center.x-radius,y:center.y-radius,width:2*radius,height:2*radius)
                    let white = Gradient(colors:[.white.opacity(0.49*(1-u)),.white.opacity(0.21*(1-u)),.white.opacity(0)])
                    g.fill(Path(ellipseIn:cloud),with:.radialGradient(white,center:center,startRadius:0,endRadius:radius))
                }
            }
        }.clipped()
    }
}

func drawBrush(_ g:inout GraphicsContext,_ x:CGFloat,_ height:CGFloat) {
    var rng = Dust()
    for y in stride(from:CGFloat(1),to:height-1,by:2.45) {
        let tip = x-10-rng.next()*4
        var tuft = Path()
        tuft.move(to:CGPoint(x:x-2,y:y-1.2))
        tuft.addLine(to:CGPoint(x:tip,y:y-0.75))
        tuft.addLine(to:CGPoint(x:tip+1,y:y+0.85))
        tuft.addLine(to:CGPoint(x:x-2,y:y+1.3))
        tuft.closeSubpath()
        let straw = rng.next() < 0.5 ? rgb(0xf6ca7a) : rgb(0xd79146)
        g.fill(tuft,with:.linearGradient(Gradient(colors:[straw,rgb(0xb07232),rgb(0x40200d)]),startPoint:CGPoint(x:tip,y:y),endPoint:CGPoint(x:x-2,y:y)))
    }
    let head = CGRect(x:x-4,y:0,width:9,height:height)
    let enamel = Gradient(colors:[rgb(0x082c24),rgb(0x367c62),rgb(0x10503e),rgb(0x052a21)])
    g.fill(Path(roundedRect:head,cornerRadius:2.5),with:.linearGradient(enamel,startPoint:head.origin,endPoint:CGPoint(x:x+5,y:0)))
    for y in [CGFloat(5),height-5] {
        g.fill(Path(ellipseIn:CGRect(x:x-1,y:y-1.5,width:3,height:3)),with:.color(rgb(0xe2c389)))
    }
}
