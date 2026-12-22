import DockMagicKit
import SwiftUI

struct LatteSwirlSkin: DockSkin {
    let id = "latte-swirl"
    let name = "Latte Swirl"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: Color.white.opacity(0.22), text: tea(0x103726),
                   secondaryText: tea(0x173d2a), separator: tea(0x52704a))
    }
    func background(_ c: SkinContext) -> some View { Cup(c: c) }
}

func tea(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255,
          blue: Double(hex & 255)/255)
}

enum Pour {
    static func angle(_ time: Double, _ index: Int) -> Double {
        let period = 92.0 + Double(index % 3)*14
        return Double(index)*2.4 + time.truncatingRemainder(dividingBy: period)*2*Double.pi/period
    }

    static func centers(_ length: CGFloat, _ breadth: CGFloat) -> [CGFloat] {
        let n = max(1, Int((length/(breadth*2.25)).rounded()))
        return (0..<n).map { (CGFloat($0)+0.5)*length/CGFloat(n) }
    }

    static let curl = Path { p in
        p.move(to: CGPoint(x: -1.14,y: -0.18))
        p.addCurve(to: CGPoint(x: 0.42,y: -0.39), control1: CGPoint(x: -0.67,y: -0.94), control2: CGPoint(x: 0.05,y: -0.97))
        p.addCurve(to: CGPoint(x: -0.17,y: 0.15), control1: CGPoint(x: 0.84,y: 0.23), control2: CGPoint(x: -0.11,y: 0.58))
        p.addCurve(to: CGPoint(x: 0.31,y: -0.26), control1: CGPoint(x: 0.09,y: 0.42), control2: CGPoint(x: 0.57,y: 0.08))
        p.addCurve(to: CGPoint(x: -1.14,y: -0.18), control1: CGPoint(x: 0.04,y: -0.61), control2: CGPoint(x: -0.58,y: -0.65))
    }

    static let heart = Path { p in
        for s: CGFloat in [1,-1] {
            p.move(to: CGPoint(x: 0,y: -0.56))
            p.addCurve(to: CGPoint(x: s*0.99,y: -0.32), control1: CGPoint(x: s*0.34,y: -1.26), control2: CGPoint(x: s*1.04,y: -1.05))
            p.addCurve(to: CGPoint(x: 0,y: 1), control1: CGPoint(x: s*0.95,y: 0.3), control2: CGPoint(x: s*0.28,y: 0.54))
        }
    }
}

