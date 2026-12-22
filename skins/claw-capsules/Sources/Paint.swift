import SwiftUI
import DockMagicKit

extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
    func pad(_ v: CGFloat) -> CGRect { insetBy(dx: v, dy: v) }
    func rim(_ r: CGFloat) -> Path { Path(roundedRect: self, cornerRadius: r) }
}

extension GraphicsContext {
    mutating func enamel(_ path: Path, _ shades: [Int], across: Bool = false) {
        let bounds = path.boundingRect
        fill(path, with: .linearGradient(Gradient(colors: shades.map { toy($0) }),
            startPoint: CGPoint(x: bounds.minX, y: bounds.minY),
            endPoint: across ? CGPoint(x: bounds.maxX, y: bounds.minY) : CGPoint(x: bounds.minX, y: bounds.maxY)))
    }

    mutating func line(_ p: Path, _ c: Int, _ width: CGFloat, _ alpha: Double = 1) {
        stroke(p, with: .color(toy(c,alpha)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    mutating func pip(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Int, _ alpha: Double = 1) {
        fill(Path(ellipseIn: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r)), with: .color(toy(color,alpha)))
    }

    mutating func place(_ center: CGPoint, _ scale: CGFloat, _ degrees: Double = 0) {
        translateBy(x: center.x,y: center.y)
        scaleBy(x: scale,y: scale)
        rotate(by: .degrees(degrees))
    }
}

enum Paint {
    static let red = 0xF53545
    static let ruby = 0xAB2144
    static let porcelain = [0xFFFFFF,0xFFF5ED,0xFFD1BF]
    static let coral = [0xFFADA0,0xFF6558,0xF93748,0xBE2840]

    static func shell(_ g: inout GraphicsContext, _ m: MachineLayout, _ c: SkinContext) {
        let bar = CGRect(origin: .zero, size: m.size)
        g.enamel(bar.rim(9), coral, across: m.side)
        g.line(bar.pad(0.7).rim(8.5), ruby, 1.4)
        g.line(bar.pad(2).rim(7), 0xFFF3D9, 1.3, 0.77)
        // The end panel carries the same glossy moulding past the divider.
        let zone = m.buttons.reduce(CGRect.null) { $0.union($1) }
        if !zone.isNull {
            let socket = zone.pad(2)
            g.enamel(socket.rim(0.45*min(socket.width,socket.height)),[0xBD2C41,0xFF9381,0xFFE0B6])
        }
        let controls: [(CGRect?,SkinControl)] = [(c.pinButton,.pin),(c.addButton,.add),(c.settingsButton,.settings)]
        for (frame, key) in controls {
            guard let frame else { continue }
            let button = frame.pad(0.3).rim(frame.height*0.48)
            let hot = c.hoveredControl == key || c.pressedControl == key
            g.enamel(button, hot ? [0xFFF6BE,0xFFCD53] : porcelain)
            g.line(button, hot ? 0x983450 : 0xBC3949, hot ? 1.7 : 0.8)
        }
        if let f = c.separator {
            g.fill(f.pad(-1).rim(1.5), with: .color(toy(0xFFEAD7)))
        }
        for (i, f) in m.tiles.enumerated() {
            let active = (c.pressedIndex ?? c.hoveredIndex) == i
            let r = min(13, f.height*0.21, f.width*0.22)
            let outer = f.insetBy(dx: -2,dy: 0).rim(r+1)
            g.enamel(outer, porcelain)
            g.line(outer, 0xA12842, 0.85)
            g.fill(f.rim(r), with: .color(.white))
            if active {
                g.line(outer, 0xFFDF6C, 1.8)
                g.line(f.pad(1.2).rim(r-1), c.pressedIndex == i ? 0xAC1043 : 0xF52142, 3.7)
            } else {
                g.line(f.pad(0.5).rim(r), 0xACCBD4, 1)
            }
        }
        for f in m.windows {
            let rim = f.pad(0.4).rim(min(9,min(f.width,f.height)*0.46))
            g.enamel(rim,[0x145365,0x65D2DC,0x15708C])
            g.line(rim,0xFFF6D9,0.8)
        }
        let bay = m.chamber.rim(6)
        g.enamel(bay,[0x254860,0x276586,0x65C6CF])
        g.enamel(m.shelf.rim(5),[0x276586,0x65C6CF])
    }

    static func prizes(_ g: inout GraphicsContext, _ m: MachineLayout, _ active: Int?, _ v: Vend) {
        var id = 1
        for f in m.windows {
            for b in MachineLayout.balls(in:f) {
                let j = v.jiggle(id)
                capsule(&g,b.offsetBy(dx:j*0.45,dy:-abs(j)*0.8),id,(id%2 == 0 ? 31 : -40)+j*38)
                id += 1
            }
            let gleam = CGRect(x:f.minX+1.1,y:f.minY+3,width:1.5,height:f.height-6)
            g.fill(gleam.rim(0.75),with:.color(.white.opacity(0.43)))
        }
        crank(&g,m.dial,active == nil ? 0 : v.turn)
        dispense(&g,Delivery(m),active != nil,v)
    }

    // Each pair has a contrasting translucent dome and a saturated base.
    static let pairs = [
        [0xFFDD80,0xFFAD29,0xFF7558,0xF32654],
        [0xA1FFF6,0x26CBC9,0x739BFF,0x3651DA],
        [0xFFD9F4,0xFF81C7,0xBE82FC,0x873CCB],
        [0xFFF9C5,0xFFE674,0x52E8B1,0x00A98B],
        [0xFFE8E3,0xFFA59C,0xFF7696,0xEF2560],
        [0xB6E5FF,0x71B5FF,0x9874F8,0x6639C4],
        [0x96FFF6,0x21D9CD,0xFFE067,0xFF962E]
    ]
    static func capsule(_ context: inout GraphicsContext, _ b: CGRect, _ id: Int, _ angle: Double) {
        var g = context
        g.place(b.center,b.width/32)
        g.rotate(by:.degrees(angle))
        let ink = pairs[id%pairs.count]
        let circle = Path(ellipseIn:CGRect(x:-15,y:-15,width:30,height:30))
        g.enamel(circle,[ink[0],ink[1],ink[1]])
        var seam = Path()
        seam.move(to:CGPoint(x:-15,y:0))
        seam.addCurve(to:CGPoint(x:15,y:0),control1:CGPoint(x:-12,y:4),control2:CGPoint(x:12,y:4))
        var base = seam
        base.addArc(center:.zero,radius:15,startAngle:.zero,endAngle:.degrees(180),clockwise:false)
        g.enamel(base,[ink[2],ink[3]])
        g.line(seam,0x4C284C,3,0.44)
        g.line(seam,0xFFFFFF,1.8)
        g.line(circle,0x5D2856,1.45,0.74)
        g.rotate(by:.degrees(-angle))
        var glass = Path()
        glass.addArc(center:.zero,radius:10.5,startAngle:.degrees(201),endAngle:.degrees(242),clockwise:false)
        g.line(glass,0xFFFFFF,3.5,1)
        g.pip(0,-11,1.4,0xFFFFFF)
    }
}
