import SwiftUI
import DockMagicKit

let gold = Color(red: 0.96, green: 0.83, blue: 0.61)
let ivory = Color(red: 1, green: 0.97, blue: 0.89)

struct FineMeasureSkin: DockSkin {
    let id = "fine-measure"
    let name = "Fine Measure"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: gold.opacity(0.13), pressed: gold.opacity(0.2),
                   selected: gold.opacity(0.08), text: ivory, secondaryText: Color(red:0.89, green:0.85, blue:0.77),
                   separator: gold.opacity(0.52))
    }
    func background(_ c: SkinContext) -> some View { MeasureView(c: c) }
}

struct Measure {
    static let phi = (1 + sqrt(5.0)) / 2
    static func phase(_ t: Double) -> (length: Double, alpha: Double) {
        let u = t.truncatingRemainder(dividingBy: 16)
        return (min(1,u/4), max(0,min(1,(8-u)/3)))
    }

    // Each turn removes a square from the remaining golden rectangle.
    static func engraving(_ space: CGRect, portrait: Bool) -> (Path, Path) {
        let w = min(space.width, space.height * (portrait ? 1/phi : phi))
        let h = w * (portrait ? phi : 1/phi)
        guard min(w,h) >= 8 else { return (Path(),Path()) }
        var box = CGRect(x:space.midX-w/2,y:space.midY-h/2,width:w,height:h)
        var rules = Path(box), curl = Path()
        for i in 0..<4 {
            let turn = (i + (portrait ? 1 : 0)) % 4
            let r = min(box.width,box.height)
            let point: CGPoint
            switch turn {
            case 0:
                box.origin.x += r
                box.size.width -= r
                point = CGPoint(x:box.minX,y:box.maxY)
            case 1:
                box.origin.y += r
                box.size.height -= r
                point = CGPoint(x:box.minX,y:box.minY)
            case 2:
                box.size.width -= r
                point = CGPoint(x:box.maxX,y:box.minY)
            default:
                box.size.height -= r
                point = CGPoint(x:box.maxX,y:box.maxY)
            }
            if i < 3 { rules.addRect(box) }
            curl.addArc(center:point,radius:r,startAngle:.degrees(Double(turn*90+180)),
                        endAngle:.degrees(Double(turn*90+270)),clockwise:false)
        }
        return (rules,curl)
    }
}

