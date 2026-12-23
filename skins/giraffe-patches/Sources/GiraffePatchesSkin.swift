import DockMagicKit
import SwiftUI

private func dye(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct GiraffePatchesSkin: DockSkin {
    let id = "giraffe-patches"
    let name = "Giraffe Patches"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: dye(0x241006), secondaryText: dye(0x46220f), separator: dye(0x683311))
    }
    func background(_ c: SkinContext) -> some View { Coat(c: c) }
}

struct Grain {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 40)/16777216
    }
}

func softened(_ points: [CGPoint], _ radius: CGFloat) -> Path {
    var path = Path()
    for (i,p) in points.enumerated() {
        func toward(_ j: Int) -> CGPoint {
            let q = points[(i+j+points.count)%points.count]
            let dx = q.x-p.x, dy = q.y-p.y
            let t = min(0.43,radius/max(0.001,hypot(dx,dy)))
            return CGPoint(x:p.x+t*dx,y:p.y+t*dy)
        }
        if i == 0 { path.move(to:toward(-1)) } else { path.addLine(to:toward(-1)) }
        path.addQuadCurve(to:toward(1),control:p)
    }
    path.closeSubpath()
    return path
}

// Intersect the half planes between neighbouring follicles, leaving a cream channel.
func cell(_ p: CGPoint, _ sites: [CGPoint], _ step: CGFloat, _ gap: CGFloat) -> [CGPoint] {
    var vertices = [CGPoint(x:p.x-step,y:p.y-step), CGPoint(x:p.x+step,y:p.y-step),
                    CGPoint(x:p.x+step,y:p.y+step), CGPoint(x:p.x-step,y:p.y+step)]
    for q in sites {
        let x = q.x-p.x, y = q.y-p.y
        let d = hypot(x,y)
        if d < 0.01 || d > 3*step { continue }
        func distance(_ v: CGPoint) -> CGFloat {
            (v.x-p.x)*x + (v.y-p.y)*y - d*(d-gap)/2
        }
        guard var a = vertices.last else { break }
        var clipped = [CGPoint]()
        for b in vertices {
            let u = distance(a), v = distance(b)
            if (u < 0) != (v < 0) {
                let t = u/(u-v)
                clipped.append(CGPoint(x:a.x+t*(b.x-a.x),y:a.y+t*(b.y-a.y)))
            }
            if v < 0 { clipped.append(b) }
            a = b
        }
        vertices = clipped
    }
    return vertices
}

private func coat(_ g: inout GraphicsContext, _ size: CGSize, _ s: CGFloat) {
    let bounds = CGRect(origin:.zero,size:size)
    g.fill(Path(bounds),with:.color(dye(0xffebba)))
    var rng = Grain(seed: 478)
    let pitch = 17*s
    let nx = Int(ceil(size.width/pitch)), ny = Int(ceil(size.height/pitch))
    var sites = [CGPoint]()
    for x in -2...nx+2 {
        for y in -2...ny+2 {
            let offset: CGFloat = y.isMultiple(of:2) ? 0 : 0.48
            sites.append(CGPoint(x:(CGFloat(x)+offset+0.68*rng.next())*pitch,
                                 y:(CGFloat(y)+0.66*rng.next())*pitch))
        }
    }
    let shades = [0xae501d,0xbc601e,0x9d4218,0xc76a24,0xa94615]
    let stride = ny+5
    for (i,p) in sites.enumerated() where bounds.insetBy(dx:-pitch,dy:-pitch).contains(p) {
        let col = i/stride, row = i%stride
        var nearby = [CGPoint]()
        for x in max(0,col-3)...min(nx+4,col+3) {
            let first = x*stride+max(0,row-3)
            let last = x*stride+min(ny+4,row+3)
            nearby.append(contentsOf:sites[first...last])
        }
        let polygon = cell(p,nearby,pitch,(2.9+rng.next()*1.6)*s)
        let path = softened(polygon,(2.6+rng.next()*2)*s)
        let color = shades[Int(rng.next()*5)]
        g.fill(path,with:.linearGradient(Gradient(colors:[dye(0xde8737),dye(color),dye(color)]),
            startPoint:CGPoint(x:p.x-5*s,y:p.y-9*s),endPoint:CGPoint(x:p.x+4*s,y:p.y+8*s)))
    }
}

private func nap(_ g: inout GraphicsContext, _ size: CGSize, _ s: CGFloat) {
    var rng = Grain(seed: 30)
    for color in [Color.white.opacity(0.16),dye(0x642100).opacity(0.1)] {
        var hairs = Path()
        for i in 0..<Int(size.width*size.height/(3*s*s)) {
            if i % 80 == 79 {
                g.stroke(hairs,with:.color(color),lineWidth:0.45*s)
                hairs = Path()
            }
            let x = rng.next()*size.width, y = rng.next()*size.height
            let length = (1+rng.next()*2)*s
            let lean = 0.55+0.38*sin(x/(17*s))+0.25*rng.next()
            hairs.move(to:CGPoint(x:x,y:y))
            hairs.addLine(to:CGPoint(x:x+length*lean,y:y+length))
        }
        g.stroke(hairs,with:.color(color),lineWidth:0.38*s)
    }
}

