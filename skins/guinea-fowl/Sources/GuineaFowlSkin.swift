import DockMagicKit
import SwiftUI

struct GuineaFowlSkin: DockSkin {
    let id = "guinea-fowl"
    let name = "Guinea Fowl"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 8) }
    var colors: SkinColors {
        SkinColors(palette: .graphite, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.06), text: Color(white: 0.97),
                   secondaryText: Color(white: 0.87), separator: .white.opacity(0.68))
    }
    func background(_ c: SkinContext) -> some View { Plumage(c: c) }
}

private func slate(_ v: Double) -> Color {
    Color(red: v * 0.87, green: v * 0.97, blue: v * 1.11)
}

struct Plume {
    let rect: CGRect
    let scale: CGFloat
    var vertical = false
    var control = false

    // Work along the shaft, from the quill to the rounded tip.
    var width: CGFloat { vertical ? rect.height : rect.width }
    var height: CGFloat { vertical ? rect.width : rect.height }
    func contour(_ inset: CGFloat, lift: CGFloat) -> [CGPoint] {
        let s = scale
        let a = (vertical ? 0.4 : -1.7)*s + inset
        let b = width + (vertical ? -0.4 : 1.45)*s - inset
        let h = height/2 - 2.65*s + lift - inset
        let neck = min(width*0.32,29*s)
        let tip = min(width*0.4,25*s)
        var points = [CGPoint(x:a,y:0)]
        func curve(_ x: CGFloat,_ y: CGFloat,_ u: CGFloat,_ v: CGFloat,_ end: CGFloat,_ dy: CGFloat) {
            guard let p = points.last else { return }
            for j in 1...24 {
                let t = CGFloat(j)/24
                let q = 1-t
                let l = q*q*q, m = 3*t*q*q, n = 3*q*t*t
                let px = l*p.x + m*x + n*u + t*t*t*end
                let py = l*p.y + h*(m*y + n*v + t*t*t*dy)
                points.append(CGPoint(x:px,y:py))
            }
        }
        if !vertical && width >= height*1.25 {
            curve(a+3*s,0.18,a-2*s,0.62,neck,0.80)
        } else {
            curve(a+5*s,0.12,a+3*s,0.58,neck,0.76)
        }
        curve(neck+(width-neck-tip)*0.56,0.96,width-tip-3*s,1,width-tip,1)
        curve(width-tip*0.34,1,b,0.54,b,0)
        let other = points.dropFirst().dropLast().reversed().map { CGPoint(x:$0.x,y:-$0.y) }
        return points + other
    }

    func ring(_ row: Int, lift: CGFloat = 0, offset: CGFloat = 0) -> [CGPoint] {
        let outline = contour((0.1+CGFloat(row)*2.1)*scale,lift:lift).map { p -> CGPoint in
            guard !control else { return p }
            if vertical || width < height*1.25 {
                let limit = safe.offsetBy(dx:0,dy:offset).insetBy(dx:-(row == 0 ? 3.0 : 0.9)*scale,dy:-(row == 0 ? 3.0 : 0.9)*scale)
                let dx = p.x-limit.midX, dy = p.y-limit.midY
                let factor = max(0.01, min(1, hypot(dx/limit.width,dy/limit.height)*2))
                return CGPoint(x:limit.midX+dx/factor,y:min(height/2,limit.midY+dy/factor))
            }
            // Bend around the text corners before sampling equal arc lengths.
            let margin = (row == 0 ? 2.85 : 0.95)*scale
            let bound = safe.offsetBy(dx:0,dy:offset).insetBy(dx:-margin,dy:-margin)
            guard bound.contains(p) else { return p }
            let dx = min(p.x-bound.minX,bound.maxX-p.x)
            let dy = min(bound.maxY-p.y,p.y-bound.minY)
            if dx < dy {
                return CGPoint(x:p.x < width/2 ? bound.minX : bound.maxX,y:p.y)
            }
            return CGPoint(x:p.x,y:p.y < 0 ? bound.minY : bound.maxY)
        }
        var points = [CGPoint]()
        let margin = (row == 0 ? 2.85 : 0.95)*scale
        let bound = safe.offsetBy(dx:0,dy:offset).insetBy(dx:-margin,dy:-margin)
        for p in outline {
            if !control, !vertical, width >= height*1.25, let previous = points.last {
                let mid = CGPoint(x:(p.x+previous.x)/2,y:(p.y+previous.y)/2)
                if bound.insetBy(dx:0.001,dy:0.001).contains(mid) {
                    points.append(CGPoint(x:mid.x < width/2 ? bound.minX : bound.maxX,
                                          y:mid.y < 0 ? bound.minY : bound.maxY))
                }
            }
            points.append(p)
        }
        let ends = Array(points.dropFirst()) + points.prefix(1)
        let lengths = zip(points,ends).map { hypot($0.x-$1.x,$0.y-$1.y) }
        let total = lengths.reduce(0,+)
        let count = max(8,Int((total/(4.8*scale)).rounded()))
        var result = [CGPoint]()
        var distance = total/CGFloat(count)*(row == 0 ? 0.25 : 0.75)
        for i in points.indices {
            while distance < lengths[i] {
                let t = distance/lengths[i]
                let p = points[i], q = ends[i]
                result.append(CGPoint(x:p.x+(q.x-p.x)*t,y:p.y+(q.y-p.y)*t))
                distance += total/CGFloat(count)
            }
            distance -= lengths[i]
        }
        return result
    }

