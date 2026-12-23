import SwiftUI
import DockMagicKit

struct LighthouseFresnelSkin: DockSkin {
    let id = "lighthouse-fresnel"
    let name = "Lighthouse Fresnel"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear, selected: .clear,
                   text: tint(0xfff6df), secondaryText: tint(0xf1e7cf), separator: tint(0xffda8d))
    }
    func background(_ c: SkinContext) -> some View { Lantern(c: c) }
}

private func tint(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: alpha)
}

// The optical axis runs along the Dock. A side installation swaps the axes.
struct Optics {
    let side: Bool
    let span, depth: CGFloat
    let slots: [CGRect]
    let posts: [CGFloat]
    let scale: CGFloat

    init(side: Bool, size: CGSize, tiles: [CGRect]) {
        self.side = side
        let length = side ? size.height : size.width
        let height = side ? size.width : size.height
        span = length
        depth = height
        scale = min(2, max(0.72, height / 48))
        let frames = tiles.map { Self.axis($0, side) }
        slots = frames
        if let first = frames.first, let last = frames.last {
            let margin = side ? 1.7 : 3.1
            posts = [max(3, first.minX - margin)] +
                zip(frames, frames.dropFirst()).map { ($0.maxX + $1.minX) * 0.5 } +
                [min(length - 3, last.maxX + margin)]
        } else {
            posts = []
        }
    }
    static func axis(_ r: CGRect, _ side: Bool) -> CGRect {
        side ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
    }

    func compact(_ i: Int) -> Bool { slots[i].width < depth * 1.16 }
    // A side button may use its entire height for an icon above a label.
    // In that case only the gutters belong to the frame.
    func short(_ i: Int) -> Bool {
        side && slots.indices.contains(i) && slots[i].width <= max(36, min(48, 0.72 * depth))
    }
    func ribs(_ i: Int) -> Int { short(i) ? 1 : 2 }
    func rail(_ i: Int) -> CGFloat { short(i) ? min(0.65, glassDepth(i) / 3) : 1.7 * scale }
    func glassDepth(_ i: Int) -> CGFloat {
        let r = slots[i]
        let room = min(r.minY, depth - r.maxY)
        if short(i) { return max(0, room - 0.25) }
        let allowance = side ? min(10, 0.147 * r.height) : (compact(i) ? 0.149 : 0.136) * r.height
        return min(depth * 0.25, room + allowance)
    }
    func endInset(_ i: Int) -> CGFloat {
        let r = slots[i]
        let space = min(r.minX - posts[i], posts[i+1] - r.maxX)
        if short(i) { return 0 }
        let extra = side ? min(4.25, r.width * 0.077) : (compact(i) ? min(2.6, r.width * 0.052) : 0)
        return max(1, space + extra)
    }
    // Nested curved glass shells. The flank contracts where the shared upright
    // meets a long label. The crown still has the full stepped profile.
    func shell(_ i: Int, _ t: CGFloat) -> Path {
        let h = depth, s = scale
        let x = posts[i], length = posts[i+1]-x
        let a = endInset(i)*t
        let v = glassDepth(i)
        if short(i) {
            // The dark face reaches both posts. Keep the shallow arcs out
            // of the corners even at the crest of the pressed highlight.
            let y = v * t
            let rise = 0.24 * y
            var p = Path()
            p.move(to: CGPoint(x: x, y: y))
            p.addQuadCurve(to: CGPoint(x: x+length, y: y),
                           control: CGPoint(x: x+length/2, y: y-rise))
            p.addLine(to: CGPoint(x: x+length, y: h-y))
            p.addQuadCurve(to: CGPoint(x: x, y: h-y),
                           control: CGPoint(x: x+length/2, y: h-y+rise))
            p.closeSubpath()
            return p
        }
        let bow = sin(t * .pi)
        let y = 1.45*s + (v-1.45*s)*t + bow * v * 0.198
        let shoulder = side ? 8.0 : (compact(i) ? 8.6 : 5.0)
        let corner = min(h*0.235,length*0.23,shoulder*s) * (0.91-0.17*bow)
        let rise = v * (0.04 + bow * (0.41+0.05*sin(Double(i)*1.9)))
        let left = x+a, right = x+length-a
        let dx = (right-left-2*corner)*0.24
        var p = Path()
        p.move(to:CGPoint(x:left,y:y+corner))
        p.addQuadCurve(to:CGPoint(x:left+corner,y:y),control:CGPoint(x:left,y:y+corner*0.31))
        p.addCurve(to:CGPoint(x:right-corner,y:y), control1:CGPoint(x:left+corner+dx,y:y-rise),
                   control2:CGPoint(x:right-corner-dx,y:y-rise))
        p.addQuadCurve(to:CGPoint(x:right,y:y+corner),control:CGPoint(x:right,y:y+corner*0.31))
        p.addLine(to:CGPoint(x:right,y:h-y-corner))
        p.addQuadCurve(to:CGPoint(x:right-corner,y:h-y),control:CGPoint(x:right,y:h-y-corner*0.31))
        p.addCurve(to:CGPoint(x:left+corner,y:h-y),control1:CGPoint(x:right-corner-dx,y:h-y+rise),
                   control2:CGPoint(x:left+corner+dx,y:h-y+rise))
        p.addQuadCurve(to:CGPoint(x:left,y:h-y-corner),control:CGPoint(x:left,y:h-y-corner*0.31))
        p.closeSubpath()
        return p
    }

