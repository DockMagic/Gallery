import SwiftUI

// The canvas includes the free space between this tile and its neighbours.
// Measure the protected content from the tile itself, in actual Dock points.
struct Fit {
    let w, h, lift: CGFloat
    let tile: CGRect
    let side: Bool
    init(_ size: CGSize, _ slot: CGSize, _ side: Bool, _ lift: CGFloat) {
        w = size.width
        h = size.height
        tile = CGRect(x:(size.width-slot.width)/2, y:(size.height-slot.height)/2,
                      width:slot.width, height:slot.height)
        self.side = side
        self.lift = max(0,min(1,lift))
    }

    var compact: Bool { max(w,h) < min(w,h)*1.38 }
    var travel: CGFloat { 4.6*lift }
    var rim: CGFloat { compact ? 1.95 : 2.25 }
    var x: CGFloat {
        let seat: CGFloat = side ? 5.55 : 3.65
        let allowance: CGFloat = compact ? 6.6 : 6.15
        return seat + min(4.6,tile.minX+allowance-seat)*lift
    }
    var top: CGFloat {
        let seat: CGFloat = side ? 4.90 : (compact ? 6.45 : 8.75)
        return seat + min(4.12,tile.minY+6.0-seat)*lift
    }
    var bottom: CGFloat { h-top-0.36*lift }
    var innerBevel: CGFloat {
        min(rim*1.1, tile.minX+7.94-x, tile.minY+7.94-(h-bottom))
    }
    var shadowDrop: CGFloat { 0.68+2.45*lift }
    var mountRadius: CGFloat {
        min(5.15, (min(tile.minX,tile.minY)+7.5)/2, min(w,h)*0.10)
    }
    var mountX: CGFloat { min(tile.minX+7.85-mountRadius, mountRadius+1.55-0.54*lift) }
    var mountY: CGFloat { min(tile.minY+7.85-mountRadius, mountRadius+2.85-0.64*lift) }
    var screwY: CGFloat { h-mountY }
    var jewelRadius: CGFloat { mountRadius-0.45 }

    func outline() -> Path {
        contour(x:x, top:top, bottom:bottom, flare:0.85 + 1.35*lift)
    }

    // Follow the unlifted footprint out to the lip of the case.
    func recess() -> Path {
        let rest = Fit(CGSize(width:w,height:h),tile.size,side,0)
        let open = min(1,lift/0.82)
        let lip: CGFloat = 1.2
        let dx = rest.x + (lip-rest.x)*open
        let dy = rest.top + (lip-rest.top)*open
        return contour(x:dx,top:dy,bottom:h-dy,flare:0.85*(1-open))
    }

    private func contour(x: CGFloat,top: CGFloat,bottom: CGFloat,flare: CGFloat) -> Path {
        // A flared end on each corner keeps the plate on its fixed guides.
        let reach = min(15,min(w-2*x,bottom-top)*0.37)
        var path = Path()
        path.move(to:pt(x+reach,top))
        for i in 0..<4 {
            let dx: CGFloat = (i == 0 || i == 1) ? -1 : 1
            let dy: CGFloat = (i == 0 || i == 3) ? 1 : -1
            func mark(_ a: CGFloat, _ b: CGFloat) -> CGPoint {
                let u = i.isMultiple(of:2) ? a : b
                let v = i.isMultiple(of:2) ? b : a
                return pt((dx > 0 ? x : w-x)+dx*u,(dy > 0 ? top : bottom)+dy*v)
            }
            path.addLine(to:mark(reach,0))
            path.addCurve(to:mark(3,-flare),control1:mark(reach*0.52,0),control2:mark(6,-flare))
            path.addQuadCurve(to:mark(-flare,3),control:mark(-flare,-flare))
            path.addCurve(to:mark(0,reach),control1:mark(-flare,6),control2:mark(0,reach*0.52))
        }
        path.closeSubpath()
        return path
    }
}

// Anchored studs and their short polished guide arms remain outside the image.
func guides(_ g: inout GraphicsContext, _ m: Fit) {
    for mx in [m.mountX,m.w-m.mountX] {
        for my in [m.mountY,m.screwY] {
            let dx: CGFloat = mx < m.w/2 ? 1 : -1
            let dy: CGFloat = my < m.h/2 ? 1 : -1
            var arm = Path()
            arm.move(to:pt(mx,my))
            arm.addLine(to:pt(mx+dx*8,my+dy*9))
            let width = m.mountRadius*1.62
            g.stroke(arm,with:.color(ink(0x362f25)),lineWidth:width+1.4)
            let finish = linear(nickel,pt(mx-dx*3,my+dy*3),pt(mx+dx*3,my-dy*3))
            g.stroke(arm,with:finish,lineWidth:width)
        }
    }
}