    var safe: CGRect {
        let x = vertical ? 7.2*scale : min(3.2,3.2*scale)
        let y = vertical ? 8.1*scale : (width < height*1.25 ? 6.0 : 8.6)*scale
        return CGRect(x:x,y:-height/2+y,width:width-2*x,height:height-2*y)
    }

    static func light(_ position: Double, _ phase: Double) -> Double {
        let wave = 3*(position-phase)
        let distance = abs(wave-wave.rounded())
        return max(0,1-distance*3.6)
    }

    func draw(_ context: inout GraphicsContext, phase: Double? = nil, pressed: Bool = false) {
        guard scale > 0 else { return }
        var g = context
        if vertical {
            g.translateBy(x:rect.midX,y:rect.minY)
            g.rotate(by:.degrees(90))
        } else {
            g.translateBy(x:rect.minX,y:rect.midY)
        }
        let active = phase != nil
        let s = scale
        let lift: CGFloat = active && !pressed ? 0.55*s : 0
        let offset = active && !pressed ? 2.45+0.25*cos((phase ?? 0)*2 * .pi) : 0
        if !control {
            let backing = safe.insetBy(dx:-1.2*s,dy:-1.2*s)
            let r = (vertical || width < height*1.25 ? 11.0 : 3.0)*s
            g.fill(Path(roundedRect:backing,cornerRadius:r),with:.color(slate(0.115)))
        }
        g.translateBy(x:0,y:-offset)
        let points = contour(-0.65*s,lift:lift)
        var shape = Path()
        shape.addLines(points)
        shape.closeSubpath()
        if offset > 0 {
            for d: CGFloat in [3,4,5] {
                g.fill(shape.offsetBy(dx:0,dy:d),with:.color(.black.opacity(0.34)))
            }
        } else {
            g.fill(shape.offsetBy(dx:0,dy:1.4*s),with:.color(.black.opacity(0.45)))
        }
        let tone = pressed ? 0.06 : (active ? 0.16 : 0.092)
        let colors = [slate(tone+0.15),slate(tone),slate(tone),slate(tone+0.09)]
        g.fill(shape,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:0,y:-height/2),endPoint:CGPoint(x:0,y:height/2)))
        var fringe = Path()
        for i in 1...(points.count/2) {
            let p = points[i-1], q = points[i]
            let n = max(1,Int(hypot(p.x-q.x,p.y-q.y)/(0.7*s)))
            for j in 0..<n {
                let t = CGFloat(j)/CGFloat(n)
                let x = p.x+t*(q.x-p.x), y = p.y+t*(q.y-p.y)
                guard y > 4*s else { continue }
                for sign: CGFloat in [-1,1] {
                    let reach = (1.45+sin(x*2.6)+0.5*cos(x*0.73))*s + offset*0.36
                    fringe.move(to:CGPoint(x:x-4*s,y:sign*(y-3*s)))
                    fringe.addQuadCurve(to:CGPoint(x:x+reach*1.6,y:sign*(y+reach)),control:CGPoint(x:x-2*s,y:sign*y))
                }
            }
        }
        g.stroke(fringe,with:.color(slate(active ? 0.64 : 0.46).opacity(0.76)),lineWidth:0.65*s)
        for x in [0.0,width] {
            let end = x == 0 ? 8*s : width-6*s
            var shaft = Path()
            shaft.move(to:CGPoint(x:x == 0 ? -2*s : width,y:0))
            shaft.addLine(to:CGPoint(x:end,y:0))
            g.stroke(shaft,with:.linearGradient(Gradient(colors:[.white.opacity(0.46),.clear]),startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:end,y:0)),lineWidth:0.95*s)
        }
        var mask = Path(CGRect(x:-5*s,y:-height,width:width+10*s,height:height*2))
        let clear = safe.offsetBy(dx:0,dy:offset)
        if control {
            mask.addRect(rect.insetBy(dx:5*s,dy:5*s).offsetBy(dx:-rect.minX,dy:-rect.midY))
        } else if vertical || width < height*1.25 {
            mask.addEllipse(in:clear)
        } else {
            mask.addRect(clear)
        }
        g.clip(to:mask,style:FillStyle(eoFill:true))
        for row in 0...1 {
            let pearls = ring(row,lift:lift,offset:offset)
            for (i,p) in pearls.enumerated() {
                let u = (Double(i)+Double(row)*0.5)/Double(pearls.count)
                let light = phase.map { Self.light(u,$0) } ?? 0
                let radius = (0.92+light*0.17)*s
                let dot = CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)
                g.fill(Path(ellipseIn:dot.insetBy(dx:-0.48*s,dy:-0.48*s)),with:.color(slate(0.09).opacity(0.68)))
                let opacity = pressed ? 1 : (active ? 0.47+0.53*light : (row == 0 ? 0.83 : 0.68))
                g.fill(Path(ellipseIn:dot),with:.color(.white.opacity(opacity)))
            }
        }
    }
}

