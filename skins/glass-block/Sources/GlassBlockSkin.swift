import DockMagicKit
import SwiftUI

struct GlassBlockSkin: DockSkin {
    let id = "glass-block"
    let name = "Glass Block"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 11) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: dye(0x008880).opacity(0.08),
                   text: dye(0x032929), secondaryText: dye(0x164847), separator: dye(0x387573))
    }
    func background(_ c: SkinContext) -> some View { Wall(c: c) }
}

private func dye(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
}

struct Brick {
    let outer: CGRect
    let inner: CGRect
    let radius: CGFloat

    init(_ tile: CGRect, side: Bool) {
        let scale = min(1.6, (side ? tile.width : tile.height)/40)
        let depth = min(6.75, max(5, 5.8 * scale))
        outer = tile.insetBy(dx:-0.75,dy:-0.75)
        inner = outer.insetBy(dx: depth, dy: depth)
        radius = min(10 * scale, min(outer.width, outer.height) * 0.24)
    }
    var depth: CGFloat { inner.minX - outer.minX }
    func contour(_ inset: CGFloat) -> Path {
        Path(roundedRect: outer.insetBy(dx:inset,dy:inset), cornerRadius:max(0,radius-inset))
    }
    var hoverOuter: Path { contour(0.9) }
    var hoverInner: Path { contour(depth - 0.8) }
    var face: Path { contour(depth) }
    static func pitch(_ span: CGFloat) -> CGFloat {
        min(20, max(16,span/4))
    }
    static func square(_ center: CGPoint, pitch: CGFloat) -> CGRect {
        let w = pitch - 4
        return CGRect(x:center.x-w/2,y:center.y-w/2,width:w,height:w)
    }
    static func count(length: CGFloat, pitch: CGFloat) -> Int {
        max(1,Int((length/pitch).rounded()))
    }
    func travel(_ t: Double) -> CGFloat {
        (1 - cos(t * 0.87 + 1.21)) * 0.5
    }
}

