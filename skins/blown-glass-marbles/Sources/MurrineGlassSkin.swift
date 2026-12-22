import DockMagicKit
import SwiftUI

struct MurrineGlassSkin: DockSkin {
    let id = "murrine-glass"
    let name = "Murrine Glass"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear, selected: .white.opacity(0.05),
                   text: .white, secondaryText: .white, separator: .white.opacity(0.65))
    }
    func background(_ c: SkinContext) -> some View { MurrineGlassSkinBackground(c: c) }
}

struct MurrineGlassSkinBackground: View {
    let c: SkinContext
    var active: CGRect? {
        if let index = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(index) {
            return c.tiles[index]
        }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }

    var body: some View {
        let layout = Inlay(size: c.size, side: c.edge != .bottom, tiles: c.tiles,
                           controls: [c.pinButton,c.addButton,c.settingsButton].compactMap { $0 },
                           divider: c.separator)
        let glass = Slab(layout: layout, focus: active, pressed: c.pressedIndex != nil || c.pressedControl != nil)
        let nearby = glass.movingPieces
        let moving = Set(nearby)
        let exposed = layout.pieces.indices.filter { layout.pieces[$0].exposed }
        let lamps = exposed.count >= 3 ? exposed : Array(layout.pieces.indices)
        ZStack {
            Canvas { g,_ in
                glass.foundation(&g)
                for (i, piece) in layout.pieces.enumerated() where !moving.contains(i) {
                    glass.draw(piece, in: &g, time: nil, light: 0)
                }
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,_ in
                    for (slot, intensity) in Inlay.lights(at: t, count: lamps.count) {
                        let i = lamps[slot]
                        guard !moving.contains(i), intensity > 0.01 else { continue }
                        glass.draw(layout.pieces[i], in: &g, time: nil, light: intensity)
                    }
                    for i in nearby {
                        let pulse = 0.90 + 0.10*sin(t*1.42 + Double(i))
                        glass.draw(layout.pieces[i], in: &g, time: t, light: pulse)
                    }
                }
            }
            Canvas { g,_ in
                glass.finish(&g, tiles:c.tiles)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: layout.corner, style: .circular))
    }
}

struct Slab {
    static let quietPlate = (ink: 0x020a29, opacity: 0.906)
    static let litPlate = (ink: 0x080921, opacity: 0.941)