    static func swing(_ seconds: Double) -> Double {
        0.5 - 0.5 * cos(seconds * .pi / 6.5)
    }
    // A sloping light front. Each successive prism focuses the same
    // beam farther along the glass. All four crests meet at each turn.
    static func focus(_ phase: CGFloat, rib: Int, far: Bool, count: Int = 2) -> CGFloat {
        let offset = count == 1 ? (far ? 0.06 : -0.06) : CGFloat(rib)*0.15 + (far ? 0.075 : 0) - 0.1125
        return phase + offset * sin(.pi * phase)
    }
    static func beamRadius(_ length: CGFloat, pressed: Bool) -> CGFloat {
        length * (pressed ? 0.125 : 0.10)
    }
    static func crestLength(_ length: CGFloat) -> CGFloat { 0.29 * length }
    // The half-bright radius defines the beam. The outer skirt fades to zero.
    static func bloomRadius(_ length: CGFloat, pressed: Bool) -> CGFloat {
        2.55 * beamRadius(length, pressed: pressed)
    }
    static func glint(_ distance: CGFloat, pressed: Bool) -> CGFloat {
        let proximity = max(0, 1 - distance / (pressed ? 0.29 : 0.245))
        return proximity * proximity * (3 - 2 * proximity)
    }
    func postWidth(_ k: Int) -> CGFloat {
        if short(k-1) || short(k) {
            let before = short(k-1) ? posts[k] - slots[k-1].maxX : 3
            let after = short(k) ? slots[k].minX - posts[k] : 3
            return max(0, min(4, 2 * min(before, after) - 0.75))
        }
        return side ? min(4.2, 3.35 * scale) : min(5.0, 4.65 * scale)
    }
    var haloRadius: CGFloat { min(23, 17 * scale) }

    // Only spill into the next bay's glass. At the ends stop at the fitting,
    // before the sockets and separator. Every face is a hole in this mask.
    func lightMask(_ i: Int, includeNeighbors: Bool) -> Path {
        let first = includeNeighbors ? max(0, i-1) : i
        let last = includeNeighbors ? min(slots.count-1, i+1) : i
        let inset: CGFloat = includeNeighbors ? -3.8 : 0
        let outer = CGRect(x: posts[first]+inset, y: 0,
                           width: posts[last+1]-posts[first]-2*inset, height: depth)
        var p = Path(outer)
        for j in first...last { p.addPath(shell(j, 1)) }
        return p
    }

    func litBounds(_ i: Int) -> CGRect {
        let start = floor(posts[i] - haloRadius - 1)
        let end = ceil(posts[i+1] + haloRadius + 1)
        return Self.axis(CGRect(x:start,y:0,width:end-start,height:depth),side)
    }
}

