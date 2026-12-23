import SwiftUI
import DockMagicKit

struct BarAxis {
    let side: Bool
    let depth: CGFloat
    let length: CGFloat

    init(_ c: SkinContext) {
        side = c.edge != .bottom
        depth = side ? c.size.width : c.size.height
        length = side ? c.size.height : c.size.width
    }

    func along(_ r: CGRect) -> CGRect {
        side ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
    }

    func half(_ g: GraphicsContext, lower: Bool) -> GraphicsContext {
        var ctx = g
        if side { ctx.concatenate(CGAffineTransform(a: 0,b: 1,c: 1,d: 0,tx: 0,ty: 0)) }
        if lower {
            ctx.translateBy(x: 0,y: depth)
            ctx.scaleBy(x: 1,y: -1)
        }
        return ctx
    }
}

struct Plate {
    let slot: CGRect
    let side: Bool
    let depth: CGFloat
    let index: Int
    var width: CGFloat { slot.width }
    var compact: Bool { width <= 43.5 * scale }
    var scale: CGFloat { max(0.1,min(1.6, depth / (side ? 56 : 48))) }
    var rim: CGFloat { (compact ? 2.6 : side ? 5.2 : 7.1) * scale }

    // A narrow gauge needs the central section of each rail to bow outwards.
    func room(at x: CGFloat) -> CGFloat {
        let s = scale
        if compact {
            let radius = min(width * 0.375, 15 * s) + 8 * s
            let dx = abs(x - width/2)
            let clearance = depth/2 - sqrt(max(0, radius*radius - dx*dx))
            return min(10*s, max(1*s,clearance))
        }
        return (side ? 5.85 : 9.45) * s
    }

    func drawFace(_ g: GraphicsContext) {
        let s = scale
        let inset = (compact ? 2.5 : side ? -0.25 : 0.25) * s
        let rect = CGRect(x: slot.minX-inset, y: rim, width: width+2*inset, height: depth-2*rim)
        let shape = Path(roundedRect: rect, cornerRadius: compact ? min(rect.height,rect.width)*0.49 : min(12*s,width*0.26))
        g.line(shape, Clay.body, 3.2*s)
        g.line(shape, Clay.shadow.opacity(0.7), 1.55*s)
        g.wash(shape, [Clay.deep, Clay.blue, Clay.deep], pt(0,rect.minY),pt(0,rect.maxY))
    }

    // One strip of slip is shared by both neighbours. At a round face the
    // centre of the joint bows into the spare margin of the adjoining plate.
    func joint(_ g: GraphicsContext, after previous: Plate?, tail: Bool = false) {
        let s = scale
        let gap = previous.map { max(0,slot.minX - $0.slot.maxX) } ?? (side ? 3.6 : 5.5)
        let origin = tail ? slot.maxX+gap/2 : slot.minX-gap/2
        let offset = max(0,4*s-gap/2)
        let shift = compact ? (tail ? offset : -offset) : previous?.compact == true ? offset : 0
        var ctx = g
        ctx.translateBy(x:origin,y:0)
        let middle = depth/2
        var join = Path()
        join.move(to: pt(0,3.5*s))
        join.addCurve(to:pt(shift,middle),control1:pt(0,14*s),control2:pt(shift,middle-8*s))
        ctx.line(join.offsetBy(dx:0.65*s,dy:0),Clay.shade,2.1*s)
        ctx.line(join, Clay.slip,1.12*s)
        if shift == 0 {
            let bw = (side ? 2.9 : 2.35)*s
            ctx.bead(0,middle-3.6*s,bw,6*s)
            ctx.bead(0,middle-10.5*s,bw,5.7*s)
        }
        ctx.bead(0,4*s,4.5*s,4.5*s)
    }

    func fixedEdge(_ g: GraphicsContext, lower: Bool) {
        let s = scale
        var ctx = g
        ctx.translateBy(x: slot.minX,y: 0)
        let seed = CGFloat(index*7 + (lower ? 3 : 0))
        let base = (side ? 4.12 : 5.1)*s
        var stem = Path()
        stem.move(to: pt(-2*s,base))
        if compact {
            let mid = width/2
            let limit = room(at: mid)
            let neck = min(base, limit-0.48*s)
            stem.addQuadCurve(to:pt(mid,neck),control:pt(mid*0.38,neck))
            stem.addQuadCurve(to:pt(width+2*s,base),control:pt(width-mid*0.38,neck))
        } else {
            stem.addLine(to:pt(width+2*s,base))
        }
        ctx.line(stem.offsetBy(dx:0,dy:0.68*s),Clay.shadow.opacity(0.9),1.8*s)
        ctx.line(stem,Clay.slip,(compact && !side ? 0.84 : 1.05)*s)

        if !compact || side {
            ctx.frieze(from: 0, to: width, at: 1.58*s, scale: s, seed:seed)
            let inset = min(9*s,width*0.23)
            let count = max(1,Int(((width-2*inset)/(10.5*s)).rounded()))
            let step = (width-2*inset)/CGFloat(count)
            for i in 0..<count {
                let phase = seed+CGFloat(i)*2.21
                let x = inset + (CGFloat(i)+0.5)*step + 0.64*s*sin(phase)
                let height: CGFloat = (compact ? 2.38 : side ? 2.88 : 3.45)
                ctx.bead(x,compact ? 3.74*s : base,(5.45+0.6*cos(phase))*s,
                         (height+0.12*sin(phase))*s,lift:0.64)
            }
        }

        for end in [false,true] {
            var corner = ctx
            if end {
                corner.translateBy(x: width,y:0)
                corner.scaleBy(x:-1,y:1)
            }
            let k = min(s,width/40)
            let j: CGFloat = side ? 1.7 : 2.75
            let variation = cos(seed + (end ? 1 : 0))
            let fan = (side ? (compact ? 8.8 : 10) : compact ? 6.7 : 9)*k
            corner.leaf(-j,4*s,fan,6.6*k,47+5*variation,band:(1*s)...((side ? 12.7 : 9.1)*s))
            let upper = compact ? (side ? 6.5 : 3.25) : 6.5
            corner.leaf(-j,3.6*s,(12+variation)*k,5.45*k,12+variation*3,
                        band:(0.85*s)...(CGFloat(upper)*s))
        }
    }
}

