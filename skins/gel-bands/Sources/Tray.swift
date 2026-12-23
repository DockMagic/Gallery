import SwiftUI
import DockMagicKit

extension GraphicsContext {
    func ramp(_ r: CGRect, _ colors: [Color], across: Bool = false, radius: CGFloat = 0) {
        guard r.width > 0, r.height > 0 else { return }
        fill(Path(roundedRect: r, cornerRadius: radius),
             with: .linearGradient(Gradient(colors: colors), startPoint: r.origin,
                    endPoint: CGPoint(x: across ? r.maxX : r.minX, y: across ? r.minY : r.maxY)))
    }

    // Bounded elliptical falloff gives the dye a soft fringe without a blur pass.
    func light(_ at: CGPoint, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
        guard w > 0, h > 0 else { return }
        var layer = self
        layer.translateBy(x: at.x, y: at.y)
        layer.scaleBy(x: w / 2, y: h / 2)
        layer.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
                   with: .radialGradient(Gradient(colors: [color, color.opacity(0.48), color.opacity(0)]),
                                         center: .zero, startRadius: 0, endRadius: 1))
    }

    func tray(_ size: CGSize, side: Bool) {
        let w = size.width, h = size.height
        let bounds = CGRect(origin: .zero, size: size)
        let ring = Path { outline in
            outline.addRect(bounds)
            outline.addRect(bounds.insetBy(dx: 3, dy: 3))
        }
        fill(ring, with: .color(Color(0x06060C)), style: FillStyle(eoFill: true))
        stroke(Path(bounds.insetBy(dx: 0.5, dy: 0.5)), with: .color(Color(0x282936)), lineWidth: 1)

        let body = bounds.insetBy(dx: 2.8, dy: 2.8)
        ramp(body, [Color(0x413AAA), Color(0x24228B).opacity(0.92), Color(0x14145B).opacity(0.9),
                    Color(0x3028A0), Color(0x272487)], across: side, radius: 1.1)
        var gel = self
        gel.clip(to: Path(body))
        let length = side ? h : w
        let depth = side ? w : h
        var x: CGFloat = 0
        var n = 0
        while x < length {
            let step = 9 + 5 * abs(sin(CGFloat(n) * 7.61))
            let band = side ? CGRect(x: 0, y: x, width: w, height: step)
                            : CGRect(x: x, y: 0, width: step, height: h)
            gel.ramp(band, [Color(0x080739).opacity(0.21), .clear,
                            Color(0xA6BFFF).opacity(0.10), .clear], across: !side)
            x += step
            n += 1
        }
        var p: CGFloat = 15
        while p < length + 40 {
            let offset = depth * (0.5 + 0.47 * cos(p * 0.12))
            let center = side ? CGPoint(x: offset, y: p) : CGPoint(x: p, y: offset)
            gel.light(center, side ? depth * 1.6 : 215, side ? 215 : depth * 1.6,
                      Color(0x858AFF).opacity(0.46))
            p += 92 + 32 * sin(p * 0.9)
        }
        // Light caught at the cut edges and the black lip below.
        for flip in [false, true] {
            var edge = gel
            if flip {
                edge.translateBy(x: w, y: h)
                edge.scaleBy(x: -1, y: -1)
            }
            let bevel = [Color(0xADADFF).opacity(flip ? 0.46 : 0.67),
                         Color(0x6C74FF).opacity(0.54), Color(0x2822AE).opacity(0)]
            edge.ramp(CGRect(x: 3, y: 2.8, width: w - 6, height: 4.4), bevel)
            edge.ramp(CGRect(x: 2.8, y: 3, width: 4.4, height: h - 6), bevel, across: true)
        }
    }

    func sample(_ r: CGRect, index: Int, side: Bool) {
        let cut = side ? min(9, max(4, r.width * 0.185 - 8)) : 0.35
        let face = r.insetBy(dx: cut, dy: side ? 2.8 : 3.2)
        let length = face.width
        for lower in [false, true] {
            let y = lower ? face.maxY + 1.6 : face.minY - 1.6
            let a = 0.5 + 0.16 * sin(CGFloat(index) * 2.8 + (lower ? 1.5 : 0))
            light(CGPoint(x: face.minX + a * length, y: y),
                  length * 0.63, 7, Color(0x7C9EFF).opacity(0.65))
        }
        let lip = face.insetBy(dx: 0, dy: -1.45)
        ramp(lip, [Color(0x040429), Color(0x16115D), Color(0x615DE5).opacity(0.82)], radius: 3)
        ramp(face, [Color(0x050627), Color(0x161452), Color(0x101140),
                    Color(0x0A0A2E), Color(0x17144B)], radius: 2.4)
        let pool = face.insetBy(dx: 1, dy: 2)
        ramp(pool, [Color(0x272478).opacity(0.44), .clear, .clear,
                    Color(0x201D75).opacity(0.32)], across: true, radius: 2)
        // A dark loading slot in the upper edge, with light on its lower wall.
        let span = min(54, face.width * (0.41 + 0.08 * cos(CGFloat(index) * 4.0)))
        let tight = r.width < 1.25 * r.height || r.height < 53
        let slot = CGRect(x: r.midX - span/2, y: r.minY - (tight ? 2.7 : 1.6),
                          width: span, height: tight ? 2.8 : 4.3)
        ramp(slot, [Color(0x0C0A3B), Color(0x03051E), Color(0x232271)], radius: 1.4)
    }

    func channel(_ lane: Lane) {
        let box = CGRect(x: lane.x - lane.width/2 - 0.55, y: lane.top - 1.7,
                         width: lane.width + 1.1, height: lane.height + 3.4)
        ramp(box, [Color(0x181471).opacity(0.36), Color(0x0C1652), Color(0x102C71),
                   Color(0x0C144B), Color(0x231682).opacity(0.45)], across: true, radius: 1.5)
        ramp(box.insetBy(dx: 1, dy: 0),
             [Color(0x06072F), .clear, .clear, Color(0x4244BB).opacity(0.54)], radius: 1.3)
        let slit = CGRect(x: box.minX + 1, y: box.minY, width: box.width - 2, height: 3.8)
        ramp(slit, [Color(0x000421), Color(0x030D28), Color(0x367E99)], radius: 0.8)
    }

    func terminals(_ c: SkinContext) {
        for (frame, hot, down) in [
            (c.pinButton, c.hoveredControl == .pin, c.pressedControl == .pin),
            (c.addButton, c.hoveredControl == .add, c.pressedControl == .add),
            (c.settingsButton, c.hoveredControl == .settings, c.pressedControl == .settings)
        ] {
            guard let frame else { continue }
            let socket = frame.insetBy(dx: -1.6, dy: 0.7)
            let shade = down ? 0x0A5C51 : hot ? 0x10405C : 0x171457
            ramp(socket, [Color(0x080831), Color(shade), Color(shade), Color(0x5558BF)], radius: 4.2)
            let y = frame.midY
            for sign: CGFloat in [-1, 1] {
                let reach = min(8, (sign < 0 ? frame.minX : c.size.width-frame.maxX) - 4)
                guard reach >= 4, c.edge == .bottom || frame == c.pinButton ||
                    (frame.midX < c.size.width/2) == (sign < 0) else { continue }
                let x = frame.midX + sign * (frame.width/2 + reach/2 + 0.5)
                let mid = CGPoint(x: x, y: y)
                let ink = Color(0x45FF9E)
                light(mid, reach + 2, 14, ink.opacity(hot ? 0.72 : 0.32))
                ramp(CGRect(x: x - reach/2, y: y - 2, width: reach, height: down ? 6 : 4),
                     [ink.opacity(0.20), ink.opacity(hot ? 1 : 0.78), ink.opacity(0.24)], radius: 1)
            }
        }
    }
}
