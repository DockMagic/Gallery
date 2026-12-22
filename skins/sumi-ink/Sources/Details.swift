import SwiftUI

struct Details {
    var pine: CGRect?
    var seal: CGRect?
    var boat: CGRect?
    let side: Bool

    init(size s: CGSize, side: Bool, tiles: [CGRect], divider: CGRect?, pin: CGRect?, buttons: [CGRect]) {
        self.side = side
        let bounds = CGRect(origin: .zero,size: s)
        let blocked = tiles + buttons + [divider,pin].compactMap { $0 }
        func fit(_ area: CGRect, _ ratio: CGFloat, _ minWidth: CGFloat, _ maxWidth: CGFloat) -> CGRect? {
            guard area.size.width > 0, area.size.height > 0 else { return nil }
            let w = min(area.width,area.height*ratio,maxWidth)
            let h = w / ratio
            let r = CGRect(x: area.midX-w/2,y: area.midY-h/2,width:w,height:h)
            guard w >= minWidth, bounds.contains(r), !blocked.contains(where:{ $0.intersects(r) }) else { return nil }
            return r
        }
        let buttonsBox = buttons.reduce(CGRect.null) { $0.union($1) }
        if side {
            let end = min(tiles.map(\.minY).min() ?? s.width*0.32, s.width*0.36)
            let left = pin?.minX ?? s.width/2
            let right = pin?.maxX ?? s.width/2
            let margin = min(3, s.width*0.052)
            pine = fit(CGRect(x:margin,y:2,width:left-margin-0.65,height:end-3),1.42,13,42)
            seal = fit(CGRect(x:right+1,y:3,width:s.width-right-5,height:end-5),0.86,7,14)
            if let d = divider, !buttonsBox.isNull {
                boat = fit(CGRect(x:0,y:d.maxY+0.6,width:s.width,height:buttonsBox.minY-d.maxY-1.2),3,17,36)
            }
        } else {
            // Reserve the outside margin for the branch, beyond both buttons.
            let last = tiles.map(\.maxX).max() ?? 0
            let right = max(last, buttonsBox.maxX, divider?.maxX ?? 0)
            let margin = min(2, s.height*0.026)
            let blank = s.width-right
            let gap = min(5, blank*0.19)
            let outer = CGRect(x:right+gap,y:margin,width:blank-gap-margin,height:s.height-2*margin)
            pine = fit(outer,0.58,10,36)
            let leading = tiles.map(\.minX).min() ?? s.height*0.18
            seal = fit(CGRect(x:1,y:s.height*0.16,width:leading-2,height:s.height*0.29),0.86,7,18)
            if seal == nil, let b = pine {
                seal = fit(CGRect(x:outer.minX,y:margin,width:outer.width,height:b.minY-margin-1),0.86,7,13)
            }

            // A shallow hull fits the open water below the first tile, well
            // away from the controls. Leave the water empty on tiny Docks.
            let waterline = tiles.map(\.maxY).max() ?? s.height*0.88
            let span = min(last-leading, s.height*2.7)
            let water = CGRect(x:leading, y:waterline+0.25, width:span, height:s.height-waterline-0.5)
            boat = fit(water,4.8,18,32)
        }
    }

    private func clearing(_ g: inout GraphicsContext, around rect: CGRect, x: CGFloat, y: CGFloat) {
        var wash = g
        wash.translateBy(x:rect.midX,y:rect.midY)
        wash.scaleBy(x:rect.width*x, y:rect.height*y)
        let colors = Gradient(colors:[Pigment.paper, Pigment.paper.opacity(0.78), Pigment.paper.opacity(0)])
        wash.fill(Path(ellipseIn:CGRect(x:-1,y:-1,width:2,height:2)),
                  with:.radialGradient(colors,center:.zero,startRadius:0,endRadius:1))
    }

