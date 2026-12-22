import DockMagicKit
import SwiftUI

struct GlowPegsSkin: DockSkin {
    let id = "glow-pegs"
    let name = "Glow Pegs"
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .white.opacity(0.09),
                   selected: .cyan.opacity(0.09), text: .white, secondaryText: .white.opacity(0.86),
                   separator: .white.opacity(0.38))
    }
    func background(_ c: SkinContext) -> some View { Board(c: c) }
}

enum Pegs {
    struct Picture {
        let kind: Int
        let points: [CGPoint]
        let diameter: Double
        let area: CGRect
    }

    // Coordinates are measured in peg spacings. Keep the lobes and star points open.
    static let heart: [(Double,Double)] = [
        (-1,-2),(1,-2),(-2,-1),(0,-1),(2,-1),(-2,0),(2,0),(-1,1),(1,1),(0,2)
    ]
    static let star: [(Double,Double)] = [
        (0,-2.1),(-0.65,-1),(0.65,-1),(-2.1,-0.65),(2.1,-0.65),
        (-1.15,0.35),(1.15,0.35),(-1.45,1.9),(0,1.05),(1.45,1.9)
    ]
    static func picture(_ kind: Int, in slot: CGRect, bottom: Bool) -> Picture? {
        let pattern: [(Double,Double)]
        if kind == 2 {
            let arrow: [(Double,Double)] = [
                (0,-3),(-0.46,-2.05),(0.46,-2.05),(-0.85,-1.1),(0.85,-1.1),
                (0,-0.55),(0,0.55),(0,1.65),(0,2.75)
            ]
            pattern = bottom ? arrow : arrow.map { (-$0.1,$0.0) }
        } else {
            pattern = kind == 0 ? heart : star
        }
        let w = 2 * pattern.map { abs($0.0) }.max()! + 0.70
        let h = 2 * pattern.map { abs($0.1) }.max()! + 0.70
        let pitch = min(5.5,(slot.width-1)/w,(slot.height-1)/h)
        guard pitch >= 3.5 else { return nil }
        let points = pattern.map { CGPoint(x:slot.midX+$0.0*pitch,y:slot.midY+$0.1*pitch) }
        return Picture(kind:kind,points:points,diameter:0.70*pitch,area:slot)
    }

    static func pictures(size: CGSize, bottom: Bool, tiles: [CGRect], controls: [CGRect],
                         pin: CGRect?, add: CGRect?, settings: CGRect?) -> [Picture] {
        let bounds = CGRect(origin:.zero,size:size)
        let ordered = tiles.sorted { bottom ? $0.minX<$1.minX : $0.minY<$1.minY }
        var result = [Picture]()
        func place(_ kind: Int, _ slot: CGRect, upright: Bool = false) {
            guard slot.size.width > 0, slot.size.height > 0, bounds.contains(slot),
                  !controls.contains(where: { $0.intersects(slot) }),
                  !tiles.contains(where: { $0.intersects(slot) }),
                  let pic = picture(kind,in:slot,bottom:upright || bottom) else { return }
            result.append(pic)
        }
        if bottom, let a = add, let b = settings {
            let start = max(a.maxX,b.maxX)+1
            let width = size.width-start-2
            for (kind,button) in [a,b].enumerated() {
                let height = min(button.height,size.height*0.36)
                place(kind,CGRect(x:start,y:button.midY-height/2,width:width,height:height))
            }
        } else if let pin, let first = ordered.first {
            let height = first.minY-4
            place(0,CGRect(x:6,y:3,width:pin.minX-8,height:height))
            place(1,CGRect(x:pin.maxX+2,y:3,width:size.width-pin.maxX-8,height:height))
        }
        if !bottom, let a = add, let b = settings {
            let start = (controls.filter { $0.maxY <= min(a.minY,b.minY) }.map(\.maxY).max() ?? min(a.minY,b.minY)) + 1
            let height = size.height-start-4
            let left = min(a.minX,b.minX)
            let right = max(a.maxX,b.maxX)
            for slot in [CGRect(x:3,y:start,width:left-4,height:height),
                         CGRect(x:right+1,y:start,width:size.width-right-4,height:height)] {
                place(2,slot,upright:true)
            }
        }
        for (i,pair) in zip(ordered,ordered.dropFirst()).enumerated() {
            let (a,b) = pair
            let slot = bottom
                ? CGRect(x:a.maxX,y:0,width:b.minX-a.maxX,height:size.height)
                : CGRect(x:0,y:a.maxY,width:size.width,height:b.minY-a.maxY)
            let kind = [0,1,2][i%3]
            let count = result.count
            place(kind,slot)
            if kind != 2 && result.count == count && i.isMultiple(of:2) { place(2,slot) }
        }
        return result
    }
    static let lights = [Color(red:1, green:0.13, blue:0.38),
                         Color(red:1, green:0.68, blue:0.04),
                         Color(red:0.06, green:0.95, blue:0.88),
                         Color(red:0.63, green:0.34, blue:1)]
    static func level(_ t: Double, _ index: Int, _ row: Int) -> Double {
        let phase = t * 0.70 - Double(index)*2.1 - Double(row)*0.48
        return 0.87 + 0.13*cos(phase)
    }
    static func ring(_ r: CGRect) -> [CGPoint] {
        // Walk the straight runs and quarter circles at equal intervals.
        let a = r.width/2, b = r.height/2
        let radius = min(a,b)*0.78
        let x = a-radius, y = b-radius
        let arc = radius * .pi/2
        let half = 2*(x+y+arc)
        let count = max(8,Int((2*half/6.3).rounded()))
        return (0..<count).map { i in
            let d = Double(i)*2*half/Double(count)
            let s = d.truncatingRemainder(dividingBy:half)
            let sign: Double = d < half ? 1 : -1
            let p: CGPoint
            if s < 2*x { p = CGPoint(x:s-x,y:-b) }
            else if s < 2*x+arc {
                let u = (s-2*x)/radius
                p = CGPoint(x:x+radius*sin(u), y:-y-radius*cos(u))
            } else if s < 2*x+arc+2*y {
                p = CGPoint(x:a,y:s-2*x-arc-y)
            } else {
                let u = (s-2*x-arc-2*y)/radius
                p = CGPoint(x:x+radius*cos(u),y:y+radius*sin(u))
            }
            return CGPoint(x:r.midX+sign*p.x,y:r.midY+sign*p.y)
        }
    }
    static func brightness(_ age: Double, _ i: Int, _ count: Int, _ leaving: Bool) -> Double {
        if leaving { return max(0,1-age/0.65) }
        return min(1,max(0,(age-Double(i)*min(0.03,1.65/Double(count)))*12))
    }
}

