import DockMagicKit
import SwiftUI

struct ClippedBoxwoodSkin: DockSkin {
    let id = "clipped-boxwood"
    let name = "Clipped Boxwood"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: Color.yellow.opacity(0.07), text: ink(0xfff7db),
                   secondaryText: ink(0xe6e6bf), separator: ink(0xe5edba))
    }
    func background(_ c: SkinContext) -> some View { Hedge(c: c) }
}

private func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}

struct Breeze {
    static func leaves(_ span: Double, _ side: Bool) -> Int {
        max(1,Int((span/(side ? 6.7 : 5.2)).rounded()))
    }
    static func wave(_ time: Double, _ position: Double) -> Double {
        let phase = min(1, max(0, (time - position * 1.15) / 1.15))
        return pow(sin(.pi * phase), 2)
    }
}

private struct Hedge: View {
    let c: SkinContext
    @State private var start: Date?
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        ZStack(alignment: .topLeading) {
            Foliage(size: c.size, side: c.edge != .bottom, tiles: c.tiles,
                    controls: [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap { $0 }).equatable()
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                let rect = c.tiles[i]
                if let start, !reduced, c.pressedIndex == nil {
                    DMAnimation(c, fps: 12) { _ in
                        light(rect, Date().timeIntervalSince(start))
                    }
                } else {
                    light(rect, 3)
                }
            }
        }
        .task(id: c.hoveredIndex) {
            guard c.hoveredIndex != nil, !reduced else { start = nil; return }
            start = Date()
            do { try await Task.sleep(for: .milliseconds(2350)) } catch { return }
            start = nil
        }
    }

    func light(_ r: CGRect, _ time: Double) -> some View {
        let side = c.edge != .bottom
        let press = c.pressedIndex != nil
        return Canvas { g, _ in
            let local = CGRect(origin: CGPoint(x: 5,y: 5), size: r.size)
            for tile in c.tiles {
                g.clip(to: Path(tile.offsetBy(dx: 5-r.minX,dy: 5-r.minY)),options: .inverse)
            }
            for control in [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap({ $0 }) {
                g.clip(to: Path(control.offsetBy(dx: 5-r.minX, dy: 5-r.minY)), options: .inverse)
            }
            rim(&g, local, side, time, press)
        }
        .frame(width: r.width+10,height: r.height+10)
        .offset(x: r.minX-5,y: r.minY-5)
    }
}

private struct Foliage: View, Equatable {
    let size: CGSize
    let side: Bool
    let tiles: [CGRect]
    let controls: [CGRect]
    var body: some View {
        Canvas { g, _ in
            let bounds = CGRect(origin: .zero,size: size)
            g.fill(Path(bounds.insetBy(dx: 0.55,dy: 0.55)),with:.color(ink(0x092818)))
            var rng = Seed()
            let scale = side ? 1.23 : 1.0
            // Skip buried leaves. The exposed canopy continues under the controls.
            for _ in 0..<Int(size.width*size.height/(9*scale*scale)) {
                let p = CGPoint(x: rng.next()*size.width, y: rng.next()*size.height)
                if tiles.contains(where: { $0.contains(p) }) { continue }
                leaf(&g,p,scale*(5+rng.next()*4),3.9*scale,rng.next()*6.28,rng.next()*0.78,0)
            }
            for r in tiles {
                rim(&g,r,side,nil,false)
            }
            for r in tiles {
                g.fill(Path(r),with:.linearGradient(Gradient(colors: [ink(0x03190f),ink(0x093523),ink(0x103d28),ink(0x0a3020)]),
                    startPoint: r.origin,endPoint: CGPoint(x:r.minX,y:r.maxY)))
                let top = CGPoint(x:r.minX,y:r.minY)
                g.fill(Path(r),with:.linearGradient(Gradient(colors:[ink(0x000b06).opacity(0.68),.clear]),
                    startPoint:top,endPoint:CGPoint(x:r.minX,y:r.minY+5)))
                g.fill(Path(r),with:.linearGradient(Gradient(colors:[ink(0x000b06).opacity(0.44),.clear]),
                    startPoint:top,endPoint:CGPoint(x:r.minX+4,y:r.minY)))
            }
            for r in controls {
                let radius = max(r.width,r.height)*0.55
                g.fill(Path(bounds),with:.radialGradient(Gradient(colors:[ink(0x001b0e).opacity(0.73),.clear]),
                    center:CGPoint(x:r.midX,y:r.midY),startRadius:radius*0.55,endRadius:radius+5))
            }
        }
        .frame(width:size.width,height:size.height)
    }
}

