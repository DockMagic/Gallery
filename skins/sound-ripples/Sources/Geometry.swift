import DockMagicKit
import SwiftUI

struct Channel: Equatable {
    let rect: CGRect
    let alongX: Bool
    // Tiles on the low and high sides of the channel's short axis.
    let low, high: Int?
    var length: Double { alongX ? rect.width : rect.height }
    var breadth: Double { alongX ? rect.height : rect.width }

    func point(_ u: Double, _ v: Double) -> CGPoint {
        CGPoint(x: rect.minX + (alongX ? u : v), y: rect.minY + (alongX ? v : u))
    }
}

struct LayoutMap: Equatable {
    var tiles: [CGRect]
    var channels = [Channel]()
    var figures = [Field]()
    let bottom: Bool

    init(_ c: SkinContext) {
        self.init(size: c.size, bottom: c.edge == .bottom, tiles: c.tiles, pin: c.pinButton,
                  separator: c.separator, add: c.addButton, gear: c.settingsButton)
    }

    init(size: CGSize, bottom: Bool, tiles: [CGRect], pin: CGRect?, separator: CGRect?,
         add: CGRect?, gear: CGRect?) {
        self.tiles = tiles
        self.bottom = bottom
        let span = bottom ? size.width : size.height
        let depth = bottom ? size.height : size.width
        func rect(_ a: Double, _ b: Double, _ x: Double, _ y: Double) -> CGRect {
            bottom ? CGRect(x: a, y: x, width: b-a, height: y-x)
                   : CGRect(x: x, y: a, width: y-x, height: b-a)
        }
        func start(_ r: CGRect) -> Double { bottom ? r.minX : r.minY }
        func end(_ r: CGRect) -> Double { bottom ? r.maxX : r.maxY }
        func near(_ r: CGRect) -> Double { bottom ? r.minY : r.minX }
        func far(_ r: CGRect) -> Double { bottom ? r.maxY : r.maxX }

        // Compute free space from the actual controls even on a one-tile Dock.
        let controls = [add, gear].compactMap { $0 }
        let stop = separator.map { start($0)-2 } ?? controls.map(start).min() ?? span
        let first = pin.map { end($0)+0.5 } ?? 0
        for (i, tile) in tiles.enumerated() {
            let a = start(tile), b = end(tile)
            channels.append(Channel(rect: rect(a, b, 0, near(tile)), alongX: bottom, low: nil, high: i))
            channels.append(Channel(rect: rect(a, b, far(tile), depth), alongX: bottom, low: i, high: nil))
            let before = i == 0 ? first : end(tiles[i-1])
            if a > before {
                channels.append(Channel(rect: rect(before, a, 1, depth-1), alongX: !bottom,
                                        low: i == 0 ? nil : i-1, high: i))
            }
            if i == tiles.count-1 && stop > b {
                channels.append(Channel(rect: rect(b, stop, 1, depth-1), alongX: !bottom, low: i, high: nil))
            }
        }
        if let pin {
            let head = CGRect(x: 0, y: 0, width: depth, height: pin.maxY)
            figures.append(Field(bounds: head, center: pin, isPin: true))
        }
        if let group = controls.reduce(nil as CGRect?, { $0?.union($1) ?? $1 }) {
            let from = separator.map(end) ?? tiles.last.map(end) ?? first
            figures.append(Field(bounds: rect(from + 0.6, span, 0, depth), center: group))
        }
        if tiles.isEmpty && stop-first > 14 {
            let n = max(1, Int(((stop-first)/depth).rounded()))
            let w = (stop-first) / Double(n)
            for j in 0..<n {
                let a = first + w * Double(j)
                figures.append(Field(bounds: rect(a+2, a+w-2, 2, depth-2), center: nil))
            }
        }
        channels.removeAll { $0.breadth < 1.5 || $0.length < 4 }
    }
}

func ease(_ x: Double) -> Double {
    let k = max(0, min(1, x))
    return k*k*(3-2*k)
}

struct Phase: Equatable {
    let mode: Int
    let mix, scatter, gather, ripple: Double
    let focus, previous: Int?

    static let duration = 1.1

    static func schedule(at time: Double) -> (moving: Bool, delay: Double) {
        let offset = max(0, time).truncatingRemainder(dividingBy: 30)
        return offset < 22 ? (false, 22-offset) : (true, 30-offset)
    }

    init(time: Double, age: Double, focus: Int?, previous: Int?) {
        let cycle = max(0, time).truncatingRemainder(dividingBy: 120)
        mode = Int(cycle / 30)
        mix = ease((cycle - Double(mode)*30 - 22) / 8)
        self.focus = focus
        let elapsed = max(0, age)
        ripple = ease(elapsed/0.95)
        self.previous = elapsed < Self.duration ? previous : nil
        scatter = elapsed >= Self.duration ? 0 : ease(elapsed/0.33) * (1 - ease((elapsed-0.33)/0.77))
        gather = elapsed >= Self.duration ? 1 : ease((elapsed-0.28)/0.82)
    }

