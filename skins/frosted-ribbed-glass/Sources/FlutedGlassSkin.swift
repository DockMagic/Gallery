import SwiftUI
import DockMagicKit

struct FlutedGlassSkin: DockSkin {
    let id = "fluted-glass"
    let name = "Fluted Glass"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .indigo.opacity(0.09),
                   text: Glass.ink, secondaryText: Color(red: 0.18, green: 0.21, blue: 0.29),
                   separator: Glass.ink.opacity(0.55))
    }

    func background(_ c: SkinContext) -> some View {
        let glass = Glass(size: c.size, side: c.edge != .bottom)
        let focus = (c.pressedIndex ?? c.hoveredIndex).flatMap {
            c.tiles.indices.contains($0) ? c.tiles[$0] : nil
        }
        let button: CGRect? = switch c.pressedControl ?? c.hoveredControl {
        case .add: c.addButton
        case .settings: c.settingsButton
        case .pin: c.pinButton
        default: nil
        }
        let lens = (focus ?? button).map { glass.lens($0) }
        return ZStack {
            DMAnimation(c, fps: 6) { t in
                Canvas { g, _ in
                    glass.light(&g, t, lens)
                }
            }
            Canvas { g, _ in
                glass.surface(&g, c, lens)
            }
        }
    }
}

struct Glass {
    let size: CGSize
    let side: Bool
    static let ink = Color(red: 0.07, green: 0.10, blue: 0.18)
    static let hues = [Color(red: 1, green: 0.58, blue: 0.37),
                       Color(red: 0.27, green: 0.89, blue: 0.71),
                       Color(red: 0.69, green: 0.52, blue: 1)]
    var bounds: CGRect { CGRect(origin: .zero, size: size) }
    var depth: CGFloat { side ? size.width : size.height }
    var length: CGFloat { side ? size.height : size.width }
    var count: Int { max(3, Int((length / (depth * 1.85)).rounded())) }
    var pitch: CGFloat { size.width / max(3, (size.width / min(14, max(9, depth * 0.19))).rounded()) }
    var ribs: Int { Int((size.width / pitch).rounded()) }

    func lens(_ frame: CGRect) -> Path {
        let r = frame.insetBy(dx: 1.5, dy: 1.5).intersection(bounds.insetBy(dx: 3.5, dy: 4))
        return Path(roundedRect: r, cornerRadius: min(14, min(r.width, r.height)*0.23), style: .continuous)
    }

    func blob(_ i: Int, _ t: Double) -> CGRect {
        let k = Double(i)
        let a = t * (0.17 + 0.021 * Double(i % 3)) + k * 2.31
        let span = length / CGFloat(count)
        let u = span * (k + 0.5 + 0.23 * sin(a))
        let v = depth * (0.5 + 0.31 * cos(a * 1.32 + k))
        let long = span * (0.95 + 0.11 * cos(a * 1.6))
        let short = depth * (0.96 + 0.13 * sin(a * 1.23))
        return side ? CGRect(x: v-short, y: u-long, width: short*2, height: long*2)
                    : CGRect(x: u-long, y: v-short, width: long*2, height: short*2)
    }

    func light(_ g: inout GraphicsContext, _ t: Double, _ lens: Path?) {
        g.fill(Path(bounds), with: .color(Color(red: 0.94, green: 0.97, blue: 1).opacity(0.76)))
        for i in 0..<count {
            let rect = blob(i,t)
            let hue = Self.hues[i % 3]
            let grad = Gradient(colors: [hue.opacity(0.94), hue.opacity(0.63), hue.opacity(0)])
            func wash(_ context: inout GraphicsContext, _ box: CGRect) {
                context.translateBy(x: box.midX, y: box.midY)
                context.scaleBy(x: box.width/2, y: box.height/2)
                context.fill(Path(CGRect(x: -1, y: -1, width: 2, height: 2)),
                             with: .radialGradient(grad, center: .zero, startRadius: 0, endRadius: 1))
            }
            if let lens, lens.boundingRect.intersects(rect) {
                var clear = g
                clear.clip(to: lens)
                wash(&clear, rect)
            }
            let start = max(0, Int(floor(rect.minX / pitch))-1)
            let end = min(ribs, Int(ceil(rect.maxX / pitch))+1)
            for j in start..<end {
                let x = CGFloat(j)*pitch
                let strip = CGRect(x: x, y: 0, width: pitch, height: size.height)
                var part = g
                part.clip(to: Path(strip), style: FillStyle(antialiased: false))
                if let lens, lens.boundingRect.intersects(strip) { part.clip(to: lens, options: .inverse) }
                wash(&part, refract(rect, x + pitch/2))
            }
        }
    }

    func refract(_ r: CGRect, _ axis: CGFloat) -> CGRect {
        let stretch = min(1.85, 1 + pitch * 3 / r.width)
        let shift = pitch * 0.68 * sin((axis - r.midX) * 5 / r.width)
        return CGRect(x: axis + (r.minX-axis)*stretch, y: r.minY+shift,
                      width: r.width*stretch, height: r.height)
    }

    func surface(_ g: inout GraphicsContext, _ c: SkinContext, _ lens: Path?) {
        var frost = g
        if let lens { frost.clip(to: lens, options: .inverse) }
        let shade = Color(red: 0.13, green: 0.27, blue: 0.39)
        let reed = Gradient(stops: [
            .init(color: shade.opacity(0.32), location: 0),
            .init(color: .white.opacity(0.89), location: 0.09),
            .init(color: .white.opacity(0.33), location: 0.21),
            .init(color: .white.opacity(0.04), location: 0.49),
            .init(color: shade.opacity(0.14), location: 0.84),
            .init(color: .white.opacity(0.32), location: 0.94),
            .init(color: shade.opacity(0.28), location: 1)])
        for j in 0..<ribs {
            let x = CGFloat(j)*pitch
            frost.fill(Path(CGRect(x: x, y: 0, width: pitch, height: size.height)),
                       with: .linearGradient(reed, startPoint: CGPoint(x:x,y:0), endPoint: CGPoint(x:x+pitch,y:0)))
        }
        for frame in c.occupied {
            let plate = Path(roundedRect: frame, cornerRadius: min(11,depth*0.18), style: .continuous)
            frost.fill(plate, with: .color(.white.opacity(0.41)))
        }
        if let lens {
            let r = lens.boundingRect
            let a = CGPoint(x:r.minX,y:r.minY)
            let b = CGPoint(x:r.maxX,y:r.maxY)
            let down = c.pressedIndex != nil || c.pressedControl != nil
            g.fill(lens, with: .linearGradient(Gradient(colors: [.white.opacity(0.78), .white.opacity(0.24), .white.opacity(0.5)]), startPoint:a,endPoint:b))
            g.stroke(lens, with: .color(Self.ink.opacity(down ? 0.95 : 0.74)), lineWidth: down ? 4 : 3.5)
            g.stroke(lens, with: .linearGradient(Gradient(colors: [.white,.white.opacity(0.62),.white]), startPoint:a,endPoint:b), lineWidth: 1.7)
        }
        g.stroke(Path(roundedRect: bounds.insetBy(dx:0.5,dy:0.5),cornerRadius:9.5),with:.color(.white.opacity(0.76)),lineWidth:1)
        let metal = Gradient(colors: [shade, .white, Color(white:0.68), shade])
        for y in [CGFloat.zero,size.height-2.5] {
            g.fill(Path(CGRect(x:0,y:y,width:size.width,height:2.5)),
                   with:.linearGradient(metal,startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:y+2.5)))
        }
    }
}
