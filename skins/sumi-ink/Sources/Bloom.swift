import SwiftUI

struct Diffusion {
    static let duration: Double = 1.75
    let reach: CGFloat
    let density: CGFloat
    var edgeOpacity: Double { 0.064 + 0.038*density }

    init(_ phase: CGFloat, pressed: Bool) {
        let u = max(0, min(phase * 3.25, 1))
        let v = max(0, min((phase - 0.16)/0.84, 1))
        reach = 1 - pow(1-u, 3)
        density = pressed ? 1 : 1 - 0.55*v*v*(3-2*v)
    }

    func area(_ tile: CGRect, within target: CGRect) -> CGRect {
        let start = min(tile.width, tile.height)*0.37
        let w = start + (target.width-start)*reach
        let h = start + (target.height-start)*reach
        let cx = tile.midX + (target.midX-tile.midX)*reach
        let cy = tile.midY + (target.midY-tile.midY)*reach
        return CGRect(x:cx-w/2, y:cy-h/2, width:w, height:h)
    }
}

struct InkDrop {
    let bounds: CGRect
    let layers: [Path]
    let pools: Path
    let tide: Path
    let fringe: Path

    static func band(for tiles: [CGRect], side: Bool) -> CGRect {
        let band = tiles.reduce(CGRect.null) { $0.union($1) }
        let end = min(3, (side ? band.width : band.height)*0.042)
        return band.insetBy(dx:side ? -12 : -end, dy:side ? -end : -12)
    }

    init(tile: CGRect, dock: CGSize, small: Bool, tileBand: CGRect = .infinite) {
        let unit = min(tile.width,tile.height)
        let bleed = small ? 1.5 : min(10, unit*0.16)
        let available = CGRect(origin:.zero, size:dock).insetBy(dx:0.5,dy:0.5)
        let box = tile.insetBy(dx:-bleed,dy:-bleed).intersection(available).intersection(tileBand)
        bounds = box
        let rx = box.width/2, ry = box.height/2
        let n = max(80, min(1100, Int((rx+ry)*4)))
        var brush = Brush(seed:886)
        var rim = [CGPoint]()
        var normals = [CGVector]()
        var extent = CGRect.null
        // Displace along the local normal. This keeps a wide tile's ends
        // rounded, with the same scale of ink grain as its upper edge.
        for i in 0..<n {
            let angle = 2 * CGFloat.pi * CGFloat(i)/CGFloat(n)
            let x = cos(angle), y = sin(angle)
            let len = hypot(x*ry,y*rx)
            let normal = CGVector(dx:x*ry/len, dy:y*rx/len)
            let swell = 0.095*sin(5*angle+0.4) + 0.083*cos(8*angle-0.5)
            let folds = 0.044*sin(15*angle) + 0.034*cos(23*angle+1.8)
            let grain = 0.021*sin(43*angle) + brush.jitter()*0.037
            let offset = (swell+folds+grain)*unit*0.54
            let point = CGPoint(x:rx*x*(1+0.13*y*y)+normal.dx*offset,
                                y:ry*y*(1+0.19*x*x)+normal.dy*offset)
            rim.append(point)
            normals.append(normal)
            extent = extent.union(CGRect(origin:point,size:.zero))
        }
        // Fit the entire ragged contour inside the available paper before
        // painting it. Each successive wash leaves different fibres exposed.
        var washes = [Path]()
        var beads = Path()
        for layer in 0...5 {
            var p = Path()
            for (i, q) in rim.enumerated() {
                let x = (q.x-extent.minX)*box.width/extent.width
                let y = (q.y-extent.minY)*box.height/extent.height
                let wave = sin(CGFloat(i)*82/CGFloat(n))
                let depth = CGFloat(layer) * unit * (0.017 + wave*0.006 + brush.jitter()*0.008)
                let point = CGPoint(x:x-depth*normals[i].dx, y:y-depth*normals[i].dy)
                if i == 0 { p.move(to:point) } else { p.addLine(to:point) }
                if layer == 0 && !small && brush.random() < 0.041 {
                    let r = unit*(0.017+brush.random()*0.032)
                    let d = r*(0.6+brush.random()*1.4)
                    let bead = CGRect(x:x+normals[i].dx*d-r, y:y+normals[i].dy*d-r,
                                      width:r*2, height:r*2)
                    if CGRect(origin:.zero,size:box.size).contains(bead) { beads.addEllipse(in:bead) }
                }
            }
            p.closeSubpath()
            washes.append(p)
        }
        var inner = washes[1]
        inner.addPath(washes[4])
        var outer = washes[0]
        outer.addPath(washes[3])
        outer.addPath(beads)
        tide = inner
        fringe = outer
        layers = washes
        pools = beads
    }
}