    // Closed circular harmonics, aligned on both reflection axes.
    // A long narrow opening takes a pair of loops instead of a flattened star.
    static func node(_ mode: Int, _ t: Double, narrow: Bool) -> CGPoint {
        let x = sin(t), y = cos(t)
        if narrow {
            switch mode % 4 {
            case 0: return CGPoint(x: 2*x*abs(y), y: y)
            case 1: return CGPoint(x: x, y: y)
            case 2: return CGPoint(x: x*abs(3-4*x*x), y: y)
            default: return CGPoint(x: x*(0.4+1.45*y*y), y: y)
            }
        }
        switch mode % 4 {
        case 0:
            let r = 0.73 + 0.27*cos(4*t)
            return CGPoint(x: x*r, y: y*r)
        case 1:
            let r = 0.74 + 0.26*cos(6*t)
            return CGPoint(x: x*r, y: y*r)
        case 2:
            let r = abs(x*x-y*y)
            return CGPoint(x: x*r, y: y*r)
        default: return CGPoint(x: 2*x*abs(y), y: y*abs(4*y*y-3))
        }
    }

    func figure(_ t: Double, in r: CGRect, variant: Int = 0) -> CGPoint {
        let narrow = max(r.width,r.height) > 1.4*min(r.width,r.height)
        var p = Self.node(mode+variant,t,narrow: narrow)
        if mix > 0 {
            let q = Self.node(mode+variant+1,t,narrow: narrow)
            p.x += (q.x-p.x)*mix
            p.y += (q.y-p.y)*mix
        }
        if narrow && r.width > r.height { p = CGPoint(x:p.y,y:p.x) }
        return CGPoint(x: r.midX + p.x*r.width/2, y: r.midY + p.y*r.height/2)
    }
}

// A single standing-wave field occupies the whole end of the plate.
// Sample paired paths in the space between the control block and the rim.
struct Field: Equatable {
    let bounds: CGRect
    let center: CGRect?
    var isPin = false

    func node(_ t: Double, branch: Double, phase: Phase) -> (CGPoint, Double) {
        if isPin, let pin = center {
            let inset = 1.75
            let size = CGSize(width: min(pin.minX, bounds.maxX-pin.maxX)-2*inset, height: bounds.height-2*inset)
            let side = CGRect(origin: CGPoint(x:inset,y:inset),size:size)
            var p = phase.figure(t,in:side)
            if branch < 0 { p.x = bounds.maxX-p.x }
            return (p, inset)
        }
        let x = sin(t), y = cos(t)
        let cx = center?.midX ?? bounds.midX
        let cy = center?.midY ?? bounds.midY
        let a = max(0.01,x < 0 ? cx-bounds.minX : bounds.maxX-cx)
        let b = max(0.01,y < 0 ? cy-bounds.minY : bounds.maxY-cy)
        // Use the rectangular support function to keep even the fine
        // grains off button corners, including during interpolation.
        let dx = a*x, dy = b*y
        let outer = 1/pow(pow(x,8)+pow(y,8),0.125)
        let inner: Double
        if let c = center {
            inner = min(c.width*0.5/max(abs(dx),0.0001),c.height*0.5/max(abs(dy),0.0001))
        } else {
            inner = 0
        }
        let width = max(0,(outer-inner)*max(abs(dx),abs(dy)))
        let room = min(width/2,1.85)
        let spread = max(0,0.5-room/max(0.01,width))
        func wave(_ mode: Int) -> Double {
            switch mode % 4 {
            case 0: return branch*cos(4*t)
            case 1: return branch*abs(sin(2*t))*0.52 + cos(4*t)*0.48
            case 2: return branch*cos(6*t)
            default: return branch*cos(8*t)
            }
        }
        let v = wave(phase.mode)*(1-phase.mix)+wave(phase.mode+1)*phase.mix
        let radius = inner + (outer-inner)*(0.5 + spread*v)
        let p = CGPoint(x: cx+radius*dx, y: cy+radius*dy)
        let rim = min(p.x-bounds.minX, bounds.maxX-p.x, p.y-bounds.minY, bounds.maxY-p.y)
        var gap = room
        if let c = center { gap = max(abs(p.x-c.midX)-c.width/2, abs(p.y-c.midY)-c.height/2) }
        return (p, min(room, rim, gap))
    }
}

extension Phase {
    func response(at index: Int) -> Double {
        let strength = ease(ripple*3.0)
        if focus == index { return strength }
        if previous == index { return 1-strength }
        return 0
    }
}

extension Phase {
    func reliefNode(_ t: Double, branch: Double) -> CGPoint {
        func radius(_ k: Int) -> Double {
            switch k%4 {
            case 0: return 0.77 + branch*0.23*cos(4*t)
            case 1: return 0.73 + branch*0.27*cos(6*t)
            case 2: return 0.56 + branch*0.44*cos(2*t)
            default: return 0.67 + 0.21*cos(4*t) + 0.12*branch
            }
        }
        let r = radius(mode)*(1-mix) + radius(mode+1)*mix
        return CGPoint(x:sin(t)*r,y:cos(t)*r)
    }
}
