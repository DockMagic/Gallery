import Foundation
import simd

struct DieBody {
    var p: Point
    var yaw: Double
    var v = Point.zero
    var spin = 0.0
    var z = 0.0
    var rise = 0.0
    var tilt = Point.zero
}
typealias Frame = [DieBody]

enum Table {
    static let width = 512.0, height = 262.0, fps = 30.0
    static func radius(_ count: Int) -> Double {
        switch count {
        case 0...4: return 51
        case 5...8: return 46
        case 9...10: return 41
        default: return 36
        }
    }

    static func arrange(_ dice: inout [Die]) {
        let n = dice.count
        guard n > 0 else { return }
        let rows = n <= 4 ? 1 : n <= 10 ? 2 : 3
        let stride = min(125.0, (width-22) / ceil(Double(n)/Double(rows)))
        var index = 0
        for row in 0..<rows {
            let columns = (n-index+rows-row-1)/(rows-row)
            for col in 0..<columns {
                let x = width/2 + (Double(col)-Double(columns-1)/2) * stride
                let spacing = rows == 3 ? 80.0 : 116.0
                var y = height/2 + (Double(row)-Double(rows-1)/2) * spacing
                if rows == 1 && n > 1 { y += [20.0,-34,30,-18][col] }
                if rows == 2 { y += col.isMultiple(of: 2) ? 5 : -5 }
                dice[index].point = Point(x,y)
                dice[index].yaw = [-0.24,0.19,-0.16,0.28][index%4]
                index += 1
            }
        }
    }

    static func wall(_ b: inout DieBody, _ r: Double) {
        for axis in 0...1 {
            let maximum = (axis == 0 ? width : height)-r
            let before = b.p[axis]
            b.p[axis] = max(r,min(maximum,before))
            if (b.p[axis]-before)*b.v[axis] < 0 {
                b.spin += min(4,max(-4,b.v[1-axis]*0.005))
                b.v[axis] *= -0.64
                b.v[1-axis] *= 0.90
            }
        }
    }

    static func contact(_ a: inout DieBody, _ b: inout DieBody, _ ma: Double, _ mb: Double, _ diameter: Double) {
        let delta = b.p-a.p
        let dist2 = simd_length_squared(delta)
        guard dist2 < diameter*diameter, ma+mb > 0 else { return }
        let dist = sqrt(dist2)
        let normal = dist > 0.0001 ? delta/dist : Point(1,0)
        let correction = normal*((diameter-dist)/(ma+mb))
        a.p -= ma*correction
        b.p += mb*correction
        let approach = simd_dot(a.v-b.v, normal)
        if approach > 0 {
            let tangent = Point(-normal.y,normal.x)
            let slip = simd_dot(a.v-b.v,tangent)
            let impulse = (1.67*approach*normal + 0.13*slip*tangent)/(ma+mb)
            a.v -= ma*impulse
            b.v += mb*impulse
            a.spin -= ma*slip*0.006
            b.spin += mb*slip*0.006
        }
    }

    static func throwDice(_ dice: [Die], _ flick: Point) -> [Frame] {
        let r = radius(dice.count)
        let inverse = dice.map { $0.held ? 0 : 1.0/(0.85+Double($0.sides)*0.015) }
        let speed = simd_length(flick)
        let initial = speed > 1 ? flick/speed * min(2100,max(720,speed)) : Point(Double.random(in: 980...1480) * (Bool.random() ? 1 : -1), Double.random(in: -640...640))
        var bodies = dice.map { d in
            var b = DieBody(p:d.point, yaw:d.yaw)
            if !d.held {
                b.v = initial * Double.random(in: 0.73...1.14) + Point(Double.random(in:-300...300),Double.random(in:-540...540))
                b.rise = Double.random(in:190...295)
                b.spin = Double.random(in:5...11) * (Bool.random() ? 1 : -1)
            }
            return b
        }
        let dt = 1/(fps*4)
        var frames = [bodies]
        for tick in 1...192 {
            for i in bodies.indices where !dice[i].held {
                var b = bodies[i]
                b.p += b.v*dt
                b.z += b.rise*dt
                b.rise -= 1580*dt
                if b.z <= 0 {
                    b.z = 0
                    b.rise = b.rise < -48 ? -b.rise*0.41 : 0
                    if b.rise > 0 { b.v *= 0.92 }
                }
                b.yaw += b.spin*dt
                b.tilt += Point(-b.v.y,b.v.x)*(dt/r)
                b.v *= max(0,1-dt*(1.86+180/max(0.01,simd_length(b.v))))
                b.spin *= max(0,1-dt*(2.4 + 1.8/max(0.01,abs(b.spin))))
                bodies[i] = b
            }
            for _ in 0..<(dice.count > 8 ? 6 : 3) {
                for i in bodies.indices {
                    var a = bodies[i]
                    for j in (i+1)..<bodies.count {
                        contact(&a,&bodies[j],inverse[i],inverse[j],2*r)
                    }
                    bodies[i] = a
                }
                for i in bodies.indices where !dice[i].held { wall(&bodies[i],r) }
            }
            if tick%4 == 0 {
                frames.append(bodies)
                if tick >= 108 && bodies.allSatisfy({ simd_length($0.v)<7 && abs($0.spin)<0.1 }) { break }
            }
        }
        // Rock onto the nearest flat orientation as the last momentum drains away.
        let end = frames.count-1
        for i in dice.indices where !dice[i].held {
            let final = frames[end][i].tilt
            let correction = Point(remainder(final.x,2*Double.pi),remainder(final.y,2*Double.pi))
            for k in 1...end {
                let t = max(0,1-Double(end-k)/12)
                frames[k][i].tilt -= correction*(t*t*(3-2*t))
            }
            frames[end][i].yaw = remainder(frames[end][i].yaw, 2*Double.pi)
        }
        return frames
    }
}
