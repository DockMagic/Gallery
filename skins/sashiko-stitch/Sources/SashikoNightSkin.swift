import SwiftUI
import DockMagicKit

struct SashikoNightSkin: DockSkin {
    let id = "sashiko-night"
    let name = "Sashiko Night"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: Color.cyan.opacity(0.13),
                   pressed: Color.cyan.opacity(0.16), selected: Color.white.opacity(0.09),
                   text: .white, secondaryText: .white, separator: .white.opacity(0.64))
    }
    func background(_ c: SkinContext) -> some View { Cotton(c: c) }
}

struct StitchPlan {
    let size: CGSize
    let side: Bool
    var divider: CGRect? = nil
    var length: CGFloat {
        let full = side ? size.height : size.width
        guard let divider else { return full }
        return max(1,min(full,(side ? divider.minY : divider.minX)-5))
    }
    var endSeam: Path {
        var p = Path()
        guard divider != nil else { return p }
        let full = side ? size.height : size.width
        let depth = full-length-10
        guard depth > 4 else { return p }
        let r = min(depth/2,9,width/4)
        func point(_ t: CGFloat,_ w: CGFloat) -> CGPoint {
            side ? CGPoint(x:w,y:t) : CGPoint(x:t,y:w)
        }
        let end = full-3
        p.move(to:point(length+7,3))
        p.addLine(to:point(end-r,3))
        p.addQuadCurve(to:point(end,3+r),control:point(end,3))
        p.addLine(to:point(end,width-3-r))
        p.addQuadCurve(to:point(end-r,width-3),control:point(end,width-3))
        p.addLine(to:point(length+7,width-3))
        return p
    }
    var width: CGFloat { side ? size.width : size.height }
    var count: Int { max(1, Int((length / max(1, width * 1.85)).rounded())) }
    var span: CGFloat { length / CGFloat(count) }

    func panels() -> [Path] {
        (0..<count).map { i in
            let offset = CGFloat(i) * span
            var p = Path()
            let n = max(1,Int((span / 33).rounded()))
            let step = span / CGFloat(n)
            let r = min(step/2,width*0.195)
            for j in 0..<n {
                let t = offset + (CGFloat(j)+0.5)*step
                // Upright, nested wave crests on the upper or left selvage.
                let center = side ? CGPoint(x:r+2,y:t) : CGPoint(x:t,y:r+2)
                if side {
                    let lower = CGPoint(x:center.x,y:center.y+step/2)
                    p.move(to:CGPoint(x:lower.x-r,y:lower.y))
                    p.addArc(center:lower,radius:r,startAngle:.degrees(180),endAngle:.degrees(360),clockwise:false)
                }
                for scale in [1.0,0.63,0.28] {
                    let radius = r*scale
                    p.move(to:CGPoint(x:center.x-radius,y:center.y))
                    p.addArc(center:center,radius:radius,startAngle:.degrees(180),
                             endAngle:.degrees(360),clockwise:false)
                }
                // Interlocking rings along the opposite edge.
                let radius = min(step*0.32,width*0.14)
                for shift in [-0.25,0.25] {
                    let along = min(length-radius-1,max(radius+1,t+step*shift))
                    let cross = width-radius-2
                    let x = side ? cross : along
                    let y = side ? along : cross
                    p.addEllipse(in:CGRect(x:x-radius,y:y-radius,width:radius*2,height:radius*2))
                }
            }
            return p
        }
    }

    func patch(pin: CGRect?) -> CGRect {
        if side {
            let w = min(width*0.45,(pin?.minX ?? width/2)-4)
            return CGRect(x:2,y:2,width:max(0,w),height:min(20,width*0.26,length*0.28))
        }
        return CGRect(x:3,y:2,width:min(48,width*0.69,length*0.48),height:min(18,width*0.23))
    }

    func phase(_ seconds: Double) -> Double {
        (seconds / 24).truncatingRemainder(dividingBy: Double(count))
    }
}

private let ink = Color(red:0.018,green:0.065,blue:0.17)
private let cotton = StrokeStyle(lineWidth:1.32,lineCap:.round,dash:[2.8,2.45])

