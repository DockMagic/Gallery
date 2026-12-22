import DockMagicKit
import SwiftUI

struct SignalBarsSkin: DockSkin {
    let id = "signal-bars"
    let name = "Signal Bars"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .white.opacity(0.08),
                   text: Color(white: 0.98), secondaryText: Color(white: 0.86),
                   separator: .white.opacity(0.32))
    }
    func background(_ c: SkinContext) -> some View { SignalGlass(c: c) }
}

enum Signal {
    static let rgb = [0xD1CEC4, 0xD6BC79, 0x80BBBF, 0x87AB87, 0xB48CA9, 0xCB827B, 0x839AC8]
    static let palette = rgb.map { value in
        Color(red: Double(value >> 16)/255, green: Double((value >> 8) & 255)/255,
              blue: Double(value & 255)/255)
    }
    static func phase(_ time: Double) -> Double? {
        let elapsed = time.truncatingRemainder(dividingBy: 22)
        return elapsed >= 18 ? (elapsed - 18)/4 : nil
    }
    static func block(_ rect: CGRect, _ vertical: Bool, _ i: Int) -> CGRect {
        let step = (vertical ? rect.height : rect.width) / CGFloat(palette.count)
        let offset = CGFloat(i)*step
        return vertical
            ? CGRect(x: rect.minX, y: rect.minY+offset, width: rect.width, height: step)
            : CGRect(x: rect.minX+offset, y: rect.minY, width: step, height: rect.height)
    }
}

struct SignalGlass: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var depth: CGFloat { side ? c.size.width : c.size.height }
    var radius: CGFloat { min(21, depth*0.31) }

    func bars(_ g: inout GraphicsContext, _ rect: CGRect, vertical: Bool = false) {
        var strip = g
        strip.clip(to: Path(roundedRect: rect, cornerRadius: 1.5))
        for (i,color) in Signal.palette.enumerated() {
            strip.fill(Path(Signal.block(rect, vertical, i)), with: .color(color))
        }
    }

    var body: some View {
        ZStack {
            Canvas { g, size in
                let bounds = CGRect(origin: .zero, size: size)
                let tube = Path(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5),
                                cornerRadius: radius, style: .continuous)
                g.fill(tube, with: .linearGradient(Gradient(colors: [
                    Color(red: 0.23, green: 0.24, blue: 0.25),
                    Color(red: 0.175, green: 0.18, blue: 0.195),
                    Color(red: 0.115, green: 0.12, blue: 0.14)
                ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                g.stroke(tube, with: .color(.white.opacity(0.24)), lineWidth: 1)
                g.clip(to: tube)
                for y in stride(from: CGFloat(2), to: size.height, by: 3) {
                    g.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.5)),
                           with: .color(.black.opacity(0.095)))
                }
                let thickness = min(3, depth*0.063)
                let inset = radius + 1
                let rail = side
                    ? CGRect(x: c.edge == .left ? 1 : depth-1-thickness, y: inset,
                             width: thickness, height: size.height-2*inset)
                    : CGRect(x: inset, y: depth-1-thickness, width: size.width-2*inset, height: thickness)
                var faded = g
                faded.opacity = 0.95
                bars(&faded, rail, vertical: side)

                for (index, frame) in c.tiles.enumerated() {
                    let pressed = c.pressedIndex == index
                    let active = pressed || c.hoveredIndex == index
                    let plate = Path(roundedRect: frame, cornerRadius: min(12, depth*0.2), style: .continuous)
                    g.fill(plate, with: .color(active ? .white.opacity(pressed ? 0.11 : 0.16) : .black.opacity(0.13)))
                    if active {
                        g.stroke(plate, with: .color(.white.opacity(0.55)), lineWidth: 1)
                        let w = min(frame.width*0.76, depth*1.65)
                        bars(&g, CGRect(x: frame.midX-w/2, y: frame.maxY-4, width: w, height: 4))
                    }
                }
                for (control, rect) in [(SkinControl.add,c.addButton), (.settings,c.settingsButton), (.pin,c.pinButton)] {
                    if let rect, c.hoveredControl == control || c.pressedControl == control {
                        g.fill(Path(roundedRect: rect, cornerRadius: 5), with: .color(.white.opacity(0.16)))
                    }
                }
            }
            DMAnimation(c, fps: 8) { time in
                if let p = Signal.phase(time) {
                    Canvas { g, size in
                        let span = side ? size.height : size.width
                        let width = min(140, span*0.36)
                        let center = CGFloat(p)*(span+width)-width/2
                        var seed = UInt64(time*8)
                        func noise() -> CGFloat {
                            seed = seed &* 1664525 &+ 1013904223
                            return CGFloat(seed & 65535)/65536
                        }
                        for _ in 0..<110 {
                            let u = noise()-0.5
                            let along = center+width*u
                            let across = noise()*depth
                            let r = CGRect(x: side ? across : along, y: side ? along : across,
                                           width: 2+noise()*9, height: 0.8)
                            g.fill(Path(r), with: .color(.white.opacity(0.085*(1-abs(Double(u))*2))))
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                }
            }
        }
    }
}
