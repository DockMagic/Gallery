import DockMagicKit
import SwiftUI

struct IslandColourworkSkin: DockSkin {
    let id = "island-colourwork"
    let name = "Island Colourwork"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: peat.opacity(0.07),
                   text: peat, secondaryText: Color(red: 0.29, green: 0.18, blue: 0.13),
                   separator: peat.opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View { Knit(c: c) }
}

private let peat = Color(red: 0.18, green: 0.105, blue: 0.075)
private let oat = Color(red: 0.97, green: 0.904, blue: 0.79)
private let yarn = [Color(red: 0.055, green: 0.32, blue: 0.27),
                    Color(red: 0.77, green: 0.275, blue: 0.12),
                    Color(red: 0.035, green: 0.365, blue: 0.54), oat]

// Clockwise, starting at the top left tangent. Fit whole colour repeats.
struct Course {
    let box: CGRect
    let radius: CGFloat
    let count: Int
    let pitch: CGFloat
    init(_ rect: CGRect, gauge: CGFloat) {
        box = rect
        let r = min(gauge * 2.85, min(rect.width, rect.height) * 0.45)
        radius = r
        let length = 2 * (rect.width + rect.height - 4*r) + 2 * .pi*r
        let repeatSize = 18
        count = max(1, Int((length / (CGFloat(repeatSize)*gauge)).rounded())) * repeatSize
        pitch = length / CGFloat(count)
    }
    func sample(_ i: Int) -> (CGPoint, CGFloat) {
        var d = (CGFloat(i) + 0.5) * pitch
        let r = radius
        let arc = CGFloat.pi * r / 2
        var x = box.minX + r, y = box.minY
        for side in 0..<4 {
            let a = CGFloat(side) * .pi / 2
            let l = (side % 2 == 0 ? box.width : box.height) - 2*r
            let u = cos(a), v = sin(a)
            if d < l { return (CGPoint(x:x+d*u,y:y+d*v),a) }
            x += l*u - r*v
            y += l*v + r*u
            d -= l
            let b = a + min(d,arc)/r
            x += r*sin(b)
            y -= r*cos(b)
            if d <= arc || side == 3 { return (CGPoint(x:x,y:y),b) }
            d -= arc
        }
        return (.zero,0)
    }
}

// A five-stitch diamond with a light centre and a plain spacer.
func motif(_ column: Int, row: Int, rows: Int, step: Int) -> Int {
    let k = (column + 18 - step % 18) % 18
    let x = abs(k % 6 - 2)
    let y = abs(row - rows/2)
    if x == 0 && y == 0 { return 4 }
    return x + y*(rows == 3 ? 2 : 1) <= 2 ? k/6 : 3
}

private let purl = Color(red:0.72,green:0.58,blue:0.44)
private let cream = Color(red:1,green:0.98,blue:0.87)

private struct Strand {
    var yarn = Path()
    var light = Path()
    mutating func leg(_ a: CGPoint,_ b: CGPoint,_ w: CGFloat) {
        let dx = b.x-a.x, dy = b.y-a.y
        let f = w/max(0.01,hypot(dx,dy))
        let x = dy*f, y = -dx*f
        func pt(_ t: CGFloat,_ s: CGFloat) -> CGPoint {
            CGPoint(x:a.x+dx*t+x*s,y:a.y+dy*t+y*s)
        }
        yarn.move(to:pt(-0.13,0))
        yarn.addQuadCurve(to:pt(1.13,0),control:pt(0.4,0.99))
        yarn.addQuadCurve(to:pt(-0.13,0),control:pt(0.6,-0.99))
        yarn.closeSubpath()
        let k: CGFloat = y > 0 ? -1 : 1
        light.move(to:pt(0,0))
        light.addQuadCurve(to:pt(0.91,0),control:pt(0.3,k*0.69))
        light.closeSubpath()
    }
}
private func stitch(_ p: inout Strand, _ x: CGFloat, _ y: CGFloat,
                    _ w: CGFloat, _ h: CGFloat, _ angle: CGFloat = 0) {
    let u = cos(angle), v = sin(angle)
    func point(_ a: CGFloat, _ b: CGFloat) -> CGPoint {
        CGPoint(x:x+a*w*u-b*h*v,y:y+a*w*v+b*h*u)
    }
    for s: CGFloat in [-1,1] {
        p.leg(point(s*0.38,-0.45),point(s*0.035,0.47),w*0.415)
    }
}