    let layout: Inlay
    let focus: CGRect?
    let pressed: Bool
    var movingPieces: [Int] {
        guard let focus else { return [] }
        return layout.pieces.indices.filter {
            let s = layout.pieces[$0]
            return distance(s.pivot,focus) < 0.39*layout.thickness || distance(s.center,focus) < s.radius + 2
        }
    }
    var box: CGRect { layout.bounds }
    func tint(_ hex: Int, _ alpha: Double = 1) -> Color {
        Color(cgColor: Cane.color(hex, alpha))
    }
    func gradient(_ colors:[Color], across: Bool = false) -> GraphicsContext.Shading {
        let end = across ? CGPoint(x:box.maxX,y:0) : CGPoint(x:0,y:box.maxY)
        return .linearGradient(Gradient(colors:colors),startPoint:.zero,endPoint:end)
    }
    func glow(_ g: inout GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ color: Color) {
        let frame = CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2)
        g.fill(Path(ellipseIn:frame),with:.radialGradient(Gradient(colors:[color,color.opacity(0.5),color.opacity(0)]),
                center:p,startRadius:0,endRadius:r))
    }

    func foundation(_ g: inout GraphicsContext) {
        let deep = tint(0x010627)
        // Leave a translucent lip outside the cobalt core.
        let core = Path(roundedRect: box.insetBy(dx: 1.35, dy: 1.35),
                        cornerRadius: max(0, layout.corner-1.35))
        let blues = [tint(0x338cf8), tint(0x1229a3), deep, tint(0x051372), tint(0x124dcb), tint(0x0d1754)]
        g.fill(core, with: gradient(blues, across: layout.side))
        // Cobalt threads run continuously through the glass, including the ends.
        let length = layout.side ? box.height : box.width
        let w = layout.thickness
        for j in 0..<7 {
            func point(_ a: CGFloat, _ b: CGFloat) -> CGPoint {
                layout.side ? CGPoint(x:b*w,y:a) : CGPoint(x:a,y:b*w)
            }
            var line = Path()
            let level = 0.08 + CGFloat(j)*0.14
            line.move(to:point(0,level))
            var x: CGFloat = 0
            while x < length && w > 0 {
                let pull = 0.2 + 0.13 * sin(CGFloat(j)+x/w)
                line.addCurve(to:point(x+w*2,level),control1:point(x+w*0.73,level-pull),
                              control2:point(x+w*1.22,level+pull))
                x += w*2
            }
            g.stroke(line,with:.color(tint(0x39bfff,0.15)),lineWidth:1.2)
            g.stroke(line,with:.color(tint(0x4d7cff,0.13)),lineWidth:4)
        }
        // Refraction carries each large flower's hue to the nearest edge.
        // The plates go on last, so reflected color stays outside the content.
        for piece in layout.pieces where !piece.exposed && piece.face >= 8 {
            let center = piece.center
            let cross = layout.side ? center.x : center.y
            let edge: CGFloat = cross < w/2 ? 3 : w-3
            let p = layout.side ? CGPoint(x: edge, y: center.y) : CGPoint(x: center.x, y: edge)
            glow(&g, p, piece.radius * 1.48, piece.tint.opacity(0.68))
        }
        if let focus {
            let path = Path(roundedRect:focus,cornerRadius:layout.plateRadius(focus))
            g.stroke(path,with:.color(tint(0xff6500,0.42)),lineWidth:8)
            g.stroke(path,with:.color(tint(0xffb331,0.51)),lineWidth:5)
        }
    }

    func draw(_ s: Slice, in context: inout GraphicsContext, time: Double?, light: Double) {
        // Idle lights add only a glow over a cached face in the static canvas.
        // Moving pieces redraw both the rotating face and the fixed reflection.
        let paintFace = light == 0 || time != nil
        let underGlass = !s.exposed
        let (point, angle) = time.map { s.turned(at:$0) } ?? (s.center,s.angle)
        var g = context
        g.translateBy(x:point.x,y:point.y)
        let r = s.radius
        let rect = CGRect(x:-r,y:-r,width:2*r,height:2*r)
        if light > 0 {
            glow(&g,.zero,r*1.94,tint(0xffac15, time == nil ? light * 0.28 : light))
            g.stroke(Path(ellipseIn:rect),with:.color(tint(0xffe095,time == nil ? light * 0.44 : light)),lineWidth:2.4)
        } else {
            glow(&g,.zero,r*(s.exposed ? 2.2 : 1.36),s.tint.opacity(s.exposed ? 0.94 : 0.55))
        }
        if paintFace {
            var face = g
            face.rotate(by:.radians(angle))
            let index = s.face + (underGlass ? Cane.variety : 0)
            face.draw(Image(decorative: Cane.faces[index], scale: 1), in: rect)
        }
        if light > 0 {
            var lamp = g
            lamp.blendMode = .plusLighter
            let flare = tint(0xffae20,light*(time == nil ? 0.36 : 0.59))
            lamp.fill(Path(ellipseIn:rect),with:.radialGradient(Gradient(stops:[
                .init(color:flare.opacity(0.15),location:0),
                .init(color:flare.opacity(0.12),location:0.32),
                .init(color:flare.opacity(0.64),location:0.72),
                .init(color:flare,location:0.96),
                .init(color:flare.opacity(0.28),location:1)
            ]),center:.zero,startRadius:0,endRadius:r))
        }
        if paintFace {
            g.opacity = underGlass ? 0.64 : 1
            g.draw(Image(decorative:Cane.lens,scale:1),in:rect)
        }
    }

    func finish(_ g: inout GraphicsContext, tiles:[CGRect]) {
        // A broad reflection tapers away from the upper glass edge.
        let shine = layout.side ? CGPoint(x:box.width*0.18,y:0) : CGPoint(x:0,y:box.height*0.18)
        g.fill(Path(box),with:.linearGradient(Gradient(stops:[
            .init(color:.white.opacity(0.52),location:0),
            .init(color:.white.opacity(0.11),location:0.52),
            .init(color:.white.opacity(0.0),location:1)
        ]),startPoint:.zero,endPoint:shine))
        for rect in tiles + layout.controls {
            let selected = rect == focus
            let radius = layout.plateRadius(rect)
            let shape = Path(roundedRect:rect,cornerRadius:radius)
            let plate = selected ? Self.litPlate : Self.quietPlate
            let opacity = selected && pressed ? 0.966 : plate.opacity
            g.fill(shape, with: .color(tint(plate.ink, opacity)))
            g.stroke(shape,with:.color(tint(0x91d6ff,0.29)),lineWidth:0.65)
            if selected {
                g.stroke(shape,with:.color(tint(0xff9710,0.4)),lineWidth:3.4)
                g.stroke(shape,with:.color(tint(0xfff3ae)),lineWidth:1.38)
            }
        }
        let rim = [tint(0xffffff,0.57),tint(0x8bdbff,0.52),tint(0x4f7acd,0.45),
                   tint(0x8bcfff,0.48),tint(0xe3ffff,0.56)]
        func border(_ d: CGFloat) -> Path {
            Path(roundedRect:box.insetBy(dx:d,dy:d),cornerRadius:max(0,layout.corner-d))
        }
        g.stroke(border(1.4),with:gradient(rim,across:layout.side),lineWidth:2.7)
        g.stroke(border(2.7),with:.color(tint(0x02165f,0.75)),lineWidth:0.8)
        g.stroke(border(1.85),with:.color(tint(0xffffff,0.63)),lineWidth:0.52)
        g.stroke(border(0.5),with:gradient([.white,tint(0x80cfff),.white,tint(0x6e9bf5),.white],
                                           across:!layout.side),lineWidth:0.92)
    }
}