private struct Seed {
    var state: UInt64 = 739
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1
        return Double(state >> 40)/16777216
    }
}

private func rim(_ g: inout GraphicsContext, _ r: CGRect, _ side: Bool, _ time: Double?, _ pressed: Bool) {
    var rng = Seed()
    rng.state += UInt64(r.width*31+r.height)
    for edge in 0..<4 {
        let vertical = edge >= 2
        let long = vertical == side
        let span = vertical ? r.height : r.width
        let depth: Double = side ? (long ? 2.5 : 2) : (long ? 4 : 3)
        let count = Breeze.leaves(span, side)
        let sign: Double = edge % 2 == 0 ? -1 : 1
        let origin = vertical ? CGPoint(x: edge == 2 ? r.minX : r.maxX,y:r.minY)
                              : CGPoint(x:r.minX,y:edge == 0 ? r.minY : r.maxY)
        for i in 0..<count {
            let u = (Double(i)+0.5)/Double(count)
            let position = long ? u : (sign < 0 ? 0.0 : 1.0)
            let t = time ?? 3
            let pulse = Breeze.wave(t,position)
            let gust = pulse*sin(10*t-9*position+Double(i%2)*2)
            let d = sign*(depth*0.45+0.35*(rng.next()-0.5))
            let p = CGPoint(x:origin.x+(vertical ? d : span*u),y:origin.y+(vertical ? span*u : d))
            let tilt = (i%2 == 0 ? 1.0 : -1.0)*((side ? 0.08 : 0.18)+rng.next()*0.28)
            let angle = (vertical ? Double.pi/2 : 0)+tilt+gust*0.56+(i%2 == 0 ? .pi : 0)
            let sun = time == nil ? 0 : (pressed ? 1 : 0.48+0.52*pulse)
            let value = (edge == 0 ? 0.49 : (side ? 0.50 : 0.28))+rng.next()*0.54
            leaf(&g,p,(side ? 8.6 : 6.9)+rng.next()*1.6,depth*0.94+0.75,angle,value,sun)
        }
    }
    let band = r.insetBy(dx:-0.32,dy:-0.32)
    let dark = time == nil ? ink(0x001407) : ink(pressed ? 0xfff4bb : 0xffc755)
    g.stroke(Path(band),with:.linearGradient(Gradient(colors:[dark,dark.opacity(0.24),dark]),
        startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)),lineWidth:0.64)
}

private func leaf(_ g: inout GraphicsContext, _ p: CGPoint, _ length: Double, _ width: Double,
                  _ angle: Double, _ v: Double, _ sun: Double) {
    var ctx = g
    ctx.translateBy(x:p.x,y:p.y)
    ctx.rotate(by:.radians(angle))
    ctx.scaleBy(x:length/2,y:width/2)
    var blade = Path()
    blade.move(to: CGPoint(x:-1,y:0))
    blade.addCurve(to:CGPoint(x:1,y:0),control1:CGPoint(x:-0.32,y:-1.38),control2:CGPoint(x:1,y:-1.2))
    blade.addCurve(to:CGPoint(x:-1,y:0),control1:CGPoint(x:1,y:1.16),control2:CGPoint(x:-0.28,y:1.37))
    let base = Color(red:0.045+v*v*0.36,green:0.21+v*0.43,blue:0.07+v*0.10)
    ctx.fill(blade,with:.color(base))
    if sun > 0 { ctx.fill(blade,with:.color(ink(0xffad26).opacity(sun*0.92))) }
    if sun > 0.55 { ctx.fill(blade,with:.color(ink(0xffef99).opacity((sun-0.55)*1.6))) }
    var fold = Path()
    fold.move(to:CGPoint(x:-1,y:0))
    fold.addCurve(to:CGPoint(x:1,y:0),control1:CGPoint(x:-0.32,y:-1.38),control2:CGPoint(x:1,y:-1.2))
    fold.addQuadCurve(to:CGPoint(x:-1,y:0),control:CGPoint(x:0,y:-0.22))
    ctx.fill(fold,with:.linearGradient(Gradient(colors:[.clear,ink(0xfffcb5).opacity(0.28+v*0.44+sun*0.25),.clear]),
        startPoint:CGPoint(x:-0.75,y:0),endPoint:CGPoint(x:1,y:0)))
}
