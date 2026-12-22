import SwiftUI

struct Artist {
    typealias P = CGPoint
    let air: Air

    struct Wire {
        let start, control, end: P
        let width: Double
    }
    private(set) var wires: [Wire] = []
    private(set) var pieces: [(item: Pendant, color: Color, slot: CGRect)] = []

    mutating func wire(_ a: P, _ b: P, _ width: Double = 1, bend: Double = 0) {
        let control = P(x: (a.x+b.x)/2, y: (a.y+b.y)/2 - bend)
        wires.append(Wire(start: a, control: control, end: b, width: width))
    }

    // A bent, tapering sheet cut from a single outline. Keep its broad face
    // visible even at the most oblique part of the turn.
    static let fin: Path = {
        var p = Path()
        p.move(to: P(x: -0.50,y: 0.32))
        p.addCurve(to: P(x: 0.42,y: -0.48), control1: P(x: -0.38,y: -0.33), control2: P(x: 0.12,y: -0.48))
        p.addQuadCurve(to: P(x: 0.47,y: 0.01), control: P(x: 0.55,y: -0.49))
        p.addCurve(to: P(x: -0.50,y: 0.32), control1: P(x: 0.35,y: 0.56), control2: P(x: -0.12,y: 0.58))
        return p
    }()

    struct Pendant {
        let path: Path
        let center: P

        // Fit the complete turned silhouette, including the tilted tip of a fin.
        // Moving its suspension point with it keeps the wire attached.
        init(_ requested: P, _ w: Double, _ h: Double, disc: Bool, angle: Double, face: Double, in slot: CGRect) {
            let shape = disc ? Path(ellipseIn: CGRect(x: -0.5, y: -0.5, width: 1, height: 1)) : Artist.fin
            let turned = shape.applying(CGAffineTransform(rotationAngle: angle).scaledBy(x: w * face, y: h))
            let box = turned.boundingRect
            let scale = min(1, slot.width / box.width, slot.height / box.height)
            let x = min(max(requested.x, slot.minX - scale*box.minX), slot.maxX - scale*box.maxX)
            let y = min(max(requested.y, slot.minY - scale*box.minY), slot.maxY - scale*box.maxY)
            center = P(x: x, y: y)
            path = turned.applying(CGAffineTransform(translationX: x, y: y).scaledBy(x: scale, y: scale))
        }
    }

    mutating func hang(_ item: Pendant, from hook: P, color: Color, in slot: CGRect) {
        wire(hook, item.center)
        pieces.append((item, color, slot))
    }

    func draw(in g: GraphicsContext, light: CGSize) {
        for w in wires {
            var p = Path()
            p.move(to: w.start)
            p.addQuadCurve(to: w.end, control: w.control)
            g.stroke(p, with: .color(Paint.ink), style: StrokeStyle(lineWidth: w.width, lineCap: .round))
        }
        for (item, color, slot) in pieces {
            var wall = g
            wall.clip(to: Path(slot))
            // Feather the shadow without a blur pass. Only the shadow is clipped.
            let depth = min(0.85, min(slot.width, slot.height) * 0.064)
            for i in 0..<4 {
                let spread = Double(i) * 0.06
                let x = light.width * depth - item.center.x * spread
                let y = light.height * depth - item.center.y * spread
                let shadow = CGAffineTransform(translationX: x, y: y).scaledBy(x: 1+spread, y: 1+spread)
                wall.fill(item.path.applying(shadow), with: .color(.black.opacity(0.065)))
            }
            g.fill(item.path, with: .color(color))
        }
    }

    init(_ rig: Rig, air: Air) {
        self.air = air
        if rig.side {
            tiers(rig)
        } else {
            span(rig)
        }
    }

    // Link the drops across the narrow strip above the tiles and controls.
    mutating func span(_ rig: Rig) {
        let slots = (rig.ends + rig.gaps).sorted { $0.minX < $1.minX }
        var previous: P?
        for (i, r) in slots.enumerated() where r.width >= 5 && r.height >= 12 {
            let phase = Double(i) * 2.31
            let s = air.swing(r.midX, phase)
            let hook = P(x: r.midX, y: max(1, rig.top * (0.67 + 0.10*s)))
            if let a = previous, rig.top >= 3 {
                let bend = rig.top * 0.36
                wire(a, hook, 1.25, bend: bend)
                let pivot = P(x: (a.x + hook.x)/2, y: (a.y + hook.y - bend)/2)
                wire(P(x: pivot.x, y: 0.5), pivot)
                if rig.top >= 5 && hook.x - a.x >= 150 {
                    let rail = CGRect(x: a.x, y: 0, width: hook.x - a.x, height: rig.top)
                    let kick = air.swing(pivot.x, phase)
                    let center = P(x: pivot.x + kick * 12, y: rail.midY)
                    let fin = Pendant(center, rail.height * 3.7, rail.height, disc: false,
                                      angle: 0.09 + kick*0.12, face: air.facing(phase), in: rail)
                    pieces.append((fin, i.isMultiple(of: 2) ? Paint.blue : Paint.red, rail))
                }
            }
            previous = hook
            if r.width >= 40 && r.height >= 30 {
                balance(r, from: hook, swing: s, phase: phase)
                continue
            }
            let disc = [0, 2, 5, 6].contains(i % 8)
            let padding = r.width > 15 ? 1.65 : 0.45
            let d = min(r.width - 2*padding, 24, r.height * 0.40)
            let level = [0.59, 0.39, 0.69, 0.48, 0.68, 0.38, 0.55, 0.68][i % 8]
            let center = P(x: hook.x + d*0.28*s, y: r.height * (level + 0.11*s))
            let angle = disc ? 0.4*s : -0.08 + 0.36*s
            let h = disc ? d : min(r.height * 0.44, d * 2.05)
            let item = Pendant(center, d, h, disc: disc, angle: angle,
                               face: 0.44 + 0.56*air.facing(phase), in: r.insetBy(dx: padding, dy: 1))
            let colors = [Paint.red, Paint.blue, Paint.gold, Paint.red, Paint.ink, Paint.blue, Paint.red, Paint.gold]
            hang(item, from: hook, color: colors[i % colors.count], in: r)
        }
    }

