import SwiftUI

struct Plate {
    let size: CGSize
    let side: Bool
    var w: CGFloat { size.width }
    var h: CGFloat { size.height }
    var compact: Bool { side ? h < w * 0.86 : w < 1.48*h }
    var margin: CGFloat { side ? (h < 75 ? 0.2 : 1.0) : -2.0 }
    // Draw the compact cord farther out where a gauge occupies the entire face.
    var rimX: CGFloat { compact ? max(-3.6, min(margin, w/2-clearRadius-2.8)) : margin }
    var rimY: CGFloat { compact ? max(side ? -1.4 : -3.6, min(top, h/2-clearRadius-2.7)) : top }
    var top: CGFloat { side ? -0.55 : -0.65 }
    var band: CGFloat {
        if compact { return side ? 4 : min(5, h * 0.072) }
        return side ? min(9,h*0.1) : min(8.6,h*0.138)
    }
    var rail: CGFloat { side ? min(h < 75 ? 4.7 : 6,w*0.08) : 3.3 }
    var outer: CGRect { CGRect(origin:.zero,size:size).insetBy(dx:rimX, dy:rimY) }
    var well: CGRect { outer.insetBy(dx:rail,dy:band) }
    var corner: CGFloat { min(11,min(w,h)*0.18) }
    var clearRadius: CGFloat { compact ? 8 + min(w,h)*0.37 : 0 }
    var diameter: CGFloat {
        if compact { return min(13,min(w,h)*0.212) }
        return side ? min(17,h*0.175) : min(13,h*0.158)
    }

    var sweep: Sweep {
        Sweep(bounds: CGRect(origin:.zero,size:size).insetBy(dx:side ? -2 : -4.9, dy:side ? -3.1 : -4.9))
    }