private struct Wall: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let bounds = CGRect(origin: .zero, size: size)
                g.fill(Path(bounds), with: .color(.white))
                let span = side ? size.width : size.height
                guard span > 0 else { return }
                let length = side ? size.height : size.width
                let pitch = Brick.pitch(span)
                let joint = max(0,c.separator.map { side ? $0.midY : $0.midX } ?? length)
                let across = Brick.count(length:span,pitch:pitch)
                let step = (span-pitch)/CGFloat(max(1,across-1))
                let plates = c.tiles.map { Brick($0,side:side).outer }
                let controls = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }
                let reserved = controls.map { Brick.square(CGPoint(x:$0.midX,y:$0.midY),pitch:pitch).insetBy(dx:-2,dy:-2) }
                // Keep a grout joint under the divider, even as the bar changes length.
                for i in -Int(ceil(joint/pitch))...max(0,Int(ceil((length-joint)/pitch))) {
                    let x = joint+CGFloat(i)*pitch
                    if x >= length { continue }
                    if let pin = c.pinButton, side, x+pitch/2 < pin.maxY { continue }
                    if i >= 0, c.addButton != nil { continue }
                    for j in 0..<across {
                        let y = CGFloat(j)*step
                        let box = CGRect(x:side ? y : x,y:side ? x : y,width:pitch,height:pitch)
                        if plates.contains(where: { $0.insetBy(dx:5,dy:5).contains(box) }) { continue }
                        let r = Brick.square(CGPoint(x:box.midX,y:box.midY),pitch:pitch)
                        if reserved.contains(where: { $0.intersects(r) }) { continue }
                        block(g,r,CGFloat(i*3+j*7))
                    }
                }
                func endRow(_ along: CGFloat, _ spacing: CGFloat) {
                    guard along+pitch/2 > 0, along-pitch/2 < length else { return }
                    var end = g
                    if along >= joint {
                        let start = joint+2
                        end.clip(to:Path(side ? CGRect(x:0,y:start,width:span,height:length) : CGRect(x:start,y:0,width:length,height:span)))
                    }
                    for k in -3...3 {
                        let cross = span/2+CGFloat(k)*spacing
                        let point = CGPoint(x:side ? cross : along,y:side ? along : cross)
                        let r = Brick.square(point,pitch:pitch)
                        if reserved.contains(where: { $0.insetBy(dx:1.95,dy:1.95).intersects(r) }) { continue }
                        block(end,r,CGFloat(k)+along)
                    }
                }
                if let pin = c.pinButton, side { endRow(pin.midY,pitch) }
                if let add = c.addButton, joint < length {
                    let anchor = side ? add.midY : add.midX
                    let spacing = max(pitch-3,abs((side ? add.midX : add.midY)-span/2))
                    for k in -3...3 {
                        let along = anchor+CGFloat(k)*pitch
                        if along >= joint { endRow(along,spacing) }
                    }
                }
                for (i,tile) in c.tiles.enumerated() {
                    let b = Brick(tile, side: side)
                    g.stroke(b.contour(0),with:.color(.white),lineWidth:1.8)
                    glass(g,b.outer,b.radius,CGFloat(i)*4,b.depth)
                    g.stroke(b.contour(b.depth-1.5),with:.color(dye(0x4aadae).opacity(0.58)),lineWidth:1.35)
                    g.stroke(b.face,with:.color(.white),lineWidth:2.45)
                    g.fill(b.face,with:.color(dye(c.pressedIndex == i ? 0xb9e8e4 : 0xedfffc)))
                }
                for (rect,control) in [(c.pinButton,SkinControl.pin),(c.addButton,.add),(c.settingsButton,.settings)] {
                    guard let rect else { continue }
                    let r = Brick.square(CGPoint(x:rect.midX,y:rect.midY),pitch:pitch)
                    g.fill(Path(roundedRect:r,cornerRadius:3.4),with:.linearGradient(Gradient(colors:[dye(0x268b98),dye(0xc9fff6),dye(0x288892)]),startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)))
                    let frost = c.pressedControl == control ? 0x81d8d5 : c.hoveredControl == control ? 0xb0f4ee : 0xecfffc
                    g.fill(Path(roundedRect:r.insetBy(dx:1.45,dy:1.45),cornerRadius:2.4),with:.color(dye(frost)))
                }
            }
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                let b = Brick(c.tiles[i],side:side)
                DMAnimation(c, fps: 10) { t in
                    Canvas { g,_ in
                        g.translateBy(x:-b.outer.minX,y:-b.outer.minY)
                        g.clip(to:b.hoverOuter)
                        g.clip(to:b.hoverInner,options:.inverse)
                        let r = b.outer
                        let axis = r.width >= r.height
                        let length = max(r.width,r.height)
                        let reach = max(length*0.43, min(r.width,r.height)*0.84)
                        let center = length*(0.2+0.6*b.travel(t))
                        func pool(_ d: CGFloat,_ offset: CGFloat,_ color: Color) {
                            let point = axis ? CGPoint(x:r.minX+d,y:r.midY+offset*r.height) : CGPoint(x:r.midX+offset*r.width,y:r.minY+d)
                            g.fill(Path(r),with:.radialGradient(Gradient(colors:[color,color.opacity(0.82),color.opacity(0.27),color.opacity(0)]),center:point,startRadius:0,endRadius:reach))
                        }
                        let shade = dye(c.pressedIndex == i ? 0x35989c : 0x49a5af)
                        let light = dye(0xfaffef)
                        pool(center,-0.38,shade.opacity(0.76))
                        pool(center+reach*0.19,0.38,shade.opacity(0.68))
                        pool(center-reach*0.77,0.35,light.opacity(0.85))
                        pool(center-reach*0.92,-0.4,light.opacity(0.82))
                    }
                }
                .frame(width:b.outer.width,height:b.outer.height)
                .offset(x:b.outer.minX,y:b.outer.minY)
            }
        }.clipShape(RoundedRectangle(cornerRadius:11))
    }

    func block(_ g: GraphicsContext,_ box: CGRect,_ seed: CGFloat) {
        let r = box
        let w = r.width
        var h = g
        let outline = Path(roundedRect:r,cornerRadius:w*0.19)
        h.clip(to:outline)
        let colors = [dye(0x319ca5),dye(0xb5fff7),dye(0x51bdbf),dye(0xc4fff4),dye(0x319ca5)]
        h.fill(outline,with:.linearGradient(Gradient(colors:colors),startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)))
        h.translateBy(x:r.minX,y:r.minY)
        h.scaleBy(x:w,y:w)
        let bend = 0.2*sin(seed)
        var ripple = Path()
        ripple.move(to:CGPoint(x:-0.1,y:0.22))
        ripple.addCurve(to:CGPoint(x:1.1,y:0.56),control1:CGPoint(x:0.35,y:0.98+bend),control2:CGPoint(x:0.65,y:-0.28))
        ripple.addCurve(to:CGPoint(x:-0.1,y:0.38),control1:CGPoint(x:0.55,y:0.15),control2:CGPoint(x:0.38,y:1.12+bend))
        h.fill(ripple,with:.color(.white.opacity(0.69)))
        g.stroke(Path(roundedRect:r.insetBy(dx:0.55,dy:0.55),cornerRadius:w*0.17),with:.color(dye(0x279398).opacity(0.72)),lineWidth:1.1)
    }

    func glass(_ context: GraphicsContext,_ r: CGRect,_ radius: CGFloat,_ seed: CGFloat,_ depth: CGFloat) {
        var g = context
        let shape = Path(roundedRect:r,cornerRadius:radius)
        g.clip(to:shape)
        g.fill(shape,with:.linearGradient(Gradient(colors:[dye(0x479b9d),dye(0xc5fffa),dye(0x77cfca),dye(0xe0fffa),dye(0x38999e)]),startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)))

        for k in 0..<4 {
            var h = g
            let width = k % 2 == 0 ? r.width : r.height
            let a = CGFloat(k) * .pi/2
            h.translateBy(x:k == 1 || k == 2 ? r.maxX : r.minX, y:k >= 2 ? r.maxY : r.minY)
            h.rotate(by:.radians(a))
            for layer in 0..<3 {
                let phase = CGFloat(k)*3+seed+CGFloat(layer)*1.7
                let mid = depth * [0.98,0.71,0.34][layer]
                var wave = Path()
                wave.move(to:CGPoint(x:0,y:mid))
                var x: CGFloat = -depth*(1.4+sin(phase))
                while x < width {
                    let length = depth*(3.6+1.35*sin(x/depth+phase))
                    let swing = depth * 0.62
                    wave.addCurve(to:CGPoint(x:x+length,y:mid),control1:CGPoint(x:x+length*0.35,y:mid+swing),control2:CGPoint(x:x+length*0.72,y:mid-swing))
                    x += length
                }
                wave.addLine(to:CGPoint(x:x,y:0))
                wave.addLine(to:.zero)
                wave.closeSubpath()
                let dark = dye(k < 2 ? 0x53b4be : 0x42a2af)
                let colors = [[dark.opacity(0.68),dye(0xb9f6ed),dark.opacity(0.8)],
                              [dye(0x94e5df),dye(0xfaffff),dye(0x8be2df)],
                              [dark,dye(0xd2fff8),dark]][layer]
                h.fill(wave,with:.linearGradient(Gradient(colors:colors),startPoint:.zero,endPoint:CGPoint(x:depth*3.5,y:depth),options:.mirror))
            }
        }
        g.stroke(shape,with:.color(dye(0x439fa6).opacity(0.8)),lineWidth:1.5)
    }
}