private struct Cotton: View {
    let c: SkinContext
    var body: some View {
        let plan = StitchPlan(size:c.size,side:c.edge != .bottom,divider:c.separator)
        let paths = plan.panels()
        let patch = plan.patch(pin:c.pinButton)
        let controls = [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap { $0 }
        let thread = StrokeStyle(lineWidth:1.95,lineCap:.round,dash:[3.3,3.65])
        ZStack {
            LinearGradient(colors:[Color(red:0.13,green:0.27,blue:0.47),ink],
                           startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { g,_ in
                g.stroke(plan.endSeam,with:.color(.white),style:thread)
                for path in paths {
                    g.stroke(path,with:.color(.white.opacity(0.84)),style:thread)
                }
            }
            DMAnimation(c, fps: 6) { time in
                Canvas { g,_ in
                    let phase = plan.phase(time)
                    let i = Int(phase)
                    let u = phase - Double(i)
                    let previous = (i + paths.count - 1) % paths.count
                    let raised = StrokeStyle(lineWidth:2.65,lineCap:.round,dash:[3.3,3.65])
                    g.stroke(paths[previous],with:.color(.white.opacity(1-u)),style:raised)
                    g.stroke(paths[i].trimmedPath(from:0,to:u),with:.color(.white),style:raised)
                }
            }
            Canvas { g,s in
                // Keep the middle quiet even for glyphs outside the supplied tile frames.
                let core = Gradient(stops:[
                    .init(color:.clear,location:0.18),
                    .init(color:ink.opacity(0.85),location:0.31),
                    .init(color:ink.opacity(0.85),location:0.69),
                    .init(color:.clear,location:0.82)])
                let axis = plan.side ? CGPoint(x:s.width,y:0) : CGPoint(x:0,y:s.height)
                g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(core,startPoint:.zero,endPoint:axis))
                for r in c.tiles {
                    let plate = Path(roundedRect:r,cornerRadius:9)
                    let fade = Gradient(stops:[
                        .init(color:ink.opacity(0.04),location:0),
                        .init(color:ink.opacity(0.61),location:0.21),
                        .init(color:ink.opacity(0.61),location:0.79),
                        .init(color:ink.opacity(0.04),location:1)])
                    let end = plan.side ? CGPoint(x:r.maxX,y:r.minY) : CGPoint(x:r.minX,y:r.maxY)
                    g.fill(plate,with:.linearGradient(fade,startPoint:r.origin,endPoint:end))
                }
                for r in controls {
                    g.fill(Path(roundedRect:r.insetBy(dx:-4,dy:-4),cornerRadius:5),with:.color(ink.opacity(0.99)))
                }
                if patch.width > 10 {
                    let cloth = Path(roundedRect:patch,cornerRadius:3)
                    g.stroke(cloth,with:.color(ink),lineWidth:3)
                    g.fill(cloth,with:.color(Color(red:0.19,green:0.43,blue:0.68)))
                    let edge = Path(roundedRect:patch.insetBy(dx:2.5,dy:2.5),cornerRadius:2)
                    g.stroke(edge,with:.color(.white),style:StrokeStyle(lineWidth:1.5,lineCap:.round,dash:[2.4,3]))
                    var darn = Path()
                    for x in stride(from:patch.minX+7,through:patch.maxX-6,by:5) {
                        darn.move(to:CGPoint(x:x-1,y:patch.midY+2))
                        darn.addLine(to:CGPoint(x:x+1,y:patch.midY-2))
                    }
                    g.stroke(darn,with:.color(Color(red:0.6,green:0.87,blue:1)),style:StrokeStyle(lineWidth:1.7,lineCap:.round))
                }
                var warp = Path(), weft = Path()
                for x in stride(from:0.0,to:s.width,by:2.5) {
                    warp.move(to:CGPoint(x:x,y:0))
                    warp.addLine(to:CGPoint(x:x,y:s.height))
                }
                for y in stride(from:0.0,to:s.height,by:2) {
                    weft.move(to:CGPoint(x:0,y:y))
                    weft.addLine(to:CGPoint(x:s.width,y:y))
                }
                g.stroke(warp,with:.color(.white.opacity(0.085)),style:StrokeStyle(lineWidth:0.7,dash:[3,1]))
                g.stroke(weft,with:.color(.black.opacity(0.18)),lineWidth:0.65)
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                Sewing(c:c,tile:c.tiles[i]).id(i)
            }
        }
    }
}

private struct Sewing: View {
    let c: SkinContext
    let tile: CGRect
    @State private var start = Date()
    var body: some View {
        let r = tile.insetBy(dx:0.8,dy:0.8)
        let seam = embroidery(r)
        DMAnimation(c,fps:10) { _ in
            let u = needlePhase(tile:r, elapsed:Date().timeIntervalSince(start))
            Canvas { g,_ in
                g.stroke(seam,with:.color(ink),lineWidth:5)
                g.stroke(Path(roundedRect:r,cornerRadius:8),with:.color(.white),style:cotton)
                g.stroke(seam,with:.color(.cyan.opacity(0.95)),style:StrokeStyle(lineWidth:2,lineCap:.round,dash:[3,2.4]))
                let run = seam.trimmedPath(from:0,to:min(1,u+0.001))
                g.stroke(run,with:.color(.white),style:StrokeStyle(lineWidth:2,lineCap:.round,dash:[4,3]))
                let tip = run.cgPath.currentPoint
                let back = seam.trimmedPath(from:0,to:max(0.0001,u-0.002)).cgPath.currentPoint
                g.translateBy(x:min(r.maxX-5,max(r.minX+5,tip.x)),y:min(r.maxY-2,max(r.minY+2,tip.y)))
                g.rotate(by:.radians(atan2(tip.y-back.y,tip.x-back.x)))
                var needle = Path()
                needle.move(to:CGPoint(x:13,y:0))
                needle.addLine(to:CGPoint(x:-8,y:-2.45))
                needle.addQuadCurve(to:CGPoint(x:-8,y:2.45),control:CGPoint(x:-12,y:0))
                needle.closeSubpath()
                g.stroke(needle,with:.color(ink),lineWidth:2.6)
                g.fill(needle,with:.linearGradient(Gradient(colors:[.white,.white,.gray]),startPoint:CGPoint(x:0,y:-2),endPoint:CGPoint(x:0,y:2)))
                g.fill(Path(ellipseIn:CGRect(x:-9,y:-2.2,width:6,height:4.4)),with:.color(.yellow))
                g.fill(Path(ellipseIn:CGRect(x:-8,y:-1,width:4,height:2)),with:.color(ink))
            }
        }
    }
}


func embroidery(_ r: CGRect) -> Path {
    let d = min(8,min(r.width,r.height)*0.2)
    var path = Path()
    path.move(to:CGPoint(x:r.minX+d,y:r.minY))
    func petals(_ x: CGFloat,_ y: CGFloat,_ dx: CGFloat,_ dy: CGFloat) {
        let n = max(1,Int((hypot(dx,dy)/16).rounded()))
        let a = dx/CGFloat(n), b = dy/CGFloat(n)
        for i in 0..<n {
            let u = x+CGFloat(i)*a, v = y+CGFloat(i)*b
            path.addQuadCurve(to:CGPoint(x:u+a,y:v+b),
                              control:CGPoint(x:u+a/2-b*0.43,y:v+b/2+a*0.43))
        }
    }
    let x = r.minX, y = r.minY, X = r.maxX, Y = r.maxY
    petals(x+d,y,r.width-2*d,0)
    path.addQuadCurve(to:CGPoint(x:X,y:y+d),control:CGPoint(x:X,y:y))
    petals(X,y+d,0,r.height-2*d)
    path.addQuadCurve(to:CGPoint(x:X-d,y:Y),control:CGPoint(x:X,y:Y))
    petals(X-d,Y,2*d-r.width,0)
    path.addQuadCurve(to:CGPoint(x:x,y:Y-d),control:CGPoint(x:x,y:Y))
    petals(x,Y-d,0,2*d-r.height)
    path.addQuadCurve(to:CGPoint(x:x+d,y:y),control:CGPoint(x:x,y:y))
    return path
}

func needlePhase(tile: CGRect, elapsed: Double) -> Double {
    let duration = max(9,(tile.width+tile.height)/9)
    return (0.055+max(0,elapsed)/duration).truncatingRemainder(dividingBy:1)
}