    // Side Docks have very shallow horizontal gaps. Change the suspension
    // side at each occupied tier, leaving alternating gaps entirely open.
    mutating func tiers(_ rig: Rig) {
        var fromLeft = true
        let inset = max(1, rig.margin/2)
        var previousY = 5.0
        for rail in rig.endRails {
            let top = rail.minY == 0
            let hooks = rig.ends.filter { $0.minY == rail.minY }.map(\.midX)
            guard let first = hooks.first, let last = hooks.last else { continue }
            let link = top && rig.margin >= 2 && !rig.gaps.isEmpty
            let start = P(x: link ? inset : first, y: rail.midY)
            wire(start, P(x: last, y: rail.midY), 1.1)
            if link { previousY = rail.midY }
        }
        let levels = rig.gaps.enumerated().filter { i, r in
            i.isMultiple(of: 2) && r.height >= 4 && r.width >= 24
        }
        for (i, level) in levels.enumerated() {
            let r = level.element
            let phase = Double(i) * 2.24
            let s = air.swing(r.midY, phase)
            let left = r.minX + inset, right = r.maxX - inset
            let tilt = min(2, r.height * 0.27) * (0.62 + 0.38*s)
            let a = P(x: fromLeft ? left : right, y: r.midY + tilt)
            let b = P(x: fromLeft ? right : left, y: r.midY - tilt*0.4)
            if rig.margin >= 2 {
                wire(P(x: a.x, y: previousY), a, 0.85)
            }
            previousY = b.y
            fromLeft.toggle()
            let d = min(10, r.height - 0.35)
            let x = a.x + (b.x-a.x) * (0.64 + s*0.14)
            let center = P(x: x, y: r.midY)
            let item = Pendant(center, min(d*3.8, r.width*0.38), d, disc: false,
                               angle: 0.1 + s*0.15, face: 0.35 + 0.65*air.facing(phase), in: r.insetBy(dx: 1, dy: 0.15))
            wire(a, i == levels.count-1 ? item.center : b, 1.15, bend: r.height*0.3)
            pieces.append((item, [Paint.blue, Paint.red, Paint.gold, Paint.ink][i%4], r))
        }
        for (i, r) in rig.ends.enumerated() {
            let phase = Double(i) * 1.57
            let s = air.swing(r.midY, phase)
            let hook = P(x: r.midX, y: r.minY + 1)
            if r.width >= 40 && r.height >= 30 {
                balance(r, from: hook, swing: s, phase: phase)
                continue
            }
            let d = min(r.width - 1.6, r.height * 0.69, 19)
            guard d >= 5 else { continue }
            let disc = i.isMultiple(of: 2)
            let rail = rig.endRails.first { $0.minY == r.minY }
            let arm = P(x: r.midX, y: rail?.midY ?? hook.y)
            let center = P(x: arm.x + d*0.26*s, y: r.midY + (r.height-d)*0.12)
            let item = Pendant(center, d, disc ? d : d*0.89, disc: disc,
                               angle: 0.42*s, face: air.facing(phase), in: r.insetBy(dx: 0.65, dy: 1))
            hang(item, from: arm, color: [Paint.red,Paint.ink,Paint.gold,Paint.blue][i%4], in: r)
        }
    }

    mutating func balance(_ r: CGRect, from hook: P, swing: Double, phase: Double) {
        let arm = P(x: r.midX, y: r.minY + r.height*0.21)
        wire(hook, arm)
        let width = min(32, r.width*0.26)
        let d = min(width*1.33, r.height*0.47)
        let left = P(x: arm.x-width, y: arm.y+3*swing)
        let right = P(x: arm.x+width, y: arm.y-3*swing)
        wire(left, right, 1.25)
        for (j, root) in [left,right].enumerated() {
            let center = P(x: root.x + swing*d*0.18, y: r.minY + r.height*(j == 0 ? 0.68 : 0.48))
            let item = Pendant(center, d, j == 0 ? d : d*0.65, disc: j == 0, angle: 0.38*swing,
                               face: air.facing(phase + Double(j)), in: r.insetBy(dx: 1,dy: 1))
            hang(item, from: root, color: j == 0 ? Paint.red : Paint.blue, in: r)
        }
    }
}
