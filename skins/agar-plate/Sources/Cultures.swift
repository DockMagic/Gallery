import DockMagicKit
import SwiftUI

struct Growth {
    let from: Double
    let to: Double
    let start: TimeInterval
    var duration: Double { abs(to - from) * (to > from ? 1.85 : 3.4) }

    func value(at time: TimeInterval) -> Double {
        guard duration > 0, time < start + duration else { return to }
        return from + (to - from) * max(0, (time - start) / duration)
    }
}

struct Cultures: View {
    let c: SkinContext
    let dishes: [Dish]
    let reduced: Bool

    var body: some View {
        ZStack {
            ForEach(dishes.prefix(2).indices, id: \.self) { i in
                let d = dishes[i]
                if d.unit > 0 {
                    let p = Rim(d).point(i == 0 ? 0 : 0.5)
                    let extent = 4*d.unit
                    DMAnimation(c, fps: 1) { time in
                        let phase = time * 0.13 + Double(i)*2.8
                        let size = d.unit * (1.9 + 0.52 * sin(phase))
                        Canvas { g, _ in
                            g.translateBy(x: extent - p.x, y: extent - p.y)
                            g.clip(to: d.cultureMask, style: FillStyle(eoFill: true))
                            g.colony(p, size, i, 17 + i)
                        }
                        .frame(width: extent*2, height: extent*2)
                    }
                    .position(p)
                }
            }
            ForEach(dishes.indices, id: \.self) { i in
                let active = c.hoveredIndex == i || c.pressedIndex == i
                Bloom(c: c, dish: dishes[i], index: i, active: active, pressed: c.pressedIndex == i, reduced: reduced)
            }
        }
    }
}

private struct Bloom: View {
    let c: SkinContext
    let dish: Dish
    let index: Int
    let active: Bool
    let pressed: Bool
    let reduced: Bool
    @State private var transition: Growth?
    @State private var settled: Bool?

    @ViewBuilder func render(_ progress: Double) -> some View {
        if progress > 0 && dish.unit > 0 {
            let box = dish.rect.insetBy(dx: -2, dy: -2)
            Canvas { g, _ in
                g.translateBy(x: -box.minX, y: -box.minY)
                g.culture(dish, index, progress, pressed)
            }
            .frame(width: box.width, height: box.height)
            .position(x: box.midX, y: box.midY)
        }
    }

    var body: some View {
        ZStack {
            if let transition, !reduced {
                DMAnimation(c, fps: 10) { _ in
                    let progress = transition.value(at: Date.timeIntervalSinceReferenceDate)
                    ZStack { render(progress) }
                        .onChange(of: progress == transition.to, initial: true) { _, finished in
                            if finished {
                                settled = active
                                self.transition = nil
                            }
                        }
                }
            } else {
                render((settled ?? active) ? 1 : 0)
            }
        }
        .onAppear { settled = active }
        .onChange(of: active) { old, new in
            let now = Date.timeIntervalSinceReferenceDate
            let current = transition?.value(at: now) ?? (old ? 1.0 : 0.0)
            if reduced { settled = new }
            transition = reduced ? nil : Growth(from: current, to: new ? 1 : 0, start: now)
        }
        .onChange(of: reduced) { _, _ in
            settled = active
            transition = nil
        }
    }
}

// Arc length, starting halfway along the top. Reflecting a quarter gives
// even spacing on both straight runs and all four bends at any aspect ratio.
struct Rim {
    let center: CGPoint
    let x: CGFloat
    let y: CGFloat
    let radius: CGFloat
    let quarter: CGFloat

    init(_ d: Dish) {
        center = CGPoint(x: d.rect.midX, y: d.rect.midY)
        let inset = (d.inner + d.outer)/2
        radius = d.radius - inset
        x = d.rect.width/2 - d.radius + inset - d.insetX(inset)
        y = d.rect.height/2 - d.radius
        quarter = x + y + .pi*radius/2
    }

