import SwiftUI

/// The channel ends before the resize handle. The bed continues all the way to the bank.
struct Channel: Equatable {
    let side: Bool
    let width, start, end: CGFloat
    var span: CGFloat { max(0, end - start) }
    var count: Int {
        guard span >= 34, width >= 22 else { return 0 }
        return min(5, max(2, Int(span / min(365, width * (side ? 2.77 : 4.4))) + 1),
                   max(1, Int(span / min(81, width * 1.08))))
    }
    var step: CGFloat { span / CGFloat(max(1,count)) }
    var length: CGFloat { min(162, width * (side ? 1.48 : 1.8), step * 0.77) }
    var pitch: CGFloat { min(step * 0.81, length * (side ? 1.04 : 1.24)) }
    func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
        side ? CGPoint(x: across, y: along) : CGPoint(x: along, y: across)
    }

    init(size: CGSize, side: Bool, controls: [CGRect]) {
        self.side = side
        width = side ? size.width : size.height
        let limit = side ? size.height : size.width
        var a = min(9,width * 0.12), b = limit - a
        for r in controls where !r.isEmpty {
            let lo = side ? r.minY : r.minX
            let hi = side ? r.maxY : r.maxX
            if hi < limit * 0.32 && side && r.midY < 0.55 * width {
                a = max(a,hi + 3)
            } else {
                b = min(b,lo - 3)
            }
        }
        start = a
        end = b
    }

    func destination(_ i: Int, time: Double, focus: CGFloat?) -> (position: CGFloat, heading: CGFloat) {
        let ph = Double(i) * 2.47
        let angle = time * (0.18 + 0.015 * cos(ph)) + ph
        let home = start + step * (CGFloat(i) + 0.5)
        let travel = max(0,step * 0.5 - length * 0.51)
        guard let target = focus else {
            return (home + travel * sin(angle), cos(angle) > 0 ? 1 : -1)
        }
        // Put one koi at the pointer and its neighbours in a fan, with room at the banks.
        let margin = length * 0.51
        let low = start + margin
        let high = end - margin
        let ideal = (target < start + span/2) ? (count-1)/2 : count/2
        let anchor = min(high-pitch*CGFloat(count-1), max(low,target-CGFloat(ideal)*pitch))
        let slot = anchor + pitch * CGFloat(i)
        let nudge = sin(time * 0.42 + ph) * length * 0.043
        let dir: CGFloat = abs(slot-target) < pitch * 0.24 ? (i % 2 == 0 ? 1 : -1) : (slot < target ? 1 : -1)
        return (slot + nudge, dir)
    }
}

struct Swimmer {
    var along, heading, wave: CGFloat
    var age: Double = 10
    var ring = CGPoint.zero
    var speed: CGFloat = 0
}

struct Pose {
    let origin: CGPoint
    let scale, angle, phase: CGFloat
    let ring: CGPoint
    let age: Double
    var nose: CGPoint {
        CGPoint(x: origin.x + 59 * scale * cos(angle), y: origin.y + 59 * scale * sin(angle))
    }
}

/// Kept by the view, advanced only by the host's animation clock.
final class School {
    private(set) var fish = [Swimmer]()
    private var channel: Channel?
    private var last: Double?

    func sample(_ water: Channel, time: Double, focus: CGFloat?, still: Bool) -> [Pose] {
        let dt = min(0.25,max(0,time - (last ?? time)))
        let reset = channel != water || still
        last = time
        channel = water
        if reset { fish.removeAll(keepingCapacity: true) }
        let previousPositions = fish.map { $0.along }
        var poses = [Pose]()
        for i in 0..<water.count {
            let goal = water.destination(i, time: time, focus: focus)
            let seed = CGFloat(i) * 2.17
            let lane: CGFloat = i % 2 == 0 ? 1 : -1
            if reset {
                fish.append(Swimmer(along: goal.position, heading: goal.heading > 0 ? 0 : .pi,
                                    wave: time * 2.1 + seed))
            }
            var f = fish[i]
            let distance = goal.position - f.along
            let ratio = distance / water.length
            let sign: CGFloat = abs(ratio) > 0.29 ? (distance > 0 ? 1 : -1) : goal.heading
            let turning = sign > 0 ? f.heading > 0 : f.heading < .pi
            if turning && (f.heading == 0 || f.heading == .pi) {
                f.age = 0
                f.ring = water.point(f.along,water.width * 0.5)
            }
            f.age += dt
            let turn = dt * 1.94
            f.heading = max(0,min(.pi, f.heading - sign * turn))
            // Coast into a turn before pushing off with the tail.
            let push = max(0, sign * cos(f.heading))
            let cap = focus == nil ? 0.86 : 1.21
            let desired = max(-cap,min(cap,ratio * 1.22)) * (0.09 + 0.91 * push)
            f.speed += (desired - f.speed) * (1 - exp(-dt * 5))
            // Brake before overtaking a neighbour that is still making its turn.
            let neighbour = f.speed > 0 ? i+1 : i-1
            if previousPositions.indices.contains(neighbour) {
                let gap = abs(previousPositions[neighbour] - f.along) / water.length
                let safeSpeed = max(0, (gap - 0.82) * 2)
                f.speed = max(-safeSpeed,min(safeSpeed,f.speed))
            }
            f.along += f.speed * water.length * dt
            f.wave += dt * (2.1 + 0.2 * sin(seed) + 2.25 * abs(f.speed))
            fish[i] = f

            let sway = sin(time * 0.51 + seed)
            let tilt = lane * ((water.side ? 0.32 : 0.19) + 0.085 * sway)
            let angle = (water.side ? CGFloat.pi / 2 : 0) + lane * f.heading + tilt
            let cross = water.width * (0.5 + 0.21 * lane + 0.085 * sin(time * 0.37 + seed))
            let length = min(water.width * (water.side ? 1.29 : 1.49), water.length) * [0.94,1.0,0.91,1.0,0.93][i]
            poses.append(Self.fit(water, along: f.along, across: cross,
                                  length: length, angle: angle, state: f))
        }
        return poses
    }

    // Project the envelope of the head, fins and flexing tail onto BOTH screen axes.
    // At the midpoint of a turn the koi descends just enough to clear the banks.
    static let hull: [(CGFloat,CGFloat)] = [(-62,30),(-32,20),(-15,22),(6,31),(26,31),(49,15),(62,6)]
    static func fit(_ w: Channel, along: CGFloat, across: CGFloat, length: CGFloat,
                    angle: CGFloat, state: Swimmer) -> Pose {
        let s = sin(angle), c = cos(angle)
        var x0: CGFloat = 0, y0: CGFloat = 0, x1: CGFloat = 0, y1: CGFloat = 0
        for (x,y) in hull {
            x0 = min(x0,x*c-y*abs(s))
            x1 = max(x1,x*c+y*abs(s))
            y0 = min(y0,x*s-y*abs(c))
            y1 = max(y1,x*s+y*abs(c))
        }
        let left = w.side ? 3 : w.start, top = w.side ? w.start : 3
        let right = w.side ? w.width-3 : w.end, bottom = w.side ? w.end : w.width-3
        let k = min(length / 124,(right-left)/(x1-x0),(bottom-top)/(y1-y0))
        let at = w.point(along,across)
        let center = CGPoint(x: max(left-x0*k,min(right-x1*k,at.x)),
                             y: max(top-y0*k,min(bottom-y1*k,at.y)))
        return Pose(origin: center, scale: k, angle: angle, phase: state.wave,
                    ring: state.ring, age: state.age)
    }
}
