import DockMagicKit
import SwiftUI

struct FacetFieldSkin: DockSkin {
    let id = "facet-field"
    let name = "Facet Field"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear,
                   selected: Color.cyan.opacity(0.08), text: .white,
                   secondaryText: Color(red: 0.84, green: 0.96, blue: 1),
                   separator: Color.white.opacity(0.58))
    }
    func background(_ c: SkinContext) -> some View { Field(c: c) }
}

enum Cut {
    static func corners(_ r: CGRect, _ d: CGFloat) -> [CGPoint] {
        let (l,t,h,b) = (r.minX,r.minY,r.maxX,r.maxY)
        return [.init(x:l+d,y:t), .init(x:h-d,y:t), .init(x:h,y:t+d), .init(x:h,y:b-d),
                .init(x:h-d,y:b), .init(x:l+d,y:b), .init(x:l,y:b-d), .init(x:l,y:t+d)]
    }
    static func path(_ points: [CGPoint]) -> Path {
        Path { p in p.addLines(points); p.closeSubpath() }
    }
    static func flash(_ age: Double, _ phase: Double) -> Double {
        let u = (age - 0.85 * phase) / 0.46
        return u > 0 && u < 1 ? pow(sin(.pi * u), 2) : 0
    }
    static func light(_ time: Double, _ x: Double, _ y: Double, _ tilt: Double) -> Double {
        let a = time * (.pi / 16)
        let dx = x - 0.5 - 0.48 * cos(a)
        let dy = y - 0.5 - 0.48 * sin(a)
        return exp(-5 * dx * dx - 1.6 * dy * dy) * (0.62 + 0.38 * cos(a + tilt))
    }
}

struct Face {
    let shape: Path
    let color: Color
    let x, y, tilt: Double
    let edge: Bool

    static func mesh(_ size: CGSize, vertical: Bool) -> [Face] {
        let length = vertical ? size.height : size.width
        let width = vertical ? size.width : size.height
        guard min(length,width) > 0 else { return [] }
        let count = max(2, Int((length / (width * 0.66)).rounded()))
        var seed: UInt64 = 431
        func random() -> Double {
            seed = seed &* 6364136223846793005 &+ 1
            return Double(seed >> 32) / 4294967296
        }
        var rows = [[CGPoint]]()
        for (j,v) in [0.0,0.135,0.51,0.865,1.0].enumerated() {
            var row = [CGPoint]()
            for i in 0...count {
                let offset = j % 2 == 0 ? -0.23 : 0.23
                let jitter = i == 0 || i == count ? 0 : offset + (random()-0.5)*0.4
                let u = length * (Double(i)+jitter) / Double(count)
                let noise = j == 0 || j == 4 ? 0 : (random()-0.5)*(j == 2 ? 0.32 : 0.16)
                let w = width * (v+noise)
                row.append(vertical ? CGPoint(x:w,y:u) : CGPoint(x:u,y:w))
            }
            rows.append(row)
        }
        var faces = [Face]()
        for j in 0..<4 {
            for i in 0..<count {
                let a = rows[j][i], b = rows[j][i+1], d = rows[j+1][i], e = rows[j+1][i+1]
                let triangles = j % 2 == 0 ? [[a,b,d],[d,b,e]] : [[a,b,e],[a,e,d]]
                for tri in triangles {
                    let x = tri.reduce(0) { $0 + $1.x } / (3*size.width)
                    let y = tri.reduce(0) { $0 + $1.y } / (3*size.height)
                    let edge = j == 0 || j == 3
                    let wave = sin(16*(vertical ? y : x) + Double(j)*0.73)
                    let hue = 0.506 + 0.083*wave + 0.078*(random()-0.5)
                    let value = edge ? 0.36+0.57*random() : 0.19+0.32*random()
                    let color = Color(hue:hue, saturation:0.86+0.13*random(), brightness:value)
                    faces.append(Face(shape:Cut.path(tri),color:color,x:x,y:y,tilt:random()*6.28,edge:edge))
                }
            }
        }
        return faces
    }
}