private struct Plumage: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var depth: CGFloat { side ? c.size.width : c.size.height }
    func plate(_ tile: CGRect) -> Plume {
        let s = min(depth/48, min(tile.width,tile.height)/32)
        return Plume(rect:tile,scale:s,vertical:side)
    }
    var body: some View {
        ZStack {
            Canvas { g,_ in
                var field = g
                if side {
                    field.translateBy(x:depth,y:0)
                    field.rotate(by:.degrees(90))
                }
                feathers(&field)
                let buttons = [c.addButton,c.settingsButton].compactMap { $0 }
                if !buttons.isEmpty {
                    let box = buttons.reduce(CGRect.null) { $0.union($1) }
                    let w = side ? depth*0.87 : min(box.width+10,depth*0.7)
                    let h = side ? min(box.height+8,depth*0.52) : depth*0.94
                    let r = CGRect(x:box.midX-w/2,y:box.midY-h/2,width:w,height:h)
                    Plume(rect:r,scale:min(w,h)/34,control:true).draw(&g)
                }
                if let pin = c.pinButton {
                    let r = CGRect(x:pin.midX-depth*0.23,y:pin.midY-depth*0.13,width:depth*0.46,height:depth*0.26)
                    Plume(rect:r,scale:depth/120,control:true).draw(&g)
                }
                for (i,t) in c.tiles.enumerated() where i != (c.pressedIndex ?? c.hoveredIndex) {
                    plate(t).draw(&g)
                }
            }
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                DMAnimation(c, fps: 12) { time in
                    Canvas { g,_ in
                        plate(c.tiles[i]).draw(&g,phase:(time/3.8).truncatingRemainder(dividingBy:1),pressed:c.pressedIndex == i)
                    }
                }
            }
        }
    }

    func feathers(_ g: inout GraphicsContext) {
        guard depth > 0 else { return }
        let unit = depth/48
        let length = (side ? c.size.height : c.size.width)/unit
        g.scaleBy(x:unit,y:unit)
        g.fill(Path(CGRect(x:0,y:9,width:length,height:30)),with:.color(slate(0.16)))
        // The rounded end of each overlapping vane forms the silhouette of the bar.
        var vane = Path()
        vane.move(to:CGPoint(x:-7,y:29))
        vane.addCurve(to:CGPoint(x:0,y:0),control1:CGPoint(x:-9,y:17),control2:CGPoint(x:-13,y:0))
        vane.addCurve(to:CGPoint(x:-7,y:29),control1:CGPoint(x:13,y:0),control2:CGPoint(x:7,y:18))
        var shaft = Path()
        shaft.move(to:CGPoint(x:-6,y:26))
        shaft.addQuadCurve(to:CGPoint(x:0,y:1),control:CGPoint(x:1,y:9))
        var barbs = Path()
        for i in 0..<24 {
            let y = CGFloat(i)+3
            for direction: CGFloat in [-1,1] {
                barbs.move(to:CGPoint(x:-y*y/110,y:y))
                barbs.addQuadCurve(to:CGPoint(x:direction*12,y:y-9),control:CGPoint(x:direction*5,y:y-3))
            }
        }
        var spots = Path()
        for i in 0..<6 {
            for j in [-2,-1,1,2] {
                let y = 2.65+CGFloat(i)*3.65+CGFloat(abs(j)-1)*1.7
                let x = CGFloat(j)*3.2-y*y/110
                spots.addEllipse(in:CGRect(x:x-0.73,y:y-0.73,width:1.46,height:1.46))
            }
        }
        for sign: CGFloat in [-1,1] {
            for k in -1...Int(length/16)+2 {
                var f = g
                let drift = sin(CGFloat(k)*2.3+sign)
                let x = CGFloat(k)*16 + (sign < 0 ? 6 : 0)
                f.translateBy(x:x,y:24-sign*(22.9+0.75*drift))
                f.scaleBy(x:1,y:sign)
                f.fill(vane,with:.color(slate(0.13)))
                f.clip(to:vane)
                let v = 0.39+0.065*drift
                f.fill(vane,with:.radialGradient(Gradient(colors:[slate(v+0.1),slate(v),slate(0.23),slate(0.12)]),center:CGPoint(x:-1,y:7),startRadius:1,endRadius:11))
                f.stroke(vane,with:.color(slate(0.13).opacity(0.6)),lineWidth:2)
                f.stroke(barbs,with:.color(.white.opacity(0.15)),lineWidth:0.45)
                f.stroke(shaft,with:.color(.white.opacity(0.48)),lineWidth:0.95)
                f.fill(spots,with:.color(.white.opacity(0.82)))
            }
        }
    }
}