struct MeasureView: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var active: Int? { c.pressedIndex ?? c.hoveredIndex }
    var bounds: CGRect { CGRect(origin:.zero,size:c.size) }
    var obstacles: [CGRect] { c.occupied + [c.separator].compactMap { $0 } }
    var spaces: [CGRect] {
        var result = [CGRect]()
        if side, let p = c.pinButton {
            result.append(CGRect(x:4,y:3,width:p.minX-6,height:(c.tiles.first?.minY ?? p.maxY)-5))
        }
        if let s = c.separator, let a = c.addButton, let b = c.settingsButton {
            if !side {
                result.append(CGRect(x:s.maxX+2,y:4,width:min(a.minX,b.minX)-s.maxX-4,height:c.size.height-8))
            }
        }
        return result.filter { rect in !obstacles.contains { $0.intersects(rect) } }
    }
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.025,green:0.055,blue:0.113),
                                   Color(red:0.065,green:0.137,blue:0.223),
                                   Color(red:0.018,green:0.044,blue:0.099)],
                           startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { g, size in
                for tile in c.tiles {
                    g.fill(Path(roundedRect:tile,cornerRadius:6),with:.color(.black.opacity(0.16)))
                }
                if let a = c.addButton, let b = c.settingsButton {
                    for sign: CGFloat in (side ? [-1,1] : [1]) {
                        let x = sign < 0 ? min(a.minX,b.minX)-1.5 : max(a.maxX,b.maxX)+1.5
                        let cy = (a.midY+b.midY)/2
                        let radius = min(sign < 0 ? x-2 : size.width-x-3, a.height/2)
                        guard radius >= 6 else { continue }
                        var fan = Path()
                        for scale in [1.0,1/Measure.phi] {
                            var ring = Path()
                            ring.addArc(center:CGPoint(x:x,y:cy),radius:radius*scale,
                                        startAngle:.degrees(sign < 0 ? 90 : -90),
                                        endAngle:.degrees(sign < 0 ? 270 : 90),clockwise:false)
                            fan.addPath(ring)
                        }
                        if !obstacles.contains(where:{$0.intersects(fan.boundingRect)}) {
                            g.stroke(fan,with:.color(gold.opacity(0.8)),lineWidth:1)
                        }
                    }
                }
                for rect in spaces {
                    let (grid, spiral) = Measure.engraving(rect,portrait:!side)
                    g.stroke(grid,with:.color(gold.opacity(0.52)),lineWidth:0.7)
                    g.stroke(spiral,with:.color(gold.opacity(0.88)),lineWidth:1.15)
                }
                for (i,r) in c.tiles.enumerated() where i != active {
                    marks(&g,r)
                }
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, _ in
                    if let rect = spaces.first {
                        let phase = Measure.phase(t)
                        let r = min(side ? rect.height : rect.width, (side ? rect.width : rect.height)/Measure.phi)
                        let x = rect.midX + r * (side ? 1-Measure.phi/2 : -0.5)
                        let y = rect.midY + r * (side ? 0.5 : 1-Measure.phi/2)
                        var arc = Path()
                        arc.addArc(center:CGPoint(x:x,y:y),radius:r*0.73,
                                   startAngle:.degrees(side ? 180 : 270),endAngle:.degrees(side ? 270 : 360),clockwise:false)
                        g.stroke(arc.trimmedPath(from:0,to:phase.length),with:.color(ivory.opacity(phase.alpha)),lineWidth:1.65)
                    }
                }
            }
            if let i = active, c.tiles.indices.contains(i) {
                Focus(r:c.tiles[i],side:side,bounds:bounds, obstacles:obstacles)
                    .id(i)
            }
        }
    }

    func marks(_ g: inout GraphicsContext,_ r: CGRect) {
        let length = side ? r.height : r.width
        let start = side ? r.minY : r.minX
        let base = side ? r.maxX : r.minY
        let gap = side ? bounds.maxX-base : base
        guard gap >= 2.5, length > 32 else { return }
        func point(_ a: CGFloat,_ b: CGFloat) -> CGPoint {
            side ? CGPoint(x:base+b,y:start+a) : CGPoint(x:start+a,y:base-b)
        }
        var lines = Path()
        let split = length/Measure.phi
        lines.move(to:point(2,gap/2))
        lines.addLine(to:point(split-10,gap/2))
        for i in -1...1 {
            let pos = split+CGFloat(i)*4
            lines.move(to:point(pos,0.7))
            lines.addLine(to:point(pos,i == 0 ? gap-0.5 : gap*0.62))
        }
        lines.move(to:point(split+10,gap/2))
        lines.addLine(to:point(length-2,gap/2))
        if !obstacles.contains(where:{$0.intersects(lines.boundingRect)}) {
            g.stroke(lines,with:.color(gold.opacity(0.68)),lineWidth:0.85)
        }
    }
}

struct Focus: View {
    let r: CGRect
    let side: Bool
    let bounds: CGRect
    let obstacles: [CGRect]
    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let d = r.insetBy(dx:-1.35,dy:-1.35)
        ZStack {
            ForEach(0..<4) { i in
                let sx: CGFloat = i%2 == 0 ? 1 : -1
                let sy: CGFloat = i<2 ? 1 : -1
                let x = sx>0 ? d.minX : d.maxX
                let y = sy>0 ? d.minY : d.maxY
                ForEach(0..<2) { axis in
                    Path { line in
                        line.move(to:CGPoint(x:x,y:y))
                        line.addLine(to:CGPoint(x:x+(axis == 0 ? sx*d.width*0.32 : 0),
                                                y:y+(axis == 1 ? sy*d.height*0.32 : 0)))
                    }
                    .trim(from:0,to:drawn ? 1 : 0.72)
                    .stroke(gold,style:StrokeStyle(lineWidth:1.65,lineCap:.round))
                }
            }
            quarter.trim(from:0,to:drawn ? 1 : 0.65)
                .stroke(ivory,style:StrokeStyle(lineWidth:1.3,lineCap:.round))
        }
        .onAppear { withAnimation(reduced ? nil : .easeOut(duration:0.55)) { drawn = true } }
    }

    var quarter: Path {
        // A 90 degree sweep whose chord runs parallel to the tile.
        for radius in stride(from: min(21,(side ? r.width : r.height)*0.65), through: 3, by: -0.5) {
            let offset = radius/sqrt(2)-1
            let center = side ? CGPoint(x:r.midX,y:r.maxY-offset) : CGPoint(x:r.maxX-offset,y:r.midY)
            var arc = Path()
            arc.addArc(center:center,radius:radius,startAngle:.degrees(side ? 45 : -45),
                       endAngle:.degrees(side ? 135 : 45),clockwise:false)
            let frame = arc.boundingRect.insetBy(dx:-0.68,dy:-0.68)
            if bounds.contains(frame), !obstacles.contains(where:{$0.intersects(frame)}) { return arc }
        }
        return Path()
    }
}