private func wool(_ g: inout GraphicsContext, _ p: Strand, _ color: Color, _ width: CGFloat) {
    g.fill(p.yarn.applying(.init(translationX:0,y:width*0.36)),with:.color(peat.opacity(0.59)))
    g.fill(p.yarn,with:.color(color))
    g.fill(p.light,with:.color(.white.opacity(0.32)))
}

private struct Knit: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var gauge: CGFloat { min(9,max(4.6,(side ? c.size.width : c.size.height)*0.105)) }
    func plate(_ tile: CGRect) -> CGRect {
        if side { return tile.insetBy(dx:0.85,dy: tile.height > tile.width*1.2 ? 3 : -0.5) }
        return tile.insetBy(dx:tile.width > tile.height*1.45 ? -2.6 : -0.25,dy:0.35)
    }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                cuff(&g,size)
                for (i,tile) in c.tiles.enumerated() {
                    let rect = plate(tile)
                    face(&g,rect,c.pressedIndex == i)
                    band(&g,rect,i,0,i == c.hoveredIndex,base:true)
                }
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                let rect = plate(c.tiles[i])
                DMAnimation(c,fps: 2) { t in
                    Canvas { g,_ in
                        band(&g,CGRect(origin:CGPoint(x:2,y:2),size:rect.size),i,c.isPreview ? 5 : Int(t*2),true,base:false)
                    }
                }
                .frame(width:rect.width+4,height:rect.height+4)
                .offset(x:rect.minX-2,y:rect.minY-2)
            }
        }
    }

    func cuff(_ g: inout GraphicsContext,_ size: CGSize) {
        let length = side ? size.height : size.width
        let depth = side ? size.width : size.height
        if side { g.translateBy(x:depth,y:0); g.rotate(by:.degrees(90)) }
        let box = CGRect(x:0,y:0,width:length,height:depth)
        g.fill(Path(box),with:.color(Color(red:0.79,green:0.66,blue:0.51)))
        let hemWidth = min(length/4,gauge*2.65)
        let field = box.insetBy(dx:hemWidth,dy:0)
        let columns = max(18,Int((field.width/(gauge*0.91*18)).rounded())*18)
        let w = field.width/CGFloat(columns)
        var paths = Array(repeating:Strand(),count:5)
        let covered = c.tiles.map { tile -> CGRect in
            let r = plate(tile).insetBy(dx:gauge,dy:gauge*0.65)
            if side { return CGRect(x:r.minY,y:depth-r.maxX,width:r.height,height:r.width) }
            return r
        }
        // Fit a single course of complete diamonds between the cuffs.
        let n = 13
        let h = depth/CGFloat(n)
        let controls = [c.addButton,c.settingsButton].compactMap { $0 }.reduce(CGRect.null) { $0.union($1) }
        for j in 0..<n {
            let y = (CGFloat(j)+0.5)*h
            for i in 0..<columns {
                let x = field.minX+(CGFloat(i)+0.5)*w
                if covered.contains(where: { $0.contains(CGPoint(x:x,y:y)) }) { continue }
                // Leave the ground uninterrupted where a tile hides the chart.
                let f = sin(CGFloat(i*53+j*19))
                stitch(&paths[3],x,y+h*f*0.042,w*(1+0.05*f),h*1.14,0.06*f)
            }
        }
        wool(&g,paths[3],oat,gauge*0.26)
        // Keep the peerie on the long exposed edge, clear of the control patch.
        let repeats = max(1,Int((field.width/(gauge*5.45)).rounded()))
        let pitch = field.width/CGFloat(18*repeats)
        let rowHeight = min(gauge*0.21,depth*0.022)
        for i in 0..<(repeats*18) {
            let x = field.minX+(CGFloat(i)+1)*pitch
            for row in 0..<3 {
                let ink = motif(i,row:row,rows:3,step:0)
                if ink == 3 { continue }
                let y = (CGFloat(row)+0.55)*rowHeight
                stitch(&paths[ink],x,y,pitch*1.09,rowHeight*1.14)
            }
        }
        for i in [0,1,2,4] { wool(&g,paths[i],i == 4 ? cream : yarn[i],rowHeight*0.2) }
        for start in [CGFloat.zero,length-hemWidth] {
            let hem = CGRect(x:start,y:0,width:hemWidth,height:depth)
            g.fill(Path(hem),with:.color(purl))
            var rib = Strand()
            let pitch = hemWidth/6
            for i in 0..<6 where i%3 != 2 {
                let x = start+(CGFloat(i)+0.95)*pitch
                let column = CGRect(x:x-pitch*0.55,y:0,width:pitch*1.1,height:depth)
                g.fill(Path(column),with:.color(Color(red:0.88,green:0.77,blue:0.61)))
                for j in 0...Int(depth/(pitch*0.91)) {
                    stitch(&rib,x,(CGFloat(j)+0.45)*pitch*0.91,pitch,pitch*1.05,0.04*sin(CGFloat(j*3+i)))
                }
            }
            wool(&g,rib,oat,pitch*0.37)
        }
        if side { g.rotate(by:.degrees(-90)); g.translateBy(x:-depth,y:0) }
        for frame in [controls,c.pinButton ?? .null] where !frame.isNull {
            let area = side ? frame.insetBy(dx:0.7,dy:0.7) : frame.insetBy(dx:0.7,dy:1.6)
            let patch = Path(roundedRect:area,cornerRadius:gauge)
            g.fill(patch,with:.color(oat))
        }
    }

    func face(_ g: inout GraphicsContext,_ rect: CGRect,_ down: Bool) {
        let a = gauge
        let shape = Path(roundedRect:rect,cornerRadius:a*1.65)
        g.fill(shape.applying(.init(translationX:0,y:0.85)),with:.color(purl.opacity(0.55)))
        g.fill(shape,with:.color(down ? Color(red:0.86,green:0.75,blue:0.61) : oat))
        var fabric = g
        fabric.clip(to:shape)
        var loops = Strand()
        let w = a*0.88
        for j in 0...Int(rect.height/(w*0.79)) {
            for i in 0...Int(rect.width/w) {
                let f = sin(CGFloat(i*37+j*83))
                stitch(&loops,rect.minX+CGFloat(i)*w,rect.minY+(CGFloat(j)*0.79+f*0.05)*w,w,w*0.81,f*0.08)
            }
        }
        fabric.opacity = 0.18
        wool(&fabric,loops,oat,w*0.34)

    }

    func band(_ g: inout GraphicsContext,_ rect: CGRect,_ index: Int,_ step: Int,_ active: Bool, base: Bool) {
        let a = gauge
        let wide = rect.width > rect.height*1.45
        let rows = a >= 5 ? 5 : 3
        let h = a*1.11/CGFloat(rows)
        let dx = wide ? 0.95 : a*0.46
        let course = Course(rect.insetBy(dx:dx,dy:a*0.5),gauge:a*0.37)
        var ribs = Strand()
        var grooves = Strand()
        var paths = Array(repeating:Strand(),count:5)
        for i in 0..<course.count {
            let (p,t) = course.sample(i)
            let f = sin(CGFloat(43*i+index*7))
            let scale = wide ? 1-0.61*abs(sin(t)) : 1
            let u = sin(t), v = -cos(t)
            func point(_ depth: CGFloat) -> CGPoint {
                CGPoint(x:p.x+u*depth*scale,y:p.y+v*depth*scale)
            }
            if base {
                if i % 3 == 2 {
                    grooves.leg(point(a*0.54),point(a*1.04),course.pitch*0.87)
                } else {
                    for d: CGFloat in [0.68,0.92] {
                        let centre = point(a*d)
                        stitch(&ribs,centre.x,centre.y,course.pitch*1.02,a*0.28*scale,t)
                    }
                }
                if active { continue }
            }
            for j in 0..<rows {
                let ink = motif(i+index*6,row:j,rows:rows,step:step)
                if ink == 3 { continue }
                let offset = (CGFloat(rows/2-j)+f*0.022)*h
                let q = point(offset)
                let w = course.pitch*(1.11+0.03*f)
                stitch(&paths[ink],q.x,q.y,w,h*scale*1.25,t+0.035*f)
            }
        }
        if base {
            g.fill(grooves.yarn,with:.color(purl))
            wool(&g,ribs,oat,a*0.13)
        }
        for i in 0..<3 { wool(&g,paths[i],yarn[i],h*0.36) }
        g.fill(paths[4].yarn,with:.color(cream))
    }
}