    func base(_ g: inout GraphicsContext) {
        let outline = Path(roundedRect:outer,cornerRadius:corner)
        g.thread(outline,wool(0x320e0a,0.83),1.8)
        g.fill(outline,with:.linearGradient(Gradient(colors:[wool(0x432016),wool(0x532c1e),wool(0x492418)]),
              startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
    }

    // The same cut is mirrored on the other half of the felt. Its long tail
    // flows into the top seam, and its root meets the binding at the corner.
    static let horn: Path = {
        var p = Path()
        p.move(to:CGPoint(x:19,y:0))
        p.addLine(to:CGPoint(x:6,y:0))
        p.addCurve(to:CGPoint(x:0,y:5.6),control1:CGPoint(x:2,y:0),control2:CGPoint(x:0,y:2.3))
        p.addCurve(to:CGPoint(x:5.6,y:11),control1:CGPoint(x:0,y:8.8),control2:CGPoint(x:2.25,y:11))
        p.addCurve(to:CGPoint(x:9.8,y:6.8),control1:CGPoint(x:8.45,y:11),control2:CGPoint(x:9.8,y:8.9))
        p.addCurve(to:CGPoint(x:4.3,y:6.65),control1:CGPoint(x:9.8,y:3),control2:CGPoint(x:4.5,y:3))
        p.addCurve(to:CGPoint(x:6.7,y:6.95),control1:CGPoint(x:4.2,y:8.2),control2:CGPoint(x:6.3,y:8.5))
        p.addCurve(to:CGPoint(x:2.55,y:5.8),control1:CGPoint(x:6.5,y:10.3),control2:CGPoint(x:2.55,y:9.35))
        p.addCurve(to:CGPoint(x:9.7,y:3.6),control1:CGPoint(x:2.55,y:2.55),control2:CGPoint(x:6.9,y:1.4))
        p.addCurve(to:CGPoint(x:19,y:0),control1:CGPoint(x:14,y:6.65),control2:CGPoint(x:16,y:1.85))
        p.closeSubpath()
        return p
    }()

    func cuts() -> (horns: Path, beds: Path) {
        var horns = Path()
        var beds = Path()
        for x in [CGFloat(1), -1] {
            for y in [CGFloat(1), -1] {
                let a = diameter * (1 + 0.026*y)
                let sx = min((w/2-margin)/19, a * (side ? 1.1 : 1.18)/11)
                let offset = top - (side ? 0.45 : 1.55)
                let start = margin + (side ? 0.25 : 0)
                let t = CGAffineTransform(translationX:x>0 ? start : w-start, y:y>0 ? offset : h-offset)
                    .scaledBy(x:x*sx,y:y*a/11)
                horns.addPath(Self.horn,transform:t)
                beds.addEllipse(in:CGRect(x:-1.12,y:-0.67,width:13.1,height:12.6),transform:t)
            }
        }
        return (horns,beds)
    }

    func sew(_ g: inout GraphicsContext, reverse: Bool, pressure: CGFloat) {
        let shade = wool(0x280e09)
        let field = wool(reverse ? 0xffe2b2 : 0x502315)
        let cord = wool(reverse ? 0x502315 : 0xffe2b2)
        let light = wool(reverse ? 0x84422d : 0xfff3d6)
        let rim = Path(roundedRect:outer,cornerRadius:corner)
        let inside = Path(roundedRect:well,cornerRadius: max(2,corner-rail))
        var surround = rim
        surround.addPath(inside)
        g.fill(surround,with:.color(field),style:FillStyle(eoFill:true))
        g.thread(inside,shade.opacity(0.8),1.35)
        let center = Path(roundedRect:outer.insetBy(dx:rail/2,dy:band/2),cornerRadius:corner-rail/2)
        let thick = band * (reverse ? 0.43 : 0.63) * (1 - 0.56*pressure)
        var seam = g
        seam.clip(to:surround,style:FillStyle(eoFill:true))
        seam.thread(center,shade.opacity(reverse ? 0.1 : 0.54),thick+1.3)
        seam.thread(center,cord,thick)
        seam.translateBy(x:0,y:-thick*0.28)
        seam.thread(center,light.opacity(0.85),thick*0.34)

        if compact {
            // This welt follows the contour of the protected disk. It
            // tapers to the binding at the closest points on a narrow Dock.
            var arc = g
            arc.clip(to:rim)
            let r = clearRadius + 1.6
            let curve = Path(ellipseIn:CGRect(x:w/2-r,y:h/2-r,width:2*r,height:2*r))
            arc.clip(to:surround,style:FillStyle(eoFill:true))
            arc.thread(curve,cord,3.2-1.8*pressure)
        }

        if !compact || side { attach(&g) }
        let (scroll, beds) = cuts()
        g.thread(beds,shade,1.55)
        g.fill(beds,with:.color(field))
        g.thread(scroll,field,reverse ? 2.1 : 1.5)
        g.thread(scroll,shade.opacity(reverse ? 0.08 : 0.6),0.75)
        g.fill(scroll,with:.color(cord))
        var edge = g
        edge.clip(to:scroll)
        edge.translateBy(x:0.35,y:0.9)
        edge.thread(scroll,light.opacity(0.6),0.8)
    }

    private func attach(_ g: inout GraphicsContext) {
        // A pair of folded red bindings crosses the edge at each horn root.
        for x in [CGFloat(1), -1] {
            for y in [CGFloat(1), -1] {
                var joint = g
                joint.translateBy(x:x>0 ? margin : w-margin,y:y>0 ? top : h-top)
                joint.scaleBy(x:x,y:y)
                if side {
                    joint.rotate(by:.degrees(90))
                    joint.scaleBy(x:1,y:-1)
                }
                let k = diameter
                let reach = side ? rail : band
                var fold = Path()
                fold.move(to:CGPoint(x:0.62*k, y:-1.5))
                fold.addLine(to:CGPoint(x:1.7*k, y:-1.5))
                fold.addQuadCurve(to:CGPoint(x:1.06*k,y:reach*0.97),
                                  control:CGPoint(x:k*1.28,y:reach*0.24))
                fold.addLine(to:CGPoint(x:0.62*k,y:-1.5))
                joint.thread(fold,wool(0x440f12),1.4)
                joint.fill(fold,with:.linearGradient(Gradient(colors:[wool(0xc03834),wool(0x821929)]),
                            startPoint:.zero,endPoint:CGPoint(x:0,y:reach)))
            }
        }
    }
}

// Trace the two halves of the rectangle, starting at the left midpoint.
// Each boundary runs up/down, across, then back to the right midpoint.
struct Sweep {
    var bounds: CGRect
    var distance: CGFloat { bounds.width + bounds.height }
    func mask(_ t: CGFloat) -> Path {
        let d = distance*t
        let u = bounds.height/2
        let v = bounds.width
        let first = min(u,d)
        let along = min(v,max(0,d-u))
        let last = min(u,max(0,d-u-v))
        var p = Path()
        p.move(to:CGPoint(x:bounds.minX,y:bounds.midY-first))
        if last > 0 { p.addLine(to:CGPoint(x:bounds.maxX,y:bounds.minY)) }
        p.addLine(to:CGPoint(x:bounds.minX+along,y:bounds.midY-first+last))
        p.addLine(to:CGPoint(x:bounds.midX,y:bounds.midY))
        p.addLine(to:CGPoint(x:bounds.minX+along,y:bounds.midY+first-last))
        if last > 0 { p.addLine(to:CGPoint(x:bounds.maxX,y:bounds.maxY)) }
        p.addLine(to:CGPoint(x:bounds.minX,y:bounds.midY+first))
        p.closeSubpath()
        return p
    }
}

struct Inlay: View, Animatable {
    var plate: Plate
    var phase: CGFloat
    var pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(phase,pressure) }
        set { phase = newValue.first; pressure = newValue.second }
    }
    var body: some View {
        Canvas { g,_ in
            g.translateBy(x:5,y:5)
            if plate.compact {
                let r = plate.clearRadius
                let hole = CGRect(x:plate.w/2-r,y:plate.h/2-r,width:2*r,height:2*r)
                g.clip(to:Path(ellipseIn:hole),options:.inverse)
            }
            if phase < 1 { plate.sew(&g,reverse:false,pressure:pressure) }
            if phase > 0 {
                if phase < 1 {
                    let sweep = plate.sweep
                    g.clip(to:sweep.mask(phase))
                }
                plate.sew(&g,reverse:true,pressure:pressure)
            }
        }
    }
}
