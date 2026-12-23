import SwiftUI

// Local x follows the bar. Local y increases from the key toward the opposite seam.
struct TinSize {
    let w, h: CGFloat
    let side: Bool
    let index: Int

    var wide: Bool { w > 1.45*h }
    var scale: CGFloat { min(1.42, max(0.74, h/62)) }
    var radius: CGFloat { min(min(w,h)*0.24, 14*scale) }
    var box: CGRect {
        let dx:CGFloat = side ? -0.32 : (wide ? 2.64 : 2.15)
        let dy:CGFloat = side ? 1.0 : 0.8
        return CGRect(x:-dx,y:dy,width:w+2*dx,height:h-2*dy)
    }
    var relief: CGFloat { min(1.3,scale) * (side ? 1.12 : 1) }
    var keyScale: CGFloat { min(1.21, w/41, h/40, max(0.86, h/58)) }
    var reach: CGFloat { min(w*0.86, (wide ? [116,135,108][index%3] : 78)*keyScale) }
    // Leave the roll full size while seating the smaller side key on the straight rim.
    var handle: CGFloat { side ? min(0.91, keyScale*0.76) : (wide ? keyScale : 0.93*keyScale) }
    var end: CGFloat { w - (side ? radius*0.8 : min(w*0.068, radius*1.32)) }
    var start: CGFloat { side ? max(w*0.095,end-reach) : end-reach }
    var joint: CGFloat { end - (side ? 20 : 19)*handle }

    func makeLid(_ g: inout GraphicsContext) {
        let r = box
        let s = relief
        func contour(_ dx:CGFloat,_ dy:CGFloat) -> Path {
            rounded(r.insetBy(dx:dx,dy:dy), radius - (dx+dy)*0.5)
        }
        let shell = contour(0,0)
        for j in 1...4 {
            let d = CGFloat(j)*0.43
            g.fill(rounded(r.insetBy(dx:-0.46*d,dy:-d).offsetBy(dx:0,dy:0.97),radius+d),
                   with:.color(ink(0x032125,0.17)))
        }
        g.fill(shell,with:down(r,[0x273338,0x122029,0x354046]))
        let shine: [Int] = [0x718087,0xfaffff,0xc3c9c7,0x859298,0xe4e9eb,0xffffff,0x738088,0xb8bebb,0xffffff,0x80898b,0xe5ebea]
        let lean = h * [0.34,-0.22,0.14][index%3]
        let reflected = ramp(shine,point(-lean/2,0),point(w+lean/2,lean))
        // Outer roll, hollow, and the bright return of the double seam.
        let dx = wide ? min(0.73,s) : min(1.02,s)
        g.fill(contour(0.74*dx,0.83*s),with:reflected)
        g.stroke(contour(1.18*dx,1.38*s),with:down(r,[0xffffff,0xa7aca8,0x535e62]),lineWidth:0.86*s)
        g.fill(contour(2.22*dx,2.9*s),with:down(r,[0x435055,0x788589,0x344248]))
        g.fill(contour(3.17*dx,4.05*s),with:reflected)
        g.fill(contour(4.04*dx,5.35*s),with:down(r,[0x747f82,0xced4d3,0xfaffff]))
        let well = contour(4.56*dx,6.65*s)
        g.fill(well,with:ramp([0xc2cccf,0xe8eceb,0xd6dcde,0xe5e8e7,0xc2cbcd],
                                point(0,h*0.08),point(w,h*0.58)))
        var brushed = g
        brushed.clip(to:well)
        var grain = Path()
        for j in 0..<Int(h*1.6) {
            let y = CGFloat(j)*0.63
            let x = CGFloat((j*41)%63)-63
            for k in 0...Int(w/63) {
                let a = x+CGFloat(k)*63
                grain.move(to:point(a,y))
                grain.addLine(to:point(a+CGFloat(22+(j*17)%38),y))
            }
        }
        brushed.stroke(grain,with:.color(.white.opacity(0.23)),lineWidth:0.38)
        // Pressed, round-ended beads die out before the corners and the key.
        let inset = min(radius*1.12,w*0.23)
        func swage(_ left: CGFloat, _ right: CGFloat, _ y: CGFloat) {
            guard right-left > 9 else { return }
            let groove = CGRect(x:left,y:y-1.9*s,width:right-left,height:3.8*s)
            g.fill(rounded(groove,2*s),with:down(groove,[0x627178,0xfffefd,0xe1e7e7,0x728085,0xbbc6ca]))
        }
        swage(inset, w-inset, h-7.4*s)
        score(&g, inset: dx)
    }

    // The pressed lip follows the round shoulder. Its bevel blends into the side
    // wall and narrows to a flat tongue under the slotted end of the key.
    func score(_ g: inout GraphicsContext, inset: CGFloat) {
        let left = box.minX + 4.3*inset
        let top = axis(0,0)
        let bend = min(radius*0.72, joint-left-4*handle)
        let foot = top + bend
        let depth = min(3.8*relief, bend*0.68)
        let nose = joint + 1.25*handle
        var tongue = Path()
        tongue.move(to:point(left, foot))
        tongue.addQuadCurve(to:point(left+bend, top),control:point(left,top))
        tongue.addLine(to:point(joint-3*handle,top))
        tongue.addQuadCurve(to:point(nose,top-depth*0.32),control:point(joint,top))
        tongue.addQuadCurve(to:point(nose,top+depth*0.6),control:point(nose+handle,top))
        tongue.addQuadCurve(to:point(joint-4*handle,top+depth),control:point(joint,top+depth))
        tongue.addLine(to:point(left+bend,top+depth))
        tongue.addQuadCurve(to:point(left,foot),control:point(left+depth*0.55,top+depth))
        tongue.closeSubpath()
        let light = Gradient(colors:[.clear, .white.opacity(0.75), .white.opacity(0.25)])
        let shade = Gradient(colors:[.clear, ink(0x526166,0.58), ink(0x536164,0.78)])
        let a = point(left,foot)
        let b = point(left,top)
        g.fill(tongue,with:.linearGradient(light,startPoint:a,endPoint:b))
        g.stroke(tongue.applying(.init(translationX:0,y:0.8*relief)),
                 with:.linearGradient(light,startPoint:a,endPoint:b),lineWidth:1.45*relief)
        g.stroke(tongue,with:.linearGradient(shade,startPoint:a,endPoint:b),lineWidth:0.95*relief)
    }
}
