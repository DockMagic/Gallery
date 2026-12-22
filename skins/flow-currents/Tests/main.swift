import Foundation

let night = CurrentPalette(hour: 0)
let noon = CurrentPalette(hour: 12)
expectEqual(night.light, 0)
expectEqual(noon.light, 1)
expectEqual(CurrentPalette(hour: 7).light, 0.5)
expectEqual(CurrentPalette(hour: 19).light, 0.5)
expectEqual(night.light, CurrentPalette(hour: 24).light)
expect(noon.strands[3].red > night.strands[3].red && night.strands[3].blue > noon.strands[3].blue, "warm day and cool night")
var largestStep = 0.0
for minute in 1...1440 {
    let a = CurrentPalette.daylight(hour: Double(minute - 1) / 60)
    let b = CurrentPalette.daylight(hour: Double(minute) / 60)
    largestStep = max(largestStep, abs(a - b))
}
expect(largestStep < 0.007, "gradual change each minute")

let a = CGRect(x: 10, y: 4, width: 42, height: 42)
let b = a.offsetBy(dx: 50, dy: 0)
let entry = Wake(start: 10)
expectEqual(entry.eddies(target: a, at: 10.25, still: false)[0].strength, 0.5)
let full = entry.eddies(target: a, at: 10.5, still: false)
expectEqual(full[0].strength, 1)
let exitWake = Wake(start: 10.5, remnants: full)
let fading = exitWake.eddies(target: nil, at: 10.96, still: false)
expect(abs(fading[0].strength - 0.5) < 0.001, "soft release")
expect(exitWake.eddies(target: nil, at: 11.43, still: false).isEmpty, "settled")
let moved = exitWake.eddies(target: b, at: 10.75, still: false)
expect(moved.count == 2 && moved[0].strength < 1 && moved[1].strength == 0.5, "crossfade")
expectEqual(exitWake.eddies(target: b, at: 10.51, still: true).count, 1)
expectEqual(exitWake.eddies(target: b, at: 10.51, still: true)[0].strength, 1)
let near = CGPoint(x: a.midX + 10, y: a.midY)
let far = CGPoint(x: 200, y: 20)
expect(full[0].bend(near).y > near.y + 5, "local clockwise deflection")
expectEqual(full[0].bend(far), far)

for edge in 0..<3 {
    let side = edge != 0
    for length in [105.0, 210, 425, 880, 1800] {
        for depth in [32.0, 50, 72] {
            func rect(_ s: Double, _ u: Double, _ w: Double, _ h: Double) -> CGRect {
                side ? CGRect(x: u, y: s, width: h, height: w) : CGRect(x: s, y: u, width: w, height: h)
            }
            let pin = side ? rect(0, 3, 14, 14) : nil
            let controls = [rect(length-40, 4, 1, depth-8), rect(length-28, 1, 13, 13),
                            rect(length-28, depth-14, 13, 13)]
            let flow = Stream(size: rect(0, 0, length, depth).size, side: side, right: edge == 2, pin: pin, controls: controls)
            expect(!controls.contains { $0.intersects(flow.orbitBounds) } && pin?.intersects(flow.orbitBounds) != true, "clear controls")
            expect((200...420).contains(flow.count), "bounded density")
            expectEqual(flow.bounds, rect(0, 0, length, depth))
            expectEqual(flow.span, length)
            expect(controls.allSatisfy { flow.bounds.contains($0) }, "currents continue below every control")
            for end in [0.0, length] {
                let p = flow.position(of: Trail.field[0], at: end, time: 12, eddies: [])
                expectEqual(side ? p.y : p.x, end)
            }
            expect(side ? flow.fadeDistance > 0 && flow.fadeDistance < length / 2 : flow.fadeDistance == 0, "fade only at side Dock ends")
            let lower = side ? flow.orbitBounds.minY : flow.orbitBounds.minX
            let upper = side ? flow.orbitBounds.maxY : flow.orbitBounds.maxX
            let w = min(upper - lower - 4, side ? depth - 6 : depth * 3.6)
            for start in [lower + 2, upper - 2 - w] {
                let tile = rect(start, 3, w, depth-6)
                let orbit = Orbit(frame: tile, bounds: flow.orbitBounds)
                var fitted = true
                var area = CGRect.null
                for j in -50...350 {
                    let p = orbit.point(turn: Double(j) / 350, scale: 1)
                    fitted = fitted && flow.orbitBounds.insetBy(dx: 0.75, dy: 0.75).contains(p)
                    area = area.union(CGRect(origin: p, size: .zero))
                }
                expect(fitted && area.width >= tile.width * 0.96 && area.height >= tile.height * 0.96, "whole orbit at either end")
                let vortex = [Eddy(frame: tile, strength: 1)]
                var stable = true
                for trail in Trail.field.prefix(flow.count) {
                    let tail = flow.lengthScale * trail.extent
                    let head = trail.head(in: flow, length: tail, time: 35)
                    let advance = trail.head(in: flow, length: tail, time: 35.1) - head
                    let speed = advance < 0 ? advance + flow.span + tail : advance
                    stable = stable && speed >= 0.49 && speed <= 1.11
                    let p = flow.position(of: trail, at: head, time: 35, eddies: vortex)
                    let cross = side ? p.x : p.y
                    stable = stable && cross > 0.7 && cross < depth - 0.7
                    for end in [-1.0, flow.span + 1] {
                        let q = flow.position(of: trail, at: end, time: 35, eddies: vortex)
                        stable = stable && !flow.bounds.contains(q)
                    }
                }
                expect(stable, "speed, screen margins and invisible wraps")
            }
        }
    }
}
