import SwiftUI

struct Sweep {
    // One revolution is one trip around the perimeter. Equal increments travel
    // equal distances even across the flats of a five-square plate.
    static func turn(_ elapsed: Double) -> Double {
        min(1, max(0, elapsed / 1.6))
    }

    static func shiver(_ elapsed: Double) -> Double {
        let t = min(1, max(0,(elapsed - 0.9) / 0.7))
        return (12.0/360) * sin(t*5*Double.pi) * (1-t)
    }

    static func secondTurn(_ elapsed: Double) -> Double {
        // The second reflection stops travelling at 0.9 s. Its remaining
        // displacement alternates about a fixed position on the cuts.
        0.5 + turn(min(elapsed, 0.9)) + shiver(elapsed)
    }

    static func strike(_ elapsed: Double) -> Double {
        0.25 * min(1, max(0,elapsed/0.4))
    }

    static func drift(_ t: Double) -> Double {
        -30 * cos(t * .pi / 12)
    }
}

struct Orbit {
    let plate: Turning
    let r, halfX, halfY, quarter, length: Double

    init(_ p: Turning) {
        plate = p
        r = p.radius + p.width*0.5
        halfX = p.face.width*0.5 - p.radius
        halfY = p.face.height*0.5 - p.radius
        quarter = halfX + halfY + r*Double.pi*0.5
        length = quarter*4
    }

    func point(_ distance: Double, _ offset: Double) -> CGPoint {
        var s = distance.truncatingRemainder(dividingBy:length)
        if s < 0 { s += length }
        let right = s <= 2*quarter
        if !right { s = length-s }
        let top = s <= quarter
        if !top { s = 2*quarter-s }
        let radius = plate.radius + offset
        let x, y: Double
        if s <= halfX {
            x = s
            y = halfY + radius
        } else if s >= quarter - halfY {
            x = halfX + radius
            y = quarter-s
        } else {
            let angle = (s-halfX)/r
            x = halfX + radius*sin(angle)
            y = halfY + radius*cos(angle)
        }
        return CGPoint(x:plate.face.midX + (right ? x : -x),
                       y:plate.face.midY + (top ? -y : y))
    }

    // A fan is narrow at the satin shoulder and opens out towards the blank.
    // Its leading and trailing rays cross both cuts at an oblique angle.
    func fan(_ center: Double, _ span: Double, _ width: Double) -> Path {
        var path = Path()
        let n = max(3, Int(ceil(span/2)))
        for i in 0...n {
            let p = Double(i)/Double(n) - 0.5
            let pos = point(center + span*p, width)
            if i == 0 { path.move(to:pos) } else { path.addLine(to:pos) }
        }
        for i in (0...n).reversed() {
            let p = Double(i)/Double(n) - 0.5
            path.addLine(to:point(center + span*p*0.53 - width*0.76, 0))
        }
        path.closeSubpath()
        return path
    }

    func reflection(_ g: inout GraphicsContext, elapsed: Double, impact: Double?, down: Bool) {
        let pos = Sweep.turn(elapsed)*length
        let echo = length * Sweep.secondTurn(elapsed)
        let width = plate.width + 1.9
        let span = min(length * 0.34, plate.control ? 28 : 140)
        let amber = Color(red:0.29, green:0.126, blue:0.019)
        let gold = Color(red:1, green:0.833, blue:0.32)
        let flame = Color(red:1, green:0.96, blue:0.70)
        var ring = plate.contour(width)
        ring.addPath(plate.contour(0))
        g.clip(to:ring, style:FillStyle(eoFill:true))
        g.fill(ring, with:.color((down ? amber : gold).opacity(down ? 0.68 : 0.28)), style:FillStyle(eoFill:true))

        func beam(_ center: Double, _ scale: Double, _ power: Double) {
            let spread = span*scale
            for i in 0..<8 {
                let t = Double(i)/8
                let shade = fan(center-spread*0.36, spread*(1-t*0.7), width)
                g.fill(shade, with:.color(amber.opacity(0.16*power)))
            }
            for i in 0..<10 {
                let t = Double(i)/10
                let ray = fan(center+spread*0.085*t, spread*(1 - t*0.86), width)
                g.fill(ray, with:.color((i < 6 ? gold : flame).opacity(0.155*power)))
            }
        }

        let strength = 0.83 - 0.48 * min(1,max(0,(elapsed-1.18)/0.42))
        beam(echo,0.79,strength)
        beam(pos,1,1)
        if let hit = impact {
            let arc = length*(0.125+Sweep.strike(hit))
            beam(arc,0.82,1.2*min(1,max(0,(0.4-hit)/0.075)))
        }
    }
}

extension Blank {
    var faces: Path {
        var mask = Path()
        for p in plates + seats { mask.addPath(p.contour(0.15)) }
        return mask
    }

    func glints(_ g: inout GraphicsContext, time: Double) {
        g.clip(to:faces, options:.inverse)
        let light = Color(red:1, green:0.91, blue:0.57)
        for i in 0...Int(length/185) {
            let phase = Double(i)*9.7
            let pos = 66 + 185*Double(i) + 23*sin(phase) + Sweep.drift(time + phase)
            let b = (i%2 == 0 ? 0.2 : 0.8)*breadth
            let center = side ? CGPoint(x:b,y:pos) : CGPoint(x:pos,y:b)
            let r = 34 + 10*cos(phase)
            let area = CGRect(x:center.x-r,y:center.y-r,width:r*2,height:r*2)
            let sheen = Gradient(colors:[light.opacity(0.45),light.opacity(0.13),light.opacity(0)])
            g.fill(Path(area),with:.radialGradient(sheen,center:center,startRadius:0,endRadius:r))
        }
    }
}