struct Bloom: View {
    let rect: CGRect
    let pressed: Bool
    let side: Bool
    let small: Bool
    let drop: InkDrop
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var spread: Bool

    init(rect: CGRect, dock: CGSize, side: Bool, tileBand: CGRect = .infinite, pressed: Bool, small: Bool, initial: Bool) {
        self.rect = rect
        self.pressed = pressed
        self.small = small
        self.side = side
        self.drop = InkDrop(tile:rect,dock:dock,small:small,tileBand:tileBand)
        _spread = State(initialValue: initial)
    }

    var body: some View {
        Color.clear
            .modifier(Deposit(rect:rect, drop:drop, side:side, pressed:pressed, small:small,
                              phase: (still || spread) ? 1 : 0))
            .frame(width:drop.bounds.width, height:drop.bounds.height)
            .position(x:drop.bounds.midX,y:drop.bounds.midY)
            .onAppear {
                if !spread && !still {
                    withAnimation(.linear(duration: Diffusion.duration)) { spread = true }
                }
            }
    }
}

private struct Deposit: AnimatableModifier {
    let rect: CGRect
    let drop: InkDrop
    let side: Bool
    let pressed: Bool
    let small: Bool
    var phase: CGFloat
    var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }

    func body(content: Content) -> some View {
        content.overlay {
            Canvas { g, size in
                let ink = Diffusion(phase, pressed:pressed)
                let box = drop.bounds
                let r = ink.area(rect, within:box)
                var wet = g
                wet.translateBy(x:r.minX-box.minX,y:r.minY-box.minY)
                wet.scaleBy(x:r.width/box.width,y:r.height/box.height)
                let strengths: [CGFloat] = [0.22,0.34,0.4,0.31,0.21,0.15]
                for (path, strength) in zip(drop.layers,strengths) {
                    wet.fill(path, with:.color(.black.opacity(strength*ink.density)))
                }
                // Carbon collects unevenly at the advancing front.
                wet.fill(drop.tide,with:.color(.black.opacity(ink.density*0.95)),style:FillStyle(eoFill:true))
                wet.fill(drop.pools,with:.color(.black.opacity(ink.density*0.99)))
                // Lighten only deposited pigment. Fade across the short axis,
                // keeping the whole text band safe without a tile-shaped cutout.
                g.blendMode = .sourceAtop
                let light = Pigment.veil.opacity(Pigment.glaze)
                let edge = small ? light : Pigment.veil.opacity(0.06)
                let span = side ? size.width : size.height
                let inset = side ? rect.width : rect.height
                let fade = min(0.25, (span-inset+10)/(2*span))
                let gradient = Gradient(stops:[
                    .init(color:edge, location:0), .init(color:light, location:fade),
                    .init(color:light, location:1-fade), .init(color:edge, location:1)
                ])
                let end = CGPoint(x:side ? size.width : 0, y:side ? 0 : size.height)
                g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(gradient,startPoint:.zero,endPoint:end))
                // A broken capillary line follows the lobes, including over
                // ridges that are close in tone to the pale centre of the drop.
                let edgeInk = Color.black.opacity(ink.edgeOpacity)
                wet.fill(drop.tide,with:.color(edgeInk),style:FillStyle(eoFill:true))
                wet.fill(drop.fringe,with:.color(edgeInk),style:FillStyle(eoFill:true))
            }
        }
    }
}
