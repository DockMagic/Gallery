import SwiftUI

struct Tube {
    let box: CGRect
    let glass: CGRect
    let socket: CGRect
    let coil: Path
    let mesh: Path
    let screen: Path
    let unit: CGFloat

    init(tile: CGRect, side: Bool, size: CGSize, obstacles: [CGRect]) {
        var r = tile.insetBy(dx: side ? -1.6 : -3.2, dy: side ? -2.2 : -4.8)
            .intersection(CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5))
        for obstacle in obstacles {
            let stop = obstacle.insetBy(dx: -0.5, dy: -0.5)
            guard r.intersects(stop) else { continue }
            if side {
                let top = stop.midY < tile.midY ? min(stop.maxY, tile.minY) : r.minY
                let bottom = stop.midY < tile.midY ? r.maxY : max(stop.minY, tile.maxY)
                r = CGRect(x:r.minX, y:top, width:r.width, height:bottom-top)
            } else {
                let left = stop.midX < tile.midX ? min(stop.maxX, tile.minX) : r.minX
                let right = stop.midX < tile.midX ? r.maxX : max(stop.minX, tile.maxX)
                r = CGRect(x:left, y:r.minY, width:right-left, height:r.height)
            }
        }
        box = r
        let u = min(1.18, min(r.height, r.width) / 52)
        unit = u
        let foot = 6.4 * u
        let bulb = CGRect(x:r.minX + u, y:r.minY + u, width:r.width - 2*u, height:r.height - foot - u)
        glass = bulb
        socket = CGRect(x:r.minX, y:bulb.maxY - u, width:r.width, height:foot + u)
        let grid = bulb.insetBy(dx: 5*u, dy: 4*u)
        coil = Self.arch(grid, closed: false)
        screen = Self.arch(grid)
        // A continuous diamond screen. Shorten each wire geometrically at the two rails.
        var wires = Path()
        let pitch = max(8, min(14, grid.height / 4.6))
        for offset in stride(from: -grid.height, to: grid.width, by: pitch) {
            let start = max(0, -offset)
            let end = min(grid.height, grid.width - offset)
            for sign: CGFloat in [-1, 1] {
                let x = sign > 0 ? grid.minX : grid.maxX
                wires.move(to: CGPoint(x:x + sign*(offset+start), y:grid.minY+start))
                wires.addLine(to: CGPoint(x:x + sign*(offset+end), y:grid.minY+end))
            }
        }
        // Trim only when geometry changes, never on a flicker frame.
        mesh = wires.lineIntersection(screen)
    }

    static func arch(_ r: CGRect, closed: Bool = true) -> Path {
        let b = min(r.height * 0.39, r.width * 0.43)
        let shoulder = max(0.165 * r.width, min(0.29 * r.width, b * 0.72))
        var p = Path()
        p.move(to: CGPoint(x:r.minX, y:r.maxY))
        p.addLine(to: CGPoint(x:r.minX, y:r.minY+b))
        p.addCurve(to: CGPoint(x:r.midX,y:r.minY),
                   control1: CGPoint(x:r.minX,y:r.minY+b*0.23),
                   control2: CGPoint(x:r.minX+shoulder,y:r.minY))
        p.addCurve(to: CGPoint(x:r.maxX,y:r.minY+b),
                   control1: CGPoint(x:r.maxX-shoulder,y:r.minY),
                   control2: CGPoint(x:r.maxX,y:r.minY+b*0.23))
        p.addLine(to: CGPoint(x:r.maxX,y:r.maxY))
        if closed { p.closeSubpath() }
        return p
    }

    func draw(_ g: inout GraphicsContext) {
        let u = unit
        let a = Self.arch(glass)
        let top = CGPoint(x:glass.midX,y:glass.minY)
        let bottom = CGPoint(x:glass.midX,y:glass.maxY)
        g.wash(a, [ink(0x65463a,0.86),ink(0x180e0d,0.88),ink(0x0f0c0e,0.88),ink(0x311508,0.86)],top,bottom)
        g.stroke(a, with:.linearGradient(Gradient(colors:[ink(0xffe6c0,0.82),ink(0xffcab2,0.27),ink(0xc37e56,0.7)]),
                                        startPoint:top,endPoint:bottom),lineWidth:1.45*u)
        var inside = g
        inside.clip(to:a)
        inside.stroke(coil,with:.color(ink(0xff4807,0.1)),lineWidth:10*u)
        inside.stroke(coil,with:.color(ink(0xff6006,0.22)),lineWidth:3*u)
        inside.stroke(coil,with:.color(ink(0xff8a32,0.48)),lineWidth:1.2*u)
        inside.stroke(mesh,with:.color(ink(0xff681a,0.15)),lineWidth:0.85)
        // Smoked glass over the wire screen, clear at the edges.
        inside.wash(a,[ink(0x120e11,0),ink(0x120e11,0.55),ink(0x120e11,0.58),ink(0x120e11,0)],top,bottom)
        glints(&inside)
        base(&g, hot:false)
    }

    func glints(_ g: inout GraphicsContext) {
        let u = unit
        // Follow each shoulder independently, even on very wide glass.
        let r = glass.insetBy(dx: 2.6*u, dy: 2.7*u)
        let b = min(r.height * 0.39, r.width * 0.43)
        let shoulder = max(0.165 * r.width, min(0.29 * r.width, b * 0.72))
        for sign: CGFloat in [1, -1] {
            let x = sign > 0 ? r.minX : r.maxX
            var arc = Path()
            arc.move(to: CGPoint(x:x,y:r.minY+b))
            arc.addCurve(to: CGPoint(x:r.midX,y:r.minY),
                         control1: CGPoint(x:x,y:r.minY+b*0.23),
                         control2: CGPoint(x:x+sign*shoulder,y:r.minY))
            let length = min(r.width/2, 22*u)
            let end = CGPoint(x:x + length*sign, y:r.minY)
            let highlight = Gradient(colors: [ink(0xfff5e8,0),ink(0xfff5e8,sign > 0 ? 0.94 : 0.52),ink(0xfff5e8,0)])
            g.stroke(arc, with:.linearGradient(highlight,startPoint:CGPoint(x:x,y:r.minY+b*0.75),endPoint:end),
                     style:StrokeStyle(lineWidth:(sign > 0 ? 3.1 : 2.1)*u,lineCap:.round))
            let stripe = CGRect(x:x-u, y:r.minY+b, width:2*u, height:r.height-b)
            g.wash(Path(stripe),[ink(0xffecd8,0.25),ink(0xfff4e6,0.05),ink(0xffedde,0.25)],
                   CGPoint(x:x,y:stripe.minY),CGPoint(x:x,y:stripe.maxY))
        }
    }

    func base(_ g: inout GraphicsContext, hot: Bool) {
        let u = unit
        let s = socket
        // The two leads enter the brass collar from above.
        for x in [glass.minX + 5*u, glass.maxX - 5*u] {
            let lead = CGRect(x:x-2*u, y:s.minY-4.5*u, width:4*u, height:6*u)
            g.metal(Path(roundedRect:lead,cornerRadius:u),in:lead,hot:hot)
        }
        g.fill(Path(roundedRect:s,cornerRadius:2.4*u),with:.color(ink(0x190c06)))
        let band = s.insetBy(dx:0.7*u,dy:1.1*u)
        g.metal(Path(roundedRect:band,cornerRadius:1.6*u),in:band,hot:hot)
        g.fill(Path(CGRect(x:band.minX+u,y:band.minY,width:band.width-2*u,height:u)),
               with:.color(ink(0xffebaf,0.67)))
        g.fill(Path(CGRect(x:band.minX,y:band.maxY-1.8*u,width:band.width,height:u)),
               with:.color(ink(0x2a1104,0.72)))
        for x in [s.minX+6*u, s.maxX-14*u] {
            for i in 0..<3 {
                let cut = CGRect(x:x+CGFloat(i)*3*u, y:band.minY+u, width:1.5*u, height:band.height-u)
                g.fill(Path(cut), with:.color(ink(0x230d04,0.65)))
            }
        }
    }

    func heat(_ g: inout GraphicsContext) {
        let u = unit
        let shape = Self.arch(glass)
        g.stroke(shape,with:.color(ink(0xffcc62)),lineWidth:1.8*u)
        var inside = g
        inside.clip(to:shape)
        for (width,alpha) in [(18.0,0.10),(10,0.19),(5.5,0.36)] {
            inside.stroke(coil,with:.color(ink(0xff6100,alpha)),lineWidth:width*u)
        }
        inside.stroke(coil,with:.color(ink(0xff9b18)),lineWidth:2*u)
        inside.stroke(coil,with:.color(ink(0xffed9e)),lineWidth:0.88*u)
        inside.stroke(mesh,with:.color(ink(0xff8720,0.085)),lineWidth:1)
        glints(&inside)
        base(&g,hot:true)
    }
}

