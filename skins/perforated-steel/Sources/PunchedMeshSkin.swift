import DockMagicKit
import SwiftUI

struct PunchedMeshSkin: DockSkin {
    let id = "punched-mesh"
    let name = "Punched Mesh"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 13) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Color.black.opacity(0.04),
                   text: Color(white: 0.125), secondaryText: Color(white: 0.29),
                   separator: Color(white: 0.38))
    }
    func background(_ c: SkinContext) -> some View {
        let grid = Mesh(c)
        return ZStack {
            SteelSheet(grid: grid).equatable()
            ForEach(c.tiles.indices, id: \.self) { i in
                Lamp(grid: grid, tile: grid.plates[i], on: c.hoveredIndex == i || c.pressedIndex == i,
                     pressed: c.pressedIndex == i, animate: c.dockVisible && !c.isPreview)
            }
        }
    }
}

private struct SteelSheet: View, Equatable {
    let grid: Mesh
    var body: some View {
        Canvas { g, _ in grid.sheet(&g) }
    }
}

struct Mesh: Equatable {
    let bounds: CGRect
    let pitch: CGFloat
    let side: Bool
    let plates: [CGRect]
    let holes: [CGPoint]
    let controls: [CGRect]
    let discs: [CGRect]
    var radius: CGFloat { pitch * 7 / 24 }

    init(_ c: SkinContext) {
        self.init(size: c.size, side: c.edge != .bottom, tiles: c.tiles,
                  buttons: [c.addButton,c.pinButton,c.settingsButton].compactMap { $0 },
                  separator: c.separator)
    }

    init(size: CGSize, side: Bool, tiles: [CGRect], buttons: [CGRect], separator: CGRect?) {
        bounds = CGRect(origin: .zero, size: size)
        self.side = side
        let span = side ? size.width : size.height
        let length = side ? size.height : size.width
        let p: CGFloat = side ? 6.15 : 6
        pitch = p
        let r = p * 7 / 24
        let edge = 2.7 + r
        let row = p * 0.82
        let trim = edge + row + r + 1.25
        plates = tiles.map { t in
            let across = min(trim, span * 0.25)
            let ends = min(r + 1.3 + row/2, (side ? t.height : t.width)*0.14)
            return side
                ? CGRect(x: across, y: t.minY+ends, width: span-2*across, height: t.height-2*ends)
                : CGRect(x: t.minX+ends, y: across, width: t.width-2*ends, height: span-2*across)
        }
        let pads = buttons.map { t in
            let d = min(23, min(t.width,t.height)*0.91)
            return CGRect(x:t.midX-d/2,y:t.midY-d/2,width:d,height:d)
        }
        discs = pads
        controls = pads + [separator].compactMap { $0 }
        let field = Path(roundedRect: bounds.insetBy(dx:edge-0.1,dy:edge-0.1), cornerRadius:13-edge)
        var dots = [CGPoint]()
        func punch(_ x: CGFloat, _ y: CGFloat) {
            let pt = side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
            guard field.contains(pt),
                  separator?.insetBy(dx:-r,dy:-r).contains(pt) != true,
                  !pads.contains(where: { hypot(pt.x-$0.midX,pt.y-$0.midY) < $0.width/2+r+0.7 })
            else { return }
            dots.append(pt)
        }
        // Stagger the two long rows and fit each cross strip to its available width.
        for i in 0...max(0,Int(length/p)) {
            let x = edge + CGFloat(i)*p
            punch(x,edge)
            punch(x+p/2,edge+row)
            punch(x,span-edge)
            punch(x+p/2,span-edge-row)
        }
        var start = edge
        for plate in plates + [CGRect(x:length,y:length,width:0,height:0)] {
            let end = (side ? plate.minY : plate.minX) - r - 1.25
            let width = end-start
            if width >= 0 {
                let n = max(1, Int(width/row)+1)
                let first = (start+end-CGFloat(n-1)*row)/2
                for i in 0..<n {
                    let x = first+CGFloat(i)*row
                    let low = edge+2*row
                    let count = max(0,Int((span-2*low)/p))
                    for j in 0...count {
                        let y = span/2 + (CGFloat(j)-CGFloat(count)/2+(i%2 == 0 ? -0.25 : 0.25))*p
                        if y >= low-0.35 && y <= span-low+0.35 { punch(x,y) }
                    }
                }
            }
            start = (side ? plate.maxY : plate.maxX) + r + 1.25
        }
        holes = dots
    }