struct Field: View {
    let c: SkinContext
    @State private var entered = Date()
    var body: some View {
        let faces = Face.mesh(c.size, vertical:c.edge != .bottom)
        let depth = min(c.size.width,c.size.height)
        let outline = Cut.path(Cut.corners(CGRect(origin:.zero,size:c.size),depth*0.19))
        let active = c.pressedIndex ?? c.hoveredIndex
        ZStack {
            Canvas { g, size in
                g.clip(to:outline)
                g.fill(outline,with:.color(Color(red:0,green:0.18,blue:0.26)))
                for f in faces { g.fill(f.shape,with:.color(f.color)) }
            }
            DMAnimation(c, fps: 8) { time in
                Canvas { g, size in
                    g.clip(to:outline)
                    for f in faces {
                        let l = Cut.light(time,f.x,f.y,f.tilt)
                        if l > 0.025 {
                            g.fill(f.shape,with:.color(Color(red:0.38,green:1,blue:0.92).opacity(l*(f.edge ? 0.46 : 0.18))))
                        }
                    }
                    func plate(_ r: CGRect, _ lit: Bool, _ down: Bool) {
                        let short = min(r.width,r.height)
                        guard short > 3 else { return }
                        let cut = short*0.18
                        let outer = Cut.corners(r,cut)
                        let shape = Cut.path(outer)
                        g.fill(shape,with:.color(Color(red:0.002,green:0.036,blue:0.115).opacity(lit ? 0.54 : 0.57)))
                        guard lit else { return }
                        g.fill(shape,with:.color(Color.mint.opacity(down ? 0.17 : 0.12)))
                        let inset = min(4,short*0.09)
                        let inner = Cut.corners(r.insetBy(dx:inset,dy:inset),cut*0.74)
                        let age = Date().timeIntervalSince(entered)
                        let perimeter = 2*(r.width+r.height)-4*cut*(2-sqrt(2.0))
                        var travelled = 0.0
                        for i in 0..<8 {
                            let k = (i+1)%8
                            let distance = hypot(outer[k].x-outer[i].x,outer[k].y-outer[i].y)
                            let n = max(1,Int(distance/(short*0.42)))
                            func point(_ p:[CGPoint], _ j:Int) -> CGPoint {
                                let u = Double(j)/Double(n)
                                return CGPoint(x:p[i].x*(1-u)+p[k].x*u,y:p[i].y*(1-u)+p[k].y*u)
                            }
                            for j in 0..<n {
                                let a = point(outer,j), b = point(outer,j+1)
                                let d = point(inner,j), e = point(inner,j+1)
                                let phase = travelled / perimeter
                                travelled += distance / Double(n)
                                let pulse = Cut.flash(age,phase)
                                let hue = 0.48+0.085*sin(phase*17)
                                g.fill(Cut.path([a,b,d]),with:.color(Color(hue:hue,saturation:0.72-0.67*pulse,brightness:1)))
                                g.fill(Cut.path([b,e,d]),with:.color(Color(hue:hue+0.045,saturation:0.92-0.75*pulse,brightness:0.59+0.41*pulse)))
                                if pulse > 0 {
                                    let p = CGPoint(x:(d.x+e.x+r.midX)*0.333333,y:(d.y+e.y+r.midY)*0.333333)
                                    g.fill(Cut.path([d,e,p]),with:.color(Color.mint.opacity(0.14*pulse)))
                                }
                            }
                        }
                    }
                    for (i,r) in c.tiles.enumerated() { plate(r,active == i,c.pressedIndex == i) }
                    if let r = c.addButton { plate(r,c.hoveredControl == .add || c.pressedControl == .add,c.pressedControl == .add) }
                    if let r = c.settingsButton { plate(r,c.hoveredControl == .settings || c.pressedControl == .settings,c.pressedControl == .settings) }
                    if let r = c.pinButton { plate(r,c.hoveredControl == .pin || c.pressedControl == .pin,c.pressedControl == .pin) }
                    g.stroke(outline,with:.color(Color.mint.opacity(0.66)),lineWidth:1.6)
                }
            }
        }
        .onChange(of:active) { entered = Date() }
        .onChange(of:c.hoveredControl) { entered = Date() }
    }
}