    func point(_ t: Double) -> CGPoint {
        let f = t - floor(t)
        let h = min(f, 1-f)
        let a = 4 * quarter * min(h, 0.5-h)
        let u: CGFloat
        let v: CGFloat
        if a < x {
            u = a
            v = y + radius
        } else if a > quarter - y {
            u = x + radius
            v = quarter - a
        } else {
            let angle = (a - x)/radius
            u = x + radius*sin(angle)
            v = y + radius*cos(angle)
        }
        return CGPoint(x: center.x + (f > 0.5 ? -u : u), y: center.y + (h > 0.25 ? v : -v))
    }
}

extension Rim {
    // Shift a little across the width of the glass while following its curve.
    func surface(_ t: Double, _ offset: Double) -> CGPoint {
        let p = point(t)
        let a = point(t-0.001)
        let b = point(t+0.001)
        let dx = b.x-a.x, dy = b.y-a.y
        let scale = offset/max(0.001, hypot(dx,dy))
        return CGPoint(x: p.x-dy*scale, y: p.y+dx*scale)
    }
}

struct Patch {
    let location: Double
    let radius: Double
    let offset: Double
    let pigment: Int
    let seed: Int

    static func group(_ rim: Rim, unit: Double, index: Int) -> [Patch] {
        let seed = 67 + 103*index
        var scatter = Scatter(seed)
        let half = max(2, Int(round(2*rim.quarter / (47*unit))))
        var patches: [Patch] = []
        // Weight the intervals independently on each half of the dish.
        for side in 0...1 {
            let gaps = (0..<half).map { _ in scatter.sample(0.42, 1.65) }
            let total = gaps.reduce(0,+)
            var position = Double(side)*0.5
            for j in 0..<half {
                let i = side*half+j
                let base: Int
                if j == 0 { base = side }
                else if i == 1 { base = 2 }
                else { base = Int(scatter.sample(0, half == 2 ? 2 : 3)) }
                let hue = (base + (index < 2 ? 0 : index % 3)) % 3
                let r = j == 0 ? scatter.sample(3.32,4.18) : scatter.sample(2.23,4.16)
                patches.append(Patch(location: position, radius: r, offset: scatter.sample(-0.85,0.85),
                                     pigment: hue, seed: seed+31*i))
                position += 0.5*gaps[j]/total
            }
        }
        return patches
    }

    func growth(_ progress: Double) -> Double {
        let distance = abs(location - 0.5)
        let delay = 0.69 * 4 * min(distance, 0.5-distance)
        return max(0,min(1,(progress-delay)/0.31))
    }
}

private let pigments: [[Color]] = [
    [ink(0x416851), ink(0x678d6b), ink(0xacc59b)],
    [ink(0x693653), ink(0x945778), ink(0xd5a4bd)],
    [ink(0xfffdf5), ink(0xffffff), ink(0xd4dcd1)]
]

extension GraphicsContext {
    mutating func colony(_ p: CGPoint, _ r: CGFloat, _ color: Int, _ seed: Int) {
        guard r > 0.1 else { return }
        let tones = pigments[color]
        var scatter = Scatter(seed)
        let shade = color == 2 ? ink(0x636c64,0.85) : tones[1].opacity(0.57)
        spot(p, r*1.57, [shade, shade, shade.opacity(0.66), shade.opacity(0)])

        // Slight lobes break the outline. Hairs vary in length and lean,
        // with a dry, diffuse centre laid over their roots.
        var fibres = Path()
        var wisps = Path()
        let twist = scatter.sample(0,6.28)
        for j in 0..<54 {
            let angle = (Double(j) + scatter.sample()) * .pi/27
            let lobe = 1 + 0.12*sin(5*angle + twist) + 0.08*cos(3*angle-twist)
            let length = r*lobe*scatter.sample(0.82,1.43)
            let dx = cos(angle), dy = sin(angle)
            let lean = r*scatter.sample(-0.24,0.24)
            let root = CGPoint(x: p.x + dx*r*0.38, y: p.y + dy*r*0.38)
            let tip = CGPoint(x: p.x + dx*length - dy*lean, y: p.y + dy*length + dx*lean)
            if j.isMultiple(of: 3) {
                wisps.move(to: root)
                wisps.addLine(to: tip)
            } else {
                fibres.move(to: root)
                fibres.addLine(to: tip)
            }
        }
        stroke(fibres, with: .color(tones[1].opacity(0.83)), lineWidth: r*0.15)
        stroke(wisps, with: .color(tones[2].opacity(0.83)), lineWidth: r*0.106)
        spot(p, r, [tones[0], tones[0].opacity(0.94), tones[1].opacity(0.87), tones[1].opacity(0)])
    }

