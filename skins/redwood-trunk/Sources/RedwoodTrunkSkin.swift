import DockMagicKit
import SwiftUI
import AppKit

struct RedwoodTrunkSkin: DockSkin {
    let id = "redwood-trunk"
    let name = "Redwood Trunk"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: Canopy.gold.opacity(0.065), text: Canopy.cream,
                   secondaryText: Canopy.parchment, separator: Canopy.cream.opacity(0.46))
    }
    func background(_ c: SkinContext) -> some View {
        RedwoodBar(c: c)
    }
}

enum Canopy {
    static let cream = Color(red: 1, green: 0.965, blue: 0.86)
    static let parchment = Color(red: 1, green: 0.92, blue: 0.78)
    static let gold = Color(red: 1, green: 0.69, blue: 0.26)
    static let bark: Image? = {
        guard let data = Data(base64Encoded: barkJPEG, options: .ignoreUnknownCharacters),
              let image = NSImage(data: data) else { return nil }
        return Image(nsImage: image)
    }()
    static func centers(_ length: Double, _ t: Double) -> [Double] {
        let count = max(1, Int((length / 320).rounded()))
        let step = length / Double(count)
        return (0..<count).map { i in
            (Double(i) + 0.5) * step + min(1, step / 160) * drift(t, i)
        }
    }
    static func drift(_ t: Double, _ index: Int) -> Double {
        let i = Double(index)
        return 41 * sin(t * 0.057 + i * 3.73) + 12 * sin(t * 0.11 + i)
    }
    static func mote(_ t: Double, _ index: Int) -> Double {
        let phase = t / (10 + Double(index % 5)) + Double(index) * 0.618
        return phase - floor(phase)
    }
}

struct RedwoodBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var side: Bool { c.edge != .bottom }
    var target: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }
    var body: some View {
        ZStack {
            Canvas { g, size in
                let length = side ? size.height : size.width
                let depth = side ? size.width : size.height
                if side {
                    g.translateBy(x: depth, y: 0)
                    g.rotate(by: .degrees(90))
                }
                let bar = Path(CGRect(x: 0, y: 0, width: length, height: depth))
                g.fill(bar, with: .color(Color(red: 0.34, green: 0.12, blue: 0.08)))
                if let bark = Canopy.bark {
                    let span = max(90,depth) * 3072 / 180
                    for x in stride(from: 0.0, to: Double(length), by: Double(span)) {
                        g.draw(bark, in: CGRect(x: x, y: 0, width: span, height: max(90,depth)))
                    }
                }
                let shade = Color(red: 0.07, green: 0.012, blue: 0.01)
                g.fill(bar, with: .linearGradient(Gradient(colors: [shade.opacity(0.05),shade.opacity(0.15),shade.opacity(0.22),shade.opacity(0.42)]), startPoint: .zero, endPoint: CGPoint(x: 0,y: depth)))
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g, size in
                    let depth = side ? size.width : size.height
                    let length = side ? size.height : size.width
                    var rays = g
                    if side {
                        rays.translateBy(x: depth, y: 0)
                        rays.rotate(by: .degrees(90))
                    }
                    rays.concatenate(CGAffineTransform(a: 1,b: 0,c: -0.52,d: 1,tx: depth*0.26,ty: 0))
                    for (i,x) in Canopy.centers(length,t).enumerated() {
                        let r = 54 + 11*sin(Double(i)*7)
                        let sun = Canopy.gold
                        let ramp = Gradient(colors: [.clear,sun.opacity(0.18),sun.opacity(0.04),sun.opacity(0.11),.clear])
                        rays.fill(Path(CGRect(x: x-r,y: 0,width: 2*r,height: depth)), with: .linearGradient(ramp, startPoint: CGPoint(x:x-r,y:0),endPoint: CGPoint(x:x+r,y:0)))
                    }
                    if let frame = target {
                        for j in 0..<9 {
                            let p = Canopy.mote(t,j)
                            let x = frame.midX + frame.width * (0.41*sin(Double(j)*5.1) + 0.055*sin(t*0.6+Double(j)))
                            let y = frame.maxY - frame.height*p
                            let d = j.isMultiple(of: 3) ? 1.8 : 1.1
                            g.fill(Path(ellipseIn: CGRect(x:x,y:y,width:d,height:d)), with: .color(Canopy.cream.opacity(0.45*sin(p * .pi))))
                        }
                    }
                }
            }
            Canvas { g, _ in
                for rect in c.occupied {
                    let shape = Path(roundedRect: rect, cornerRadius: min(rect.width,rect.height)*0.19)
                    g.fill(shape, with: .color(Color(red: 0.09,green: 0.019,blue: 0.012).opacity(0.47)))
                }
            }
            if let rect = target {
                let pressed = c.pressedControl != nil || c.pressedIndex != nil
                let sun = Canopy.gold
                let shape = RoundedRectangle(cornerRadius: min(rect.width,rect.height)*0.19)
                shape.fill(LinearGradient(colors: [sun.opacity(pressed ? 0.14 : 0.23),
                                                   sun.opacity(0.14),sun.opacity(0.06)],
                                          startPoint: .topLeading, endPoint: .bottom))
                    .overlay(shape.stroke(sun.opacity(0.91), lineWidth: pressed ? 2 : 1))
                    .frame(width: rect.width,height: rect.height)
                    .position(x: rect.midX,y: rect.midY)
                    .id(rect.origin.x + rect.origin.y)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: target)
        .clipped()
    }
}