private struct Cup: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var breadth: CGFloat { side ? c.size.width : c.size.height }
    var length: CGFloat { side ? c.size.height : c.size.width }
    var rim: CGFloat { min(6,breadth*0.079) }
    var radius: CGFloat { min(breadth*0.42,length/2) }
    let cream = tea(0xfffbea)

    func outline(_ inset: CGFloat) -> Path {
        Path(roundedRect: CGRect(origin: .zero,size: c.size).insetBy(dx: inset,dy: inset),
             cornerRadius: max(0,radius-inset))
    }

    var body: some View {
        ZStack {
            Canvas { g, size in
                func layer(_ inset: CGFloat, _ colors: [Int]) {
                    g.fill(outline(inset), with: .linearGradient(Gradient(colors: colors.map(tea)),
                           startPoint: .zero,endPoint: CGPoint(x: side ? size.width : 0,y: side ? 0 : size.height)))
                }
                layer(0,[0xfffdf5,0xe4cfac,0xb79f80])
                layer(1.3,[0xfffef7,0xfff3d9,0xfffcf2])
                layer(rim-1.4,[0xc7b895,0xe3d9b8,0xfff6da])
                layer(rim,[0x658650,0xa4c384,0xbdd69d,0x96b876,0x749a54])
            }
            DMAnimation(c, fps: 6) { time in
                Canvas { g, size in
                    g.clip(to: outline(rim))
                    let centers = Pour.centers(length,breadth)
                    let span = length/CGFloat(centers.count)
                    for (i,x) in centers.enumerated() {
                        var v = g
                        v.translateBy(x: side ? breadth/2 : x,y: side ? x : breadth/2)
                        let a = min(span*0.63,breadth*1.52)
                        v.scaleBy(x: side ? breadth*0.59 : a,y: side ? a : breadth*0.59)
                        v.rotate(by: .radians(Pour.angle(time,i)))
                        for _ in 0..<2 {
                            v.fill(Pour.curl,with:.color(cream.opacity(0.55)))
                            var thread = v
                            thread.scaleBy(x: 1.16,y: 1.16)
                            thread.rotate(by: .radians(-0.09))
                            thread.stroke(Pour.curl,with:.color(cream.opacity(0.41)),lineWidth: 0.023)
                            v.rotate(by:.degrees(180))
                        }
                    }
                }
            }
            Canvas { surface, size in
                var g = surface
                g.clip(to: outline(rim))
                for (i,tile) in c.tiles.enumerated() {
                    let plate = Path(roundedRect: tile,cornerRadius: breadth*0.19)
                    g.fill(plate,with:.color(cream.opacity(0.39)))
                    if c.hoveredIndex == i || c.pressedIndex == i {
                        g.fill(plate,with:.color(cream.opacity(c.pressedIndex == i ? 0.78 : 0.42)))
                        var art = g
                        art.translateBy(x: tile.midX,y: tile.midY)
                        let w = min(tile.width,side ? breadth-2*rim-1 : tile.height*1.95)
                        let h = min(tile.height,side ? w*1.35 : breadth-2*rim-1)
                        art.scaleBy(x: w*0.5,y: h*0.49)
                        for (scale,color) in [(1.0,tea(0x86ad70)),(0.88,cream),(0.76,tea(0xb5d394)),(0.69,cream)] {
                            var h = art
                            h.scaleBy(x: scale,y: scale)
                            h.fill(Pour.heart,with:.color(color))
                        }
                    }
                }
                for (control,frame) in [(SkinControl.add,c.addButton),(.settings,c.settingsButton),(.pin,c.pinButton)] {
                    if let r = frame {
                        let active = c.hoveredControl == control || c.pressedControl == control
                        g.fill(Path(ellipseIn:r),with:.color(cream.opacity(active ? 0.96 : 0.36)))
                    }
                }
                var bubbles = surface
                foam(&bubbles)
            }
        }
    }

    func foam(_ g: inout GraphicsContext) {
        let inside = outline(0.6)
        let blocked = c.occupied + [c.separator].compactMap { $0 }
        var used = [CGRect]()
        func place(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Bool {
            let rect = CGRect(x:(side ? y : x)-r,y:(side ? x : y)-r,width:2*r,height:2*r)
            for u in [rect.minX,rect.maxX] {
                for v in [rect.minY,rect.maxY] {
                    if !inside.contains(CGPoint(x:u,y:v)) { return false }
                }
            }
            guard !blocked.contains(where: { $0.intersects(rect) }),
                  !used.contains(where: { $0.intersects(rect) }) else { return false }
            used.append(rect.insetBy(dx:-0.4,dy:-0.4))
            g.fill(Path(ellipseIn:rect),with:.color(tea(0x688b51)))
            g.fill(Path(ellipseIn:rect.insetBy(dx:0.55,dy:0.55)),with:.color(cream))
            if r > 2 {
                g.fill(Path(ellipseIn:rect.insetBy(dx:1.35,dy:1.35)),with:.color(tea(0xa6c689)))
            }
            return true
        }
        for edge in 0...1 {
            var x = CGFloat(2)
            while x < length {
                let d = rim+2
                let y = edge == 0 ? d : breadth-d
                if place(x+1,y,2.6) || place(x,y,1.85) {
                    _ = place(x+5,y,1.75)
                    _ = place(x+0.8,edge == 0 ? y+5 : y-5,1.75)
                    x += 32
                } else {
                    x += 1
                }
            }
        }
    }
}