func patch(_ r: CGRect, _ index: Int, _ s: CGFloat, side: Bool) -> Path {
    var rng = Grain(seed: UInt64(index+37))
    let w = r.width, h = r.height
    let a = min(w,h)*0.22
    let inset = side ? 2.6*s : (w > 1.4*h ? -0.75*s : 0.4*s)
    let compact = w <= 1.4*h && h <= 1.15*w
    let top = compact ? -0.5*s : (side ? 2*s : 1.9*s)
    func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:r.minX+x,y:r.minY+y) }
    var points = [point(inset+(side ? rng.next()*3*s : 0),a*(0.9+rng.next()*0.55)),
                  point(inset+a*(0.5+rng.next()*0.65),top+rng.next()*3*s)]
    let count = max(1,Int(w/(32*s)))
    for i in 0..<count {
        let x = a*1.3+(w-2.6*a)*(CGFloat(i)+0.2+0.6*rng.next())/CGFloat(count)
        points.append(point(x,top+rng.next()*(compact ? 1 : 3)*s))
    }
    points += [point(w-inset-a*(0.5+rng.next()*0.6),top+rng.next()*3*s),
               point(w-inset,a*(1+rng.next()*0.5)),
               point(w-inset-(side ? rng.next()*3*s : 0),h-a*(1+rng.next()*0.5)),
               point(w-inset-a*(0.5+rng.next()*0.6),h-top-rng.next()*3*s)]
    for i in (0..<count).reversed() {
        let x = a*1.3+(w-2.6*a)*(CGFloat(i)+0.2+0.6*rng.next())/CGFloat(count)
        points.append(point(x,h-top-rng.next()*(compact ? 1 : 3)*s))
    }
    points += [point(inset+a*(0.5+rng.next()*0.6),h-top-rng.next()*3*s),
               point(inset,h-a*(1+rng.next()*0.5))]
    if h > w*1.8 {
        let n = Int(h/(36*s))
        for j in 1...max(1,n) {
            let fraction = (CGFloat(j)+0.4*rng.next()-0.2)/CGFloat(max(1,n)+1)
            points.insert(point(w-inset-rng.next()*2*s,h*fraction),at:count+3+j)
            points.append(point(inset+rng.next()*2*s,h*(1-fraction)))
        }
    }
    return softened(points,4.3*s)
}

private struct Coat: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var scale: CGFloat { max(0.55,(side ? c.size.width : c.size.height)/50) }
    var body: some View {
        let s = scale
        ZStack {
            Canvas { g,size in
                coat(&g,size,s)
                for r in [c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
                    g.fill(Path(ellipseIn:r.insetBy(dx:-2,dy:-2)),with:.color(dye(0xffebba).opacity(0.86)))
                }
                nap(&g,size,s)
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let hot = c.hoveredIndex == i
                let down = c.pressedIndex == i
                let path = patch(r,i,s,side:side)
                let lift = down ? 0.8*s : hot ? -1.25*s : 0
                ZStack {
                    if hot && !down {
                        DMAnimation(c,fps: 10) { t in
                            let phase = c.isPreview || reduce ? 0.28 : (t/6).truncatingRemainder(dividingBy:1)
                            path.stroke(dye(0xffb000),lineWidth:9*s).blur(radius:2*s)
                            path.stroke(dye(0xffc322),lineWidth:6*s)
                            ForEach(0..<2,id:\.self) { k in
                                let t0 = phase + Double(k)*0.5 - 0.12
                                ForEach(-1...1,id:\.self) { n in
                                    let start = t0 + Double(n)
                                    if start < 1 && start + 0.25 > 0 {
                                        path.trimmedPath(from:max(0,start),to:min(1,start+0.25))
                                            .stroke(dye(0xffef62),style:StrokeStyle(lineWidth:7*s,lineCap:.round))
                                            .blur(radius:s)
                                    }
                                    if start+0.06 < 1 && start+0.19 > 0 {
                                        path.trimmedPath(from:max(0,start+0.06),to:min(1,start+0.19))
                                            .stroke(dye(0xfffbd1),style:StrokeStyle(lineWidth:5*s,lineCap:.round))
                                    }
                                }
                            }
                        }
                    }
                    Canvas { g,_ in
                        let rim = hot || down ? 0x913308 : 0xba631f
                        if !hot || down { g.stroke(path,with:.color(dye(0xffefc5)),lineWidth:5*s) }
                        g.drawLayer { layer in
                            layer.addFilter(.shadow(color:dye(0x511900).opacity(hot ? 0.75 : 0.45),radius:(hot ? 2 : 1)*s,y:(down ? 0 : hot ? 3 : 1.5)*s))
                            layer.fill(path,with:.color(dye(rim)))
                        }
                        g.clip(to:path)
                        let face = down ? 0xe9aa60 : hot ? 0xffdf96 : 0xf6c47e
                        g.fill(path,with:.linearGradient(Gradient(colors:[dye(0xffe4a8),dye(face),dye(face)]),startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
                        let thickness = (side ? 3.3 : 2.8)*s
                        var outline = path
                        // Compress the border horizontally to keep the ends clear.
                        if !side && r.width > r.height*1.4 {
                            g.scaleBy(x:0.42,y:1)
                            outline = path.applying(CGAffineTransform(scaleX:1/0.42,y:1))
                        }
                        g.stroke(outline,with:.color(dye(rim).opacity(0.26)),lineWidth:thickness*2.9)
                        g.stroke(outline,with:.color(dye(rim).opacity(0.58)),lineWidth:thickness*2.16)
                        g.stroke(outline,with:.color(dye(rim)),lineWidth:thickness*1.63)
                        g.stroke(outline,with:.color(dye(0x71300e).opacity(0.5)),lineWidth:1.6*s)
                    }
                }
                .offset(y:lift)
                .animation(reduce || c.isPreview ? nil : .easeInOut(duration:down ? 0.12 : 0.32),value:lift)
            }
        }
    }
}