private struct Board: View {
    let c: SkinContext
    @State private var since = Date.distantPast
    @State private var previous: CGRect?
    @State private var previousAge = 0.0
    @State private var left = Date.distantPast
    @Environment(\.accessibilityReduceMotion) var reduced
    var focus: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }
    var body: some View {
        let pictures = Pegs.pictures(size:c.size,bottom:c.edge == .bottom,tiles:c.tiles,
            controls:[c.separator,c.pinButton,c.addButton,c.settingsButton].compactMap { $0 },
            pin:c.pinButton,add:c.addButton,settings:c.settingsButton)
        ZStack {
            Canvas { g,size in
                let bounds = CGRect(origin:.zero,size:size)
                g.fill(Path(bounds),with:.linearGradient(Gradient(colors:[Color(white:0.135),Color(white:0.055)]),startPoint:.zero,endPoint:CGPoint(x:0,y:size.height)))
                var holes = Path()
                for i in 0..<Int(size.width/5) {
                    for j in 0..<Int(size.height/5) {
                        let x = size.width/2 + (Double(i)-Double(Int(size.width/5)-1)/2)*5
                        let y = size.height/2 + (Double(j)-Double(Int(size.height/5)-1)/2)*5
                        holes.addEllipse(in:CGRect(x:x-1.15,y:y-1.15,width:2.3,height:2.3))
                    }
                }
                g.fill(holes.offsetBy(dx:0,dy:0.65),with:.color(.white.opacity(0.17)))
                g.fill(holes,with:.color(.black.opacity(0.95)))
                for r in c.occupied {
                    g.fill(Path(roundedRect:r,cornerRadius:min(r.width,r.height)*0.21),with:.color(.black.opacity(0.51)))
                }
            }
            DMAnimation(c,fps: 10) { t in
                Canvas { g,size in

                    let now = Date()
                    func bulb(_ p: CGPoint,_ d: Double,_ color: Color,_ power: Double) {
                        let r = d/2
                        let box = CGRect(x:p.x-r,y:p.y-r,width:d,height:d)
                        var layer = g
                        layer.opacity = power
                        layer.fill(Path(ellipseIn:box.insetBy(dx:-d,dy:-d)),with:.radialGradient(Gradient(colors:[color.opacity(0.78),color.opacity(0)]),center:p,startRadius:0,endRadius:1.5*d))
                        layer.fill(Path(ellipseIn:box),with:.color(color))
                        layer.fill(Path(ellipseIn:CGRect(x:p.x-r*0.56,y:p.y-r*0.68,width:r,height:r)),with:.color(.white.opacity(0.73)))
                    }
                    func halo(_ tile: CGRect, _ age: Double, _ fading: Bool) {
                        let bounds = CGRect(origin:.zero,size:size).insetBy(dx:2.5,dy:2.5)
                        let inset: CGFloat = c.tiles.contains(tile) ? -0.45 : 1.4
                        let frame = tile.insetBy(dx:inset,dy:inset).intersection(bounds)
                        guard min(frame.width,frame.height)>4 else { return }
                        let dots = Pegs.ring(frame)
                        for (i,p) in dots.enumerated() {
                            let k = Pegs.brightness(fading ? previousAge : age,i,dots.count,false)
                            let fade = fading ? Pegs.brightness(age,i,dots.count,true) : 1
                            let color = Pegs.lights[[2,3,0,1][i*4/dots.count]]
                            bulb(p,4.1*(0.70+0.28*k),color,(0.22+k*0.78)*fade)
                        }
                    }
                    let elapsed = now.timeIntervalSince(left)
                    if let old = previous, elapsed < 0.65, !reduced {
                        halo(old,elapsed,true)
                    }
                    if let active = focus { halo(active,reduced ? 100 : now.timeIntervalSince(since),false) }
                    for (i,pic) in pictures.enumerated() {
                        let zone = pic.area.insetBy(dx:-2,dy:-2)
                        if let active = focus, zone.intersects(active) { continue }
                        let restore = !reduced && previous.map { zone.intersects($0) } == true
                            ? min(1,elapsed/0.65) : 1
                        let original = g
                        g.clip(to:Path(pic.area))
                        for (j,p) in pic.points.enumerated() {
                            let power = reduced ? 1 : Pegs.level(t,i,j)
                            bulb(p,pic.diameter,Pegs.lights[pic.kind],restore*power)
                        }
                        g = original
                    }
                }
            }
        }
        .onChange(of:focus) { old, new in
            if let old { previous = old; left = Date(); previousAge = left.timeIntervalSince(since) }
            since = Date()
        }
    }
}