    func paint(_ g: inout GraphicsContext) {
        if let r = pine {
            clearing(&g, around:r, x:1.08, y:0.88)
            var p = g
            p.translateBy(x:side ? r.minX : r.maxX,y:r.minY)
            p.scaleBy(x:(side ? 1 : -1)*r.width/40,y:r.height/(side ? 28 : 69))
            branch(&p)
        }
        if let r = seal {
            var stamp = g
            stamp.translateBy(x:r.minX, y:r.minY)
            stamp.scaleBy(x:r.width/20, y:r.height/23)
            var brush = Brush(seed:88)
            var outline = Path()
            outline.move(to:CGPoint(x:1,y:2))
            for i in 1..<19 { outline.addLine(to:CGPoint(x:CGFloat(i),y:1.5+brush.jitter()*0.55)) }
            for i in 2..<22 { outline.addLine(to:CGPoint(x:18.7+brush.jitter()*0.6,y:CGFloat(i))) }
            for i in (1..<19).reversed() { outline.addLine(to:CGPoint(x:CGFloat(i),y:21.4+brush.jitter()*0.65)) }
            outline.closeSubpath()
            stamp.fill(outline,with:.color(Pigment.cinnabar.opacity(0.93)))
            stamp.stroke(Path(roundedRect:CGRect(x:3.1,y:3.5,width:13.6,height:16.1),cornerRadius:1),
                         with:.color(Pigment.paper.opacity(0.8)),lineWidth:1.25)
            for _ in 0..<34 {
                let f = CGRect(x:1+brush.random()*17,y:2+brush.random()*19,width:1.1,height:0.85)
                stamp.fill(Path(ellipseIn:f),with:.color(Pigment.paper.opacity(0.43)))
            }
        }
        if let r = boat {
            clearing(&g, around:r, x:1.85, y:side ? 1.2 : 2.4)
            var p = g
            p.translateBy(x:r.minX,y:r.minY)
            p.scaleBy(x:r.width/36,y:r.height/(side ? 12 : 10.5))
            p.opacity = 0.58
            var skiff = Path()
            skiff.move(to:CGPoint(x:0,y:3))
            skiff.addQuadCurve(to:CGPoint(x:36,y:3),control:CGPoint(x:18,y:9))
            skiff.addLine(to:CGPoint(x:30,y:9))
            skiff.addLine(to:CGPoint(x:6,y:9))
            skiff.closeSubpath()
            skiff.move(to:CGPoint(x:14,y:7))
            skiff.addCurve(to:CGPoint(x:27,y:7),control1:CGPoint(x:15,y:-1),control2:CGPoint(x:24,y:-1))
            skiff.closeSubpath()
            p.fill(skiff,with:.color(Pigment.soot))
            if side {
                p.fill(Path(ellipseIn:CGRect(x:4,y:10,width:28,height:1.5)),with:.color(Pigment.stone.opacity(0.6)))
            } else {
                var wake = Path()
                wake.addEllipse(in:CGRect(x:-13,y:7.4,width:15,height:1.2))
                wake.addEllipse(in:CGRect(x:32,y:8,width:21,height:1.1))
                wake.addEllipse(in:CGRect(x:39,y:4,width:8,height:1))
                p.fill(wake,with:.color(Pigment.stone.opacity(0.68)))
            }
        }
    }

    private func branch(_ p: inout GraphicsContext) {
        var brush = Brush(seed: 42)
        let ink = Pigment.soot
        func twig(_ vertices: [(CGFloat,CGFloat)], _ width: CGFloat) {
            var path = Path()
            for (i,v) in vertices.enumerated() {
                let pt = CGPoint(x:v.0,y:v.1)
                if i == 0 { path.move(to:pt) } else { path.addLine(to:pt) }
            }
            p.stroke(path,with:.color(ink),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
        }
        func fan(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
            for j in 0..<27 {
                let a = CGFloat(j)*3.32/26 - 0.09 + brush.jitter()*0.12
                let r = radius*(0.52+brush.random()*0.46)
                var needle = Path()
                needle.move(to:CGPoint(x:x,y:y))
                needle.addQuadCurve(to:CGPoint(x:x+r*cos(a),y:y-r*sin(a)*0.77),
                                    control:CGPoint(x:x+cos(a)*r*0.39,y:y-r*0.55))
                p.stroke(needle,with:.color(ink.opacity(0.63+brush.random()*0.36)),lineWidth:1.12)
            }
        }
        if !side {
            twig([(12,65),(13,56),(22,46),(20,38),(22,30),(16,23)],4.4)
            twig([(10,66),(10,56),(18,46),(18,38)],1.4)
            twig([(21,43),(30,37),(31,32)],2.2)
            twig([(20,34),(11,32),(9,27)],2.1)
            fan(30,33,9)
            fan(9,28,8)
        }
        twig([(2,26),(9,23),(17,23),(25,14),(31,13)],2.65)
        twig([(19,21),(16,15),(11,12)],1.85)
        twig([(24,15),(21,8)],1.6)
        twig([(24,16),(28,22),(33,21)],1.3)
        fan(10,13,9)
        fan(21,9,10)
        fan(31,14,8)
        fan(32,21,7)
    }
}