private struct Lantern: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let o = Optics(side: c.edge != .bottom, size: c.size, tiles: c.tiles)
        let index = c.pressedIndex ?? c.hoveredIndex
        ZStack {
            Canvas { g, _ in
                var lens = Lens(g, o)
                lens.mount(c)
            }
            if let i = index, o.slots.indices.contains(i) {
                if c.isPreview || still {
                    Light(o: o, index: i, phase: 0.5, pressed: c.pressedIndex == i)
                } else {
                    Sweep(c: c, o: o, index: i).id(i)
                }
            }
        }
    }
}

private struct Sweep: View {
    let c: SkinContext
    let o: Optics
    let index: Int
    @State private var start = Date()
    var body: some View {
        DMAnimation(c, fps: 30) { _ in
            Light(o: o, index: index, phase: Optics.swing(Date().timeIntervalSince(start)),
                  pressed: c.pressedIndex == index)
        }
    }
}

private struct Light: View {
    let o: Optics
    let index: Int
    let phase: CGFloat
    let pressed: Bool
    var body: some View {
        let bounds = o.litBounds(index)
        Canvas { g, _ in
            g.translateBy(x: -bounds.minX, y: -bounds.minY)
            var lens = Lens(g, o)
            lens.illuminate(index, phase, pressed)
        }
        .frame(width:bounds.width, height:bounds.height)
        .position(x:bounds.midX, y:bounds.midY)
    }
}

private struct Lens {
    var g: GraphicsContext
    let o: Optics
    var h: CGFloat { o.depth }
    var s: CGFloat { o.scale }
    var w: CGFloat { o.span }
    init(_ context: GraphicsContext, _ o: Optics) {
        g = context
        self.o = o
        if o.side { g.concatenate(CGAffineTransform(a: 0,b: 1,c: 1,d: 0,tx: 0,ty: 0)) }
        g.clip(to: Path(roundedRect: CGRect(x: 0, y: 0, width: o.span, height: o.depth), cornerRadius: 7))
    }

