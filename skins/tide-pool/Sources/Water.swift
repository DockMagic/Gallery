import SwiftUI

extension PoolLayout {
    // Shared vertices keep adjoining arcs of refracted light together as they drift.
    func sunlight(_ g: inout GraphicsContext, time: Double) {
        guard depth > 0, length > 0 else { return }
        let unit = min(27, max(10, depth*0.245))
        let phase = time * 0.49
        let cols = Int(length/unit) + 6
        let rows = Int(depth/unit) + 4
        var nodes = [CGPoint]()
        nodes.reserveCapacity(rows * cols)
        for row in 0..<rows {
            for col in 0..<cols {
                let x = Double(col-2), y = Double(row-1)
                let wave = sin(1.37*x + y*1.8 + phase)
                let u = x + 0.29*wave + 0.19*cos(y*4.3 - x*0.64 - phase*0.63)
                let zig = (row+col).isMultiple(of: 2) ? 0.19 : -0.19
                let v = y + zig + 0.20*cos(1.52*x - y*1.64 - phase) + 0.16*sin(x*3.1+y+phase*0.86)
                nodes.append(CGPoint(x: u*unit, y: v*unit))
            }
        }
        var net = Path(), shine = Path()
        for row in 0..<(rows-1) {
            for col in 0..<(cols-1) {
                let i = row*cols+col
                let a = nodes[i]
                for axis in 0...1 {
                    if axis == 1 && !(row+col).isMultiple(of: 2) { continue }
                    let b = nodes[i + (axis == 0 ? 1 : cols)]
                    let k = sin(Double(i % 97)*3.79 + Double(axis)*2.2 + phase*1.2)
                    let m = CGPoint(x: (a.x+b.x)*0.5 + (a.y-b.y)*k*0.29,
                                    y: (a.y+b.y)*0.5 + (b.x-a.x)*k*0.29)
                    net.move(to: a)
                    net.addQuadCurve(to: b, control: m)
                    if k > 0.18 {
                        let offset = (k-0.18) * unit * 0.15
                        shine.move(to: a)
                        shine.addQuadCurve(to: b, control: m)
                        shine.addQuadCurve(to: a, control: m.shift(offset*0.55, offset))
                    }
                }
            }
        }
        let colors = [0.0, 0.0, 0.26, 0.19, 0.17, 0.185, 0.18, 0.19, 0.26, 0.0, 0.0]
        let light = Gradient(colors: colors.map { sea(0x29858a, $0) })
        g.stroke(net, with: .color(sea(0x34a8a3, 0.07)), lineWidth: unit*0.18)
        let sun = GraphicsContext.Shading.linearGradient(light, startPoint: .zero, endPoint: CGPoint(x: 0, y: depth))
        g.stroke(net, with: sun, lineWidth: unit*0.047)
        g.fill(shine, with: sun)
    }

    func ripples(_ g: inout GraphicsContext, time: Double, event: Disturbance, still: Bool) {
        if !still, let i = event.tile, tiles.indices.contains(i) {
            let r = tiles[i]
            for n in 0...1 {
                guard let wave = event.wave(n, at: time) else { continue }
                let s = wave.radius * depth
                let ring = Path(ellipseIn: CGRect(x: r.midX-s, y: r.midY-s, width: 2*s, height: 2*s))
                g.stroke(ring, with: .color(sea(0x002336, wave.alpha*0.56)), lineWidth: 5.5)
                g.stroke(ring, with: .color(sea(0x4ba9b1, wave.alpha*0.38)), lineWidth: 1.85)
            }
        }
    }

    func response(_ g: inout GraphicsContext, time: Double, event: Disturbance, still: Bool) {
        if let i = hover {
            let r = tiles[i]
            let box = Path(roundedRect: r.insetBy(dx: -0.55, dy: -0.55),
                           cornerRadius: min(11, 0.20*min(r.width,r.height)), style: .continuous)
            g.stroke(box, with: .color(sea(0x001e2d, 0.50)), lineWidth: 3.0)
            g.stroke(box, with: .color(sea(pressed ? 0xffffff : 0x8affee, 0.96)), lineWidth: pressed ? 2.2 : 1.55)
        }
        // Let the animals straddle the rim and the gap, leaving the entire
        // content region clear even at maximum tentacle extension.
        var rim = g
        var interior = Path()
        for tile in tiles {
            interior.addRect(tile.insetBy(dx: 3, dy: 3))
        }
        rim.clip(to: interior, options: .inverse)
        for (i, animal) in life.enumerated() {
            let settled = still || event.opening != nearest
            let open = settled ? (i == nearest ? 1.0 : 0.0) : event.bloom(i, at: time)
            animal.draw(&rim, open: open)
        }
    }
}