func plate(_ g: inout GraphicsContext, _ m: Fit) {
    let w = m.w, h = m.h, b = m.bottom, t = m.top
    let outline = m.outline()
    let d = m.rim
    let points = [m.mountX, w-m.mountX]
    guides(&g,m)
    var shadow = g
    shadow.translateBy(x:0.65*m.lift,y:m.shadowDrop)
    shadow.fill(outline,with:.color(ink(0x160d07).opacity(0.33)))
    for i in 1...3 {
        let spread = CGFloat(i)*(0.22+0.72*m.lift)
        shadow.stroke(outline,with:.color(.black.opacity(0.105)),lineWidth:d+spread)
    }
    g.stroke(outline,with:.color(ink(0x292421)),lineWidth:d+0.78)
    let polish = [0x433928,0xfff6dd,0xffffff,0x62606a,0x413d3c,0xf8eccb,0xffffff,0xb5ab9c,0x6c6153]
    g.fill(outline,with:linear([0xf5f1e4,0xe4ded0,0xf6f1e6,0xddd6c5],pt(0,t),pt(7,b)))
    var satin = g
    satin.clip(to:outline)
    let pitch: CGFloat = (m.side ? 13.5 : 12)*(1-0.035*m.lift)
    var x: CGFloat = -pitch*2 - m.travel*0.22
    while x < w+pitch+0.22*h {
        let stripe = Path { p in
            p.move(to:pt(x,0))
            p.addLine(to:pt(x+pitch,0))
            p.addLine(to:pt(x+pitch-0.22*h,h))
            p.addLine(to:pt(x-0.22*h,h))
            p.closeSubpath()
        }
        satin.fill(stripe,with:.linearGradient(Gradient(colors:[ink(0x605030).opacity(0.043),.clear,.white.opacity(0.18)]),
                                            startPoint:pt(x,0),endPoint:pt(x+pitch*0.956,pitch*0.21)))
        x += pitch
    }
    let inside = m.innerBevel
    satin.stroke(outline,with:.color(ink(0x625139).opacity(0.88)),lineWidth:inside*2)
    satin.stroke(outline,with:linear([0xfffefa,0x928572,0xfdf6db,0xfffefa,0x6b5944],pt(0,t),pt(0,b)),lineWidth:max(0.1,inside*2-0.55))
    g.stroke(outline,with:linear(polish,pt(0,t),pt(w*0.39,b)),lineWidth:d)
    g.stroke(outline,with:linear([0xffffff,0xc2b9aa,0x6b655a,0x302b24],pt(0,t),pt(0,b)),lineWidth:0.42)
    for (i,x) in points.enumerated() {
        var screw = g
        screw.translateBy(x:x,y:m.screwY)
        let r = m.mountRadius-1.15
        screw.fill(disc(0,0,r+1.0),with:turned(nickel,0,0))
        screw.fill(disc(0,0,r+0.55),with:.color(ink(0x19151a)))
        screw.fill(disc(0,0,r),with:turned([0x17253e,0x406c9e,0x193155,0x0a152a,0x557da2,0x132748,0x17253e],0,0))
        screw.rotate(by:.radians((i == 0 ? -0.65 : 0.28) + m.lift*0.82))
        let slot = Path(roundedRect:CGRect(x:-r*0.89,y:-0.86,width:r*1.78,height:1.72),cornerRadius:0.48)
        screw.stroke(slot,with:.color(ink(0xabc8db)),lineWidth:0.68)
        screw.fill(slot,with:.color(ink(0x060c14)))
    }
    for (i,x) in points.enumerated() {
        ruby(&g,x,m.mountY,m.jewelRadius,angle:i == 0 ? 0.4 : -0.5)
    }
}

func ruby(_ g: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, angle: Double) {
    g.fill(disc(x,y,r+0.45),with:.color(ink(0x382314)))
    g.fill(disc(x,y,r+0.04),with:turned(gilt,x,y,angle))
    g.fill(disc(x,y,r*0.79),with:linear([0x602502,0xda912b,0xffe087],pt(x,y-r),pt(x,y+r)))
    g.fill(disc(x,y,r*0.68),with:.color(ink(0x460316)))
    g.fill(disc(x,y,r*0.65),with:.radialGradient(grad([0xff9a9d,0xfe124b,0xb60030,0x61001c]),center:pt(x+0.17*r,y+0.32*r),startRadius:0,endRadius:r*0.8))
    g.stroke(disc(x,y,r*0.36),with:.color(ink(0xff7496).opacity(0.72)),lineWidth:r*0.068)
    g.fill(disc(x,y,r*0.21),with:.color(ink(0x520021)))
    g.fill(disc(x-0.24*r,y-0.32*r,r*0.145),with:.color(ink(0xffefd9)))
}