extension GraphicsContext {
    // A low, narrow band on the outer lip, distinct from the tile's rolled edge.
    func frieze(from start: CGFloat, to end: CGFloat, at y: CGFloat,
                scale s: CGFloat, seed: CGFloat, prominent: Bool = false) {
        guard end > start, s > 0 else { return }
        let run = end-start
        let count = max(1,Int((run/(21*s)).rounded()))
        let pitch = run/CGFloat(count)
        var linePath = Path()
        linePath.move(to:pt(start,y))
        linePath.addLine(to:pt(end,y))
        var g = self
        g.opacity = prominent ? 1 : 0.75
        g.line(linePath, Clay.grey, s)
        let half = (prominent ? 2.35 : 1.23)*s
        for i in 0..<count {
            let phase = CGFloat(i)*2.51 + seed
            let x = start + CGFloat(i)*pitch
            let length = min(14*s,pitch*(0.60+0.07*sin(phase)))
            g.leaf(x,y,length,2.3*half,8+4*cos(phase),lift:0.52,band:(y-half)...(y+half))
            let space = pitch-length
            if space > 3*s {
                g.bead(x+length+space*0.49,y,min(space*0.73,5*s),1.87*half,lift:0.46)
            }
        }
    }

    func seat(_ rect: CGRect) {
        let d = min(rect.width,rect.height)
        let r = CGRect(x:rect.midX-d*0.425,y:rect.midY-d*0.425,width:d*0.85,height:d*0.85)
        let rim = Path(ellipseIn:r.insetBy(dx:-2.0,dy:-2.0))
        raised(rim,0.75)
        wash(rim,[Clay.white,Clay.grey,Clay.slip],pt(r.midX,r.minY),pt(r.midX,r.maxY))
        let inside = Path(ellipseIn:r)
        line(inside,Clay.shadow,0.72)
        wash(inside,[Clay.deep,Clay.blue,Clay.body],pt(0,r.minY),pt(0,r.maxY+3))
    }
}

extension BarAxis {
    func trim(_ g: GraphicsContext, first: CGFloat, last: CGFloat) {
        for trailing in [false,true] {
            var ctx = g
            if trailing { ctx.translateBy(x:length,y:0); ctx.scaleBy(x:-1,y:1) }
            let gap = trailing ? length-last : first
            let s = max(0.1,min(1.4,depth/(side ? 56 : 48)))
            let pinEnd = side && !trailing
            let inset: CGFloat = side ? 3.7*s : 2.9*s
            let y: CGFloat = side ? 3.5*s : 2.55*s
            let stop = depth/2 - (pinEnd ? 8*s : 0)
            var rim = Path()
            rim.move(to:pt(inset,stop))
            rim.addLine(to:pt(inset,9*s))
            rim.addQuadCurve(to:pt(9*s,y),control:pt(inset,y))
            rim.addLine(to:pt(max(9*s,gap),y))
            ctx.line(rim.offsetBy(dx:0,dy:0.7*s),Clay.shadow,2*s)
            ctx.line(rim,Clay.slip,1.25*s)
            if pinEnd {
                var link = Path()
                link.move(to:pt(inset,stop))
                link.addQuadCurve(to:pt(6*s,depth/2-6.3*s),control:pt(inset,depth/2-6.4*s))
                ctx.line(link,Clay.slip,1.3*s)
            }
            if gap > 11*s {
                ctx.frieze(from:6*s,to:gap-1.8*s,at:y,scale:s,seed:1.5,prominent:true)
                ctx.leaf(4*s,4.3*s,side ? 8.6*s : 7.7*s,5.1*s,48)
            }
            var endBand = ctx
            endBand.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0))
            let span = stop - 5*s
            endBand.leaf(5*s,inset,span*0.78,6.1*s,10,band:(0.57*s)...(inset+2.65*s))
            endBand.bead(stop-span*0.14,inset,span*0.25,4.1*s)
        }
    }
}