    func linear(_ colors: [Int], _ a: CGPoint, _ b: CGPoint) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: colors.map { tint($0) }), startPoint: a, endPoint: b)
    }
    func shine(_ p: CGPoint, _ radius: CGFloat, _ colors: [Color]) -> GraphicsContext.Shading {
        .radialGradient(Gradient(colors: colors), center: p, startRadius: 0, endRadius: radius)
    }
    func metal(_ x: CGFloat, _ width: CGFloat) -> GraphicsContext.Shading {
        linear([0x201811,0x84532b,0xffe5a2,0xe8b45f,0xa4692b,0x573014,0xd29344,0x241a12],
               CGPoint(x:x-width/2,y:0), CGPoint(x:x+width/2,y:0))
    }

    mutating func mount(_ c: SkinContext) {
        let rect = CGRect(x:0,y:0,width:w,height:h)
        g.fill(Path(rect),with:.color(tint(0x082528)))
        // The free glass at each end bows around the control sockets.
        if let first = o.posts.first, let last = o.posts.last {
            drum(0,first)
            drum(last,w)
        } else {
            drum(0,w)
        }
        for i in o.slots.indices { bay(i) }
        for k in o.posts.indices { bar(k) }
        for x in [CGFloat(2.7),w-2.7] where !o.posts.contains(where: { abs($0-x)<4 }) {
            g.fill(Path(CGRect(x:x-2.7,y:0,width:5.4,height:h)),with:metal(x,5.4))
        }
        var start: CGFloat = 0
        for i in o.slots.indices where o.short(i) {
            rim(start, o.posts[i], 1.7*s)
            rim(o.posts[i], o.posts[i+1], o.rail(i))
            start = o.posts[i+1]
        }
        rim(start, w, 1.7*s)
        if let r = c.separator {
            let a = Optics.axis(r,o.side)
            let b = a.insetBy(dx:-1.6,dy:-1)
            g.fill(Path(roundedRect:b,cornerRadius:2),with:.color(tint(0x0c2826)))
        }
        func hot(_ hovered: Bool,_ down: Bool) -> Int { down ? 2 : (hovered ? 1 : 0) }
        if let r = c.addButton { socket(r,hot(c.hoveredControl == .add,c.pressedControl == .add)) }
        if let r = c.settingsButton { socket(r,hot(c.hoveredControl == .settings,c.pressedControl == .settings)) }
        if let r = c.pinButton { socket(r,hot(c.hoveredControl == .pin,c.pressedControl == .pin)) }
    }
    mutating func rim(_ start: CGFloat, _ end: CGFloat, _ width: CGFloat) {
        guard end > start, width > 0 else { return }
        for y in [CGFloat(0), h-width] {
            let r = CGRect(x:start, y:y, width:end-start, height:width)
            g.fill(Path(r),with:linear([0x392013,0xf6cb80,0x78401c,0x291e15],
                                        CGPoint(x:start,y:y),CGPoint(x:start,y:r.maxY)))
        }
    }
    mutating func drum(_ start: CGFloat, _ end: CGFloat) {
        let length = end - start
        guard length > 0 else { return }
        let n = max(4,Int((h/(7.8*s)).rounded()))
        let glass = [0x062329,0x22625c,0x64b699,0xb3fbd4,0xecffe0,0x519c87,0x104346]
        let pitch = h/CGFloat(n)
        let bow = min(pitch*0.7,length*0.165)
        for j in 0..<n {
            let base = CGFloat(j)*pitch
            let shift = 0.045*cos(3.69*Double(j))
            for (k,t) in [0.0,0.1,0.27,0.41,0.56,0.67,0.87].enumerated() {
                let y = base + pitch*(t + (k == 0 ? 0 : shift))
                let warp = bow*(y/h-0.5)*2*sin(.pi*y/h)
                var band = Path()
                band.move(to:CGPoint(x:start,y:y-warp*0.55))
                band.addQuadCurve(to:CGPoint(x:end,y:y-warp*0.55),
                                  control:CGPoint(x:start+length*0.54,y:y+warp*2.4))
                band.addLine(to:CGPoint(x:end,y:h))
                band.addLine(to:CGPoint(x:start,y:h))
                band.closeSubpath()
                g.fill(band,with:.color(tint(glass[k])))
            }
        }
        let reflections = Gradient(colors:[tint(0x012020,0.7),.clear,tint(0xcdffef,0.28),
                                           .clear,tint(0x05222c,0.45),tint(0xceffe4,0.32),tint(0x012430,0.68)])
        g.fill(Path(CGRect(x:start,y:0,width:length,height:h)),
               with:.linearGradient(reflections,startPoint:CGPoint(x:start,y:0),endPoint:CGPoint(x:end,y:length*0.14)))
    }
    mutating func socket(_ r: CGRect,_ active: Int) {
        let a = Optics.axis(r,o.side)
        let p = CGPoint(x:a.midX,y:a.midY)
        let d = min(a.width,a.height)
        let seat = CGRect(x:p.x-d/2,y:p.y-d/2,width:d,height:d)
        let ring = Path(ellipseIn:seat)
        let halo = seat.insetBy(dx:-d*0.34,dy:-d*0.34)
        g.fill(Path(ellipseIn:halo),with:shine(p,halo.width/2,[tint(0x031718),tint(active == 0 ? 0x051e1b : 0xff9200,0.82),.clear]))
        g.fill(ring,with:linear(active == 0 ? [0x624627,0xffdf93,0x8e582a,0x352513,0xe7bd6c] :
                                [0xff8a17,0xfff8aa,0xffb023,0xdd6910],
                                seat.origin,CGPoint(x:seat.maxX,y:seat.maxY)))
        let inset = active == 2 ? min(d*0.14,2.2) : min(d*0.11,1.65)
        g.fill(Path(ellipseIn:seat.insetBy(dx:inset,dy:inset)),with:shine(p,d*0.44,[tint(0x123939),tint(0x071c20),tint(0x37635a)]))
    }
    mutating func bar(_ k: Int, light: Double = 0) {
        let x = o.posts[k]
        let width = o.postWidth(k)
        guard width > 0 else { return }
        let stem = CGRect(x:x-width/2,y:0,width:width,height:h)
        let saved = g
        defer { g = saved }
        if light > 0 { g.clip(to:Path(CGRect(x:0,y:1.7*s,width:w,height:h-3.4*s))) }
        g.fill(Path(stem),with:metal(x,width))
        g.fill(Path(stem),with:.linearGradient(Gradient(colors:[tint(0xffefad,0.6),.clear,tint(0x2a1204,0.55),.clear,tint(0xffe199,0.6)]),
                                               startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:x,y:h)))
        if light > 0 {
            let gleam = Gradient(colors:[tint(0xd76305,0.36*light),tint(0xffec7c,light),
                                         tint(0xff9814,light*0.75),tint(0x803406,light*0.36)])
            let area = stem.insetBy(dx:0,dy:1.7*s)
            g.fill(Path(area),with:.linearGradient(gleam,startPoint:area.origin,endPoint:CGPoint(x:area.maxX,y:area.minY)))
        }
        // The two adjacent plates share this post, including its end fittings.
        let slim = o.short(k-1) || o.short(k)
        if slim && width < 3 { return }
        let cap = slim ? width : min(7.6,7.0*s)
        for y in [5.4*s,h-5.4*s] {
            let shoe = CGRect(x:x-cap/2,y:y-cap*0.58,width:cap,height:cap*1.16)
            g.fill(Path(roundedRect:shoe,cornerRadius:cap*0.29),with:metal(x,cap))
            let r = cap*0.403
            let head = Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
            let bevel = CGPoint(x:x-r*0.31,y:y-r*0.42)
            g.fill(head,with:shine(bevel,r*1.48,[tint(0xffffc3),tint(0xf8c879),tint(0xb27334),tint(0x301805),tint(0x140e07)]))
            g.stroke(head,with:.color(tint(0x25150b)),lineWidth:0.65)
            if light > 0 {
                g.fill(head,with:shine(bevel,r*1.6,[tint(0xfff6a7,light),tint(0xffb010,light),.clear]))
            }
        }
    }
    mutating func bay(_ i: Int) {
        let x = o.posts[i], length = o.posts[i+1]-x
        let slant = sin(Double(i)*3.78+0.7)
        let palette: [Int] = [0x001c25,0x1a675e,0x57caab,0xb6f5ce,0xeefff1,0x33786e,0x03202b]
        let count = o.ribs(i)
        let step = 1 / CGFloat(count)
        for rib in 0..<count {
            for (k,d) in [0.0,0.15,0.32,0.48,0.65,0.76,0.91].enumerated() {
                let f = (CGFloat(rib)+d)*step
                g.fill(o.shell(i,f),with:.color(tint(palette[k])))
            }
            let end = CGFloat(rib+1)*step
            var p = o.shell(i,end-step)
            p.addPath(o.shell(i,end))
            let shift = 0.07*slant + 0.038*CGFloat(rib)
            let glints = Gradient(stops:[
                .init(color:tint(0x001e21,0.58),location:0),
                .init(color:tint(0xbaffeb,0.16),location:0.15+shift),
                .init(color:tint(0xffffff,0.48),location:0.18+shift),
                .init(color:.clear,location:0.215+shift),
                .init(color:tint(0x003138,0.51),location:0.39+shift),
                .init(color:tint(0x4ff5c4,0.1),location:0.55+shift),
                .init(color:tint(0xffffe6,0.54),location:0.69+shift),
                .init(color:.clear,location:0.73+shift),
                .init(color:tint(0x00202a,0.44),location:1)])
            g.fill(p,with:.linearGradient(glints,startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:x+length,y:slant*0.29*length)),style:FillStyle(eoFill:true))
        }
        g.fill(o.shell(i,1),with:.color(tint(0x061e21)))
        if o.short(i) { return }
        g.stroke(o.shell(i,1),with:.color(tint(0x021317)),lineWidth:1.25)
    }

    // Stretch a radial gradient along the glass without blurring the rib edges.
    func bloom(x: CGFloat, y: CGFloat, rx: CGFloat, ry: CGFloat, colors: Gradient) {
        guard rx > 0, ry > 0 else { return }
        var light = g
        light.translateBy(x: x, y: y)
        light.scaleBy(x: rx, y: ry)
        let square = CGRect(x: -1, y: -1, width: 2, height: 2)
        light.fill(Path(square), with: .radialGradient(colors, center: .zero, startRadius: 0, endRadius: 1))
    }

    mutating func illuminate(_ i: Int, _ phase: CGFloat, _ pressed: Bool) {
        let x = o.posts[i], length = o.posts[i+1] - x
        let saved = g
        let cutout = FillStyle(eoFill: true)
        g.clip(to: o.lightMask(i, includeNeighbors: false), style: cutout)
        let centre = x + phase * length
        let depth = o.glassDepth(i)
        let radius = Optics.bloomRadius(length, pressed: pressed)
        let gain = pressed ? 0.84 : 0.72
        let amber = Gradient(stops: [
            .init(color: tint(0xffa91f, gain), location: 0),
            .init(color: tint(0xff9918, gain * 0.88), location: 0.18),
            .init(color: tint(0xff9020, gain * 0.53), location: 0.39),
            .init(color: tint(0xff9d36, gain * 0.20), location: 0.62),
            .init(color: tint(0xffb653, gain * 0.045), location: 0.82),
            .init(color: tint(0xffc986, 0), location: 1)
        ])
        // Both sides see the same lamp, right through the stack of prisms.
        for y in [depth * 0.52, h - depth * 0.52] {
            bloom(x: centre, y: y, rx: radius, ry: depth * 2.1, colors: amber)
        }

        let count = o.ribs(i)
        let half = Optics.crestLength(length) / 2
        let core = Gradient(colors: [
            tint(0xffd565, 0), tint(0xffde73, 0.48), tint(0xfff3ab, 0.98),
            tint(0xfffce0), tint(0xfff3ab, 0.98), tint(0xffde73, 0.48), tint(0xffd565, 0)
        ])
        for rib in 0..<count {
            let near = x + Optics.focus(phase, rib: rib, far: false, count: count) * length
            let far = x + Optics.focus(phase, rib: rib, far: true, count: count) * length
            let slope = (far - near) / h
            let reach = half / (1 + slope * slope)
            let start = CGPoint(x: near - reach, y: reach * slope)
            let end = CGPoint(x: near + reach, y: -reach * slope)
            let crest = o.shell(i, (CGFloat(rib) + 0.55) / CGFloat(count))
            let width = o.short(i) ? 0.9 : min(1.85, 1.45 * s)
            let penumbra = Gradient(colors: [
                tint(0xffac36, 0), tint(0xffac36, 0.32), tint(0xffbd3a, 0.66),
                tint(0xffac36, 0.32), tint(0xffac36, 0)
            ])
            g.stroke(crest, with: .linearGradient(penumbra, startPoint: start, endPoint: end),
                     style: StrokeStyle(lineWidth: width * 2.1, lineJoin: .round))
            g.stroke(crest, with: .linearGradient(core, startPoint: start, endPoint: end),
                     style: StrokeStyle(lineWidth: width, lineJoin: .round))
        }
        g = saved

        for (k, distance) in [(i, phase), (i+1, 1-phase)] {
            let strength = Optics.glint(distance, pressed: pressed)
            guard strength > 0 else { continue }
            bar(k, light: strength * 0.84)
            g.clip(to: o.lightMask(i, includeNeighbors: true), style: cutout)
            let reflected = Gradient(colors: [
                tint(0xffef98, 0.12 * strength), tint(0xffc34d, 0.68 * strength),
                tint(0xff9918, 0.38 * strength), tint(0xffb835, 0.09 * strength), tint(0xffb835, 0)
            ])
            for y in [5.4*s, h-5.4*s] {
                bloom(x: o.posts[k], y: y, rx: o.haloRadius, ry: o.haloRadius, colors: reflected)
            }
            g = saved
        }
    }
}