    // Broken, angular branches emerge independently from each patch.
    // Distances along the rim are in tile units, transverse offsets in the same units.
    mutating func frost(_ rim: Rim, _ patch: Patch, _ s: Double, _ growth: Double) {
        let tones = pigments[patch.pigment]
        let tint = patch.pigment == 2 ? ink(0x96a298) : tones[0]
        var scatter = Scatter(patch.seed+174)
        var stems = Path()
        var forks = Path()
        func onGlass(_ x: Double, _ y: Double) -> CGPoint {
            rim.surface(patch.location + x*s/(4*rim.quarter), y*s)
        }
        let primary = scatter.sample() < 0.5 ? 1.0 : -1.0
        for arm in 0...1 {
            let sign = arm == 0 ? primary : -primary
            let reach = arm == 0 ? scatter.sample(12.5,18.5) : scatter.sample(4,10)
            var x = 0.0
            var y = patch.offset
            stems.move(to: onGlass(x,y))
            while x < reach {
                let dx = min(reach-x, scatter.sample(1.5,3.1))
                x += dx
                y = min(1.98,max(-1.98,y*0.56 + scatter.sample(-1.76,1.76)))
                let node = onGlass(sign*x*growth, y*growth)
                stems.addLine(to: node)
                if scatter.sample() < 0.76 {
                    let bend = scatter.sample(1.35,3.12) * (y > 0 ? -1 : 1)
                    let length = scatter.sample(1.5,4.85)
                    let elbow = onGlass(sign*(x+length*0.48)*growth, (y+bend*0.76)*growth)
                    forks.move(to: node)
                    forks.addLine(to: elbow)
                    forks.addLine(to: onGlass(sign*(x+length)*growth, (y+bend)*growth))
                    if scatter.sample() < 0.55 {
                        forks.move(to: elbow)
                        forks.addLine(to: onGlass(sign*(x+length*0.73)*growth, (y+bend*1.75)*growth))
                    }
                }
            }
        }
        stroke(stems, with: .color(tint.opacity(0.29)), lineWidth: 1.78*s)
        if patch.pigment == 2 {
            stroke(forks, with: .color(tint.opacity(0.58)), lineWidth: 1.47*s)
        }
        stroke(stems, with: .color(tones[1].opacity(0.91)), lineWidth: 0.93*s)
        stroke(forks, with: .color(tones[1].opacity(0.93)), lineWidth: 0.78*s)
    }

    mutating func culture(_ d: Dish, _ index: Int, _ progress: Double, _ pressed: Bool) {
        let rim = Rim(d)
        let s = d.unit
        let patches = Patch.group(rim, unit: s, index: index)
        clip(to: d.cultureMask, style: FillStyle(eoFill: true))
        for patch in patches {
            let growth = patch.growth(progress)
            if growth > 0 { frost(rim, patch, s, growth) }
        }
        for patch in patches {
            let growth = patch.growth(progress)
            guard growth > 0 else { continue }
            let p = rim.surface(patch.location, patch.offset*min(s,1.45))
            let size = patch.radius*s*(pressed ? 0.79 : 1)
            colony(p, size*sqrt(growth), patch.pigment, patch.seed)
            var scatter = Scatter(patch.seed+78)
            let sign = scatter.sample() < 0.5 ? 1.0 : -1.0
            let count = Int(scatter.sample(0.7,3.9))
            for j in 0..<count {
                let gap = scatter.sample(3.6,6.2) + Double(j)*2.45
                let along = patch.location + sign*gap*s/(4*rim.quarter)
                let center = rim.surface(along, scatter.sample(-2,2)*s)
                let delay = gap*0.06
                let age = max(0, (growth-delay)/(1-delay))
                let hue = scatter.sample() < 0.79 ? patch.pigment : 2
                colony(center, size*scatter.sample(0.32,0.79)*sqrt(age), hue, patch.seed+j+12)
            }
        }
    }
}
