import SwiftUI

private func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
    CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)
}

private func footprint(_ r: CGRect, _ bevel: CGFloat) -> Path {
    let d = min(bevel, r.width / 4, r.height / 4)
    let l = r.minX, t = r.minY, b = r.maxY, e = r.maxX
    var p = Path()
    p.addLines([CGPoint(x: l + d, y: t), CGPoint(x: e - d, y: t), CGPoint(x: e, y: t + d),
                CGPoint(x: e, y: b - d), CGPoint(x: e - d, y: b), CGPoint(x: l + d, y: b),
                CGPoint(x: l, y: b - d), CGPoint(x: l, y: t + d)])
    p.closeSubpath()
    return p
}

private extension GraphicsContext {
    func track(_ pairs: [(CGFloat, CGFloat)], width: CGFloat = 1.12) {
        var p = Path()
        p.addLines(pairs.map { CGPoint(x: $0.0, y: $0.1) })
        stroke(p, with: .color(Ink.color(0xB15629)), style: .init(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    func via(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat = 1.9) {
        for (scale, hex) in [(1.0, 0x985027), (0.8, 0xFFC453), (0.43, 0x593620)] {
            let d = radius * 2 * scale
            fill(Path(ellipseIn: box(x,y,d,d)), with: .color(Ink.color(hex)))
        }
    }

    func pad(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, active: Bool = false) {
        let r = box(x,y,w,h)
        fill(Path(roundedRect: r, cornerRadius: 0.45), with: .color(Ink.color(active ? 0xE65000 : 0xA85C26)))
        let metal = Path(roundedRect: r.insetBy(dx: 0.42, dy: 0.42), cornerRadius: 0.2)
        fill(metal, with: .linearGradient(Gradient(colors: (active ? [0xFF8B05, 0xFF6900, 0xF54C00] :
           [0xFFDE79, 0xECB349, 0xC5772D]).map(Ink.color)), startPoint: r.origin, endPoint: CGPoint(x: r.maxX,y: r.maxY)))
    }

    func part(_ x: CGFloat, _ y: CGFloat, standing: Bool = false) {
        let w: CGFloat = standing ? 3.0 : 10
        let h: CGFloat = standing ? 10 : 3.4
        let r = box(x, y, w, h)
        stroke(Path(roundedRect: r, cornerRadius: 0.45), with: .color(Ink.color(0x976F4D)), lineWidth: 0.65)
        for delta: CGFloat in [-3, 3] {
            pad(x + (standing ? 0 : delta), y + (standing ? delta : 0), 2.2, 2.2)
        }
    }
}

extension Circuit {
    func draw(_ context: inout GraphicsContext) {
        var g = context
        orient(&g)
        let board = CGRect(x: 0, y: 0, width: length, height: breadth)
        g.fill(Path(board), with: .linearGradient(Gradient(colors: [0xF6EBD5, 0xFFF7E7, 0xF1DFC1].map(Ink.color)),
               startPoint: .zero, endPoint: CGPoint(x: 0,y: breadth)))
        g.stroke(Path(roundedRect: board.insetBy(dx: 0.35, dy: 0.35), cornerRadius: 5),
                 with: .color(Ink.color(0xD0AB78)), lineWidth: 0.7)

        // The upper rail serves every chip. The return side is broken into individual nets.
        let end = max(origin, length - 6)
        g.track([(origin, rail), (end, rail)])
        g.via(origin, rail, rail)
        g.via(end, rail, rail)
        for i in tiles.indices {
            let r = chip(i)
            for x in banks(r) {
                let turn = max(0, r.minY - rail) * 0.6
                g.track([(x - turn, rail), (x, rail + turn), (x, r.minY)])
            }
            if r.width > 74 && r.minY > rail + 3.8 {
                let a = r.minX + 26, b = r.maxX - 26
                let y = r.minY - 1.65
                let delta = y - rail
                let split = a + (b-a) * (i.isMultiple(of: 2) ? 0.38 : 0.62)
                g.track([(a,y),(split-delta,y),(split,rail)])
                g.track([(split+5,rail),(split+5+delta,y),(b,y)])
                g.via(a,y,1.7)
                g.pad(b,y,3.75,2.35)
            } else if r.width > 57 {
                let y = r.minY - 1.55
                let u = r.midX
                g.track([(u-4,y), (u+2,y), (u+2+y-rail,rail)])
                g.via(u-4,y,1.55)
            }
            returnNet(g, r, i)
            if i > 0 {
                gap(g, after: chip(i - 1), before: r)
            }
        }
        if let first = tiles.first, first.minX >= 7, !vertical {
            let x = first.minX - 3
            g.track([(x,rail),(x, breadth * 0.32),(x - 2, breadth * 0.32 + 2),(x - 2, breadth - 8)])
            g.via(x - 2, breadth - 8)
            g.via(x, breadth * 0.32)
        }
        if let last = tiles.last, let s = separator {
            let space = s.minX - last.maxX
            if space > 6 {
                let x = last.maxX + space * 0.56
                g.track([(x,rail), (x,breadth * 0.22)])
                g.via(x,breadth * 0.22)
                g.part(x,breadth * 0.5,standing:true)
                g.via(x,breadth * 0.78)
            }
        }
        for i in tiles.indices {
            package(g, chip(i), active: target == i, small: false)
        }
        for control in buttons {
            if vertical && control.frame.midX < (tiles.first?.minX ?? 0) && breadth >= 40 {
                let x = control.frame.midX
                let y = control.frame.minY - 6
                g.track([(x-2,rail),(x-2,y-2),(x,y)])
                g.via(x,y)
                g.part(x, breadth-y, standing: true)
            }
            package(g, control.frame.insetBy(dx: 0.55, dy: 0.55), active: control.active, small: true)
        }
    }

    private func returnNet(_ g: GraphicsContext, _ r: CGRect, _ index: Int) {
        let y = breadth - rail
        let a = banks(r)[0], b = banks(r).last!
        let l = r.minX + 2, e = r.maxX - 2
        let d = max(0, min(2.3, y - r.maxY))
        g.track([(l,y), (a-d,y), (a,y-d), (a,r.maxY)])
        g.via(l,y,rail)
        g.track([(b,r.maxY), (b,y-d), (b+d,y), (e,y)])
        g.via(e,y,rail)
        guard b - a > 32 else { return }
        let near = a + 11, far = b - 11
        let inset = max(0, d - 0.35)
        if b - a > 57 && !vertical {
            let mid = r.midX + (index.isMultiple(of: 2) ? -6 : 6)
            g.track([(near,y),(mid-15,y),(mid-15+inset,y-inset),(mid-7,y-inset)])
            g.part(mid,y-0.7)
            g.track([(mid+7,y-inset),(mid+15,y-inset),(mid+15+inset,y),(far,y)])
        } else {
            g.track([(near,y),(r.midX-3,y),(r.midX-3+inset,y-inset),(far,y-inset)])
        }
        g.pad(near,y,3,2.4)
        g.pad(far, b-a > 57 && !vertical ? y : y-inset, 3, 2.4)
    }

    private func gap(_ g: GraphicsContext, after a: CGRect, before b: CGRect) {
        let x = (a.maxX + b.minX) / 2
        let space = b.minX - a.maxX
        guard space >= 5 else { return }
        let shift = min(1.7, (space - 4) / 2)
        let low = breadth - 7
        g.track([(x-shift,rail), (x-shift,6), (x,6+shift), (x,breadth*0.32)])
        g.via(x, breadth*0.32,1.6)
        g.track([(x,breadth*0.68), (x,low-shift), (x+shift,low), (x+shift,breadth-rail)])
        g.via(x,breadth*0.68,1.6)
        g.pad(x+shift,breadth-rail,2.6,2.3)
        if breadth > 41 && space >= 8 { g.part(x, breadth*0.5,standing:true) }
    }

    private func package(_ g: GraphicsContext, _ r: CGRect, active: Bool, small: Bool) {
        let bevel: CGFloat = small ? 2.1 : 4.3
        let edge = footprint(r,bevel)
        let lead = min(3.25, max(1.15, r.minY - rail - 1.4))
        if !small {
            for bank in banks(r) {
                let count = r.width > 44 ? 2 : 1
                for k in -count...count {
                    let x = bank + CGFloat(k)*3.9
                    for y in [r.minY - lead/2, r.maxY + lead/2] {
                        g.pad(x,y,2.45,lead+0.65,active:active)
                    }
                }
            }
        }
        let n = small ? 1 : min(3,max(1,Int((r.height - 12)/8)))
        let reach: CGFloat = small ? 1.35 : (vertical ? 1.65 : 2.35)
        for k in -n...n {
            let y = r.midY + CGFloat(k) * (small ? 2.5 : 3.65)
            for x in [r.minX-reach/2, r.maxX+reach/2] {
                g.pad(x,y,reach+0.5,small ? 1.5 : 2.05,active:active)
            }
        }

        let shade = active ? (pressed ? Ink.down : Ink.hover) : Ink.cream
        g.fill(footprint(r.offsetBy(dx: 0,dy: 0.8),bevel), with: .color(Ink.color(0x9B5526).opacity(0.55)))
        g.fill(edge, with: .linearGradient(Gradient(colors: [active ? 0xFFF1CF : 0xFFFFF8, shade].map(Ink.color)),
               startPoint: r.origin, endPoint: CGPoint(x:r.minX,y:r.maxY)))
        g.stroke(footprint(r.insetBy(dx: 1,dy: 1), bevel - 0.55), with: .color(.white.opacity(0.84)), lineWidth: 0.85)
        g.stroke(edge, with: .color(Ink.color(active ? 0xE55B00 : 0xAA7044)), lineWidth: active ? 1.55 : 0.85)
    }
}