    func sheet(_ g: inout GraphicsContext) {
        func slab(_ rect: CGRect, _ radius: CGFloat, _ shades: [Double]) {
            g.fill(Path(roundedRect: rect, cornerRadius: radius),
                   with: .linearGradient(Gradient(colors: shades.map { Color(white: $0) }),
                        startPoint: CGPoint(x: rect.midX, y: rect.minY),
                        endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
        }
        slab(bounds,13,[0.61,0.48,0.32])
        slab(bounds.insetBy(dx:0.65,dy:0.65),12.35,[1,0.98,0.71])
        slab(bounds.insetBy(dx:1.9,dy:1.9),11.1,[0.53,0.64,0.98])
        slab(bounds.insetBy(dx:2.65,dy:2.65),10.35,[0.78,0.92,0.89,0.8])
        for t in plates + discs {
            let radius = discs.contains(t) ? t.width/2 : min(9, min(t.width,t.height)*0.18)
            func lip(_ w: CGFloat, _ y: CGFloat, _ shades: [Double]) {
                slab(t.insetBy(dx: -w, dy: -w).offsetBy(dx: 0, dy: y), radius+w, shades)
            }
            lip(1.55,0.48,[0.55,0.53,0.34])
            lip(1.25,0.18,[0.86,0.76,0.61])
            lip(1,-0.48,[1,1,0.86])
            lip(-0.32,0.28,[0.943,0.977,0.954])
        }
        // Repeat a fixed dusting of tiny flecks without a live noise generator.
        var flecks = Path()
        var seed: UInt32 = 213
        func sample() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed >> 16) / 65536
        }
        for _ in 0..<540 {
            flecks.addRect(CGRect(x:sample()*64,y:sample()*64,width:0.68,height:0.68))
        }
        var grain = g
        grain.clip(to: Path(roundedRect:bounds,cornerRadius:13))
        for y in stride(from: CGFloat.zero,to:bounds.height,by:64) {
            for x in stride(from: CGFloat.zero,to:bounds.width,by:64) {
                grain.fill(flecks.offsetBy(dx:x,dy:y),with:.color(.black.opacity(0.075)))
            }
        }
        var bores = Path()
        let r = radius
        for p in holes {
            bores.addEllipse(in: CGRect(x: p.x-r,y: p.y-r,width: r*2,height: r*2))
        }
        g.fill(bores.offsetBy(dx: 0, dy: 0.58), with: .color(.white))
        g.fill(bores, with: .color(Color(white: 0.13)))
        g.clip(to: bores)
        g.fill(bores.offsetBy(dx: 0.22, dy: 0.72), with: .color(Color(white: 0.32)))
    }

    static func brightness(_ dot: CGPoint, _ tile: CGRect, _ pitch: CGFloat) -> CGFloat {
        let distance = hypot(max(0,abs(dot.x-tile.midX)-tile.width/2),
                             max(0,abs(dot.y-tile.midY)-tile.height/2))
        // Separate the two nearest rows, then fade the more distant perforations.
        switch Int(distance / pitch) {
        case 0: return 1
        case 1: return 0.74
        case 2: return 0.48
        case 3: return 0.31
        case 4: return 0.2
        case 5: return 0.12
        case 6: return 0.06
        default: return 0
        }
    }

    static func delay(_ p: CGPoint, _ t: CGRect, _ pitch: CGFloat) -> CGFloat {
        let d = hypot(p.x-t.midX,p.y-t.midY)
        return max(0, floor((d-min(t.width,t.height)/2)/pitch)) * 0.065
    }
}

private struct Lamp: View {
    let grid: Mesh
    let tile: CGRect
    let on, pressed, animate: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var phase: CGFloat = 0
    var body: some View {
        let moving = animate && !reduce
        let level = moving ? phase : (on ? 1 : 0)
        Canvas { g, _ in
            guard level > 0 else { return }
            let p = grid.pitch
            let area = tile.insetBy(dx: -p*7, dy: -p*7)
            let duration = Mesh.delay(CGPoint(x: area.maxX,y: area.maxY),tile,p) + 0.24
            var mask = Path(grid.bounds)
            for frame in grid.controls { mask.addRoundedRect(in:frame,cornerSize:CGSize(width:frame.width/2,height:frame.height/2)) }
            g.clip(to: mask, style: FillStyle(eoFill: true))
            for dot in grid.holes where area.contains(dot) {
                let delay = Mesh.delay(dot,tile,p)
                let power = min(1,max(0,(level*duration-delay)/0.24)) * Mesh.brightness(dot,tile,p)
                guard power > 0 else { continue }
                let r = grid.radius
                let rect = CGRect(x: dot.x-r,y: dot.y-r,width:r*2,height:r*2)
                let spill = rect.insetBy(dx:-1.5,dy:-1.5)
                g.opacity = power * (pressed ? 0.09 : 0.055)
                g.fill(Path(ellipseIn: spill),with:.radialGradient(
                    Gradient(colors:[.orange,.orange.opacity(0)]),center:dot,startRadius:r,endRadius:r+1.5))
                g.opacity = power
                let amber = Color(red:1, green:0.52, blue:0.015)
                let core = pressed ? Color(red:1,green:0.98,blue:0.72) : Color(red:1,green:0.89,blue:0.15)
                g.fill(Path(ellipseIn:rect),with:.color(amber))
                g.fill(Path(ellipseIn:rect.insetBy(dx:0.38,dy:0.38)),with:.color(core))
            }
            if pressed {
                g.opacity = 0.055
                g.fill(Path(roundedRect: tile,cornerRadius:8),with:.color(.orange))
            }
        }
        .task(id: moving ? (on ? 1 : 0) : -1) {
            let target: CGFloat = on ? 1 : 0
            guard moving else { phase = target; return }
            while !Task.isCancelled && phase != target {
                phase = on ? min(1,phase+0.075) : max(0,phase-0.12)
                try? await Task.sleep(for: .milliseconds(83))
            }
        }
    }
}
