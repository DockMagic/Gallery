import SwiftUI
import DockMagicKit

private func ink(_ value: Int) -> Color {
    Color(red: Double(value >> 16)/255, green: Double(value >> 8 & 255)/255, blue: Double(value & 255)/255)
}

struct VenetianSlatsSkin: DockSkin {
    let id = "venetian-slats"
    let name = "Venetian Slats"
    var colors: SkinColors {
        SkinColors(hover: ink(0xffb459).opacity(0.045), pressed: .black.opacity(0.21),
                   selected: ink(0xffbd76).opacity(0.1), text: ink(0xfff6e5),
                   secondaryText: ink(0xe9d8c3), separator: ink(0xffdfac).opacity(0.75))
    }
    func background(_ c: SkinContext) -> some View { Blinds(c: c) }
}

struct SlatGrid: Equatable {
    let depth: CGFloat
    var count: Int { max(4, Int((depth/8).rounded())) }
    var pitch: CGFloat { (depth - 4)/CGFloat(count) }
    func seam(_ i: Int) -> CGFloat { 2 + CGFloat(i)*pitch }
    func gap(_ opening: CGFloat) -> CGFloat { pitch * (1 - 0.82 * cos(opening * 1.14)) }
    static func sway(_ time: Double) -> CGFloat {
        let u = time.truncatingRemainder(dividingBy: 24)/6
        guard u < 1 else { return 0 }
        return 0.78*sin(2 * .pi*u)*pow(sin(.pi*u), 2)
    }
    static func tapes(_ r: CGRect) -> [CGFloat] { [r.minX+2.9, r.maxX-2.9] }
}

private struct Blinds: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    func local(_ r: CGRect) -> CGRect {
        side ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
    }
    var body: some View {
        let bounds = local(CGRect(origin: .zero, size: c.size))
        let grid = SlatGrid(depth: bounds.height)
        ZStack {
            DMAnimation(c, fps: 8) { time in
                Louvers(grid: grid, length: bounds.width)
                    .equatable()
                    .frame(width: bounds.width, height: bounds.height+4)
                    .offset(y: reduced ? 0 : SlatGrid.sway(time))
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let tile = local(c.tiles[i])
                let down = c.pressedIndex == i
                let active = c.hoveredIndex == i || down
                Opening(grid: grid, amount: down ? 1.2 : active ? 1 : 0)
                    .frame(width: tile.width+48, height: bounds.height)
                    .position(x: tile.midX, y: bounds.midY)
                    .animation(reduced ? nil : .easeInOut(duration: down ? 0.13 : active ? 0.52 : 1.45), value: down ? 2 : active ? 1 : 0)
            }
            Canvas { g, _ in
                for tile in c.tiles { panel(&g, local(tile), bounds.height) }
                for frame in [c.addButton, c.settingsButton, c.pinButton, c.separator].compactMap({ $0 }) {
                    let r = local(frame)
                    g.fill(Path(roundedRect: r, cornerRadius: 4), with: .color(.black.opacity(0.63)))
                }
            }
        }
        .frame(width: bounds.width, height: bounds.height)
        .clipped()
        .transformEffect(side ? CGAffineTransform(a: 0,b: 1,c: 1,d: 0,tx: 0,ty: 0) : .identity)
        .frame(width: c.size.width, height: c.size.height, alignment: .topLeading)
    }

    func panel(_ g: inout GraphicsContext, _ tile: CGRect, _ depth: CGFloat) {
        let r = tile.insetBy(dx: 2.4, dy: side ? 2.5 : 1.5)
        let face = Path(roundedRect: r, cornerRadius: 4)
        g.stroke(face, with: .color(.black.opacity(0.74)), lineWidth: 1.6)
        g.fill(face, with: wash([0x393a3c,0x292a2d,0x202125],r))
        g.stroke(face, with: wash([0x928478,0x464449,0x161517],r), lineWidth: 0.85)
        for x in SlatGrid.tapes(tile) {
            let tape = CGRect(x: x-1.55, y: 0, width: 3.1, height: depth)
            g.fill(Path(tape.insetBy(dx: -0.75,dy: 0)), with: .color(.black.opacity(0.75)))
            g.fill(Path(tape), with: wash([0xbd9265,0x625344,0x494039,0x685644,0xb1885a],tape))
            var thread = Path()
            for y in stride(from: CGFloat(0), to: depth, by: 2.5) {
                thread.move(to: CGPoint(x:x-1.4,y:y))
                thread.addLine(to: CGPoint(x:x,y:y+0.85))
                thread.addLine(to: CGPoint(x:x+1.4,y:y))
            }
            g.stroke(thread, with: .color(ink(0xffdaaa).opacity(0.64)), lineWidth: 0.8)
            g.stroke(Path(tape), with: .color(ink(0xffdeb1).opacity(0.38)), lineWidth: 0.5)
        }
    }
}

private func wash(_ colors: [Int], _ r: CGRect) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map(ink)), startPoint: CGPoint(x:0,y:r.minY), endPoint: CGPoint(x:0,y:r.maxY))
}

private struct Louvers: View, Equatable {
    let grid: SlatGrid
    let length: CGFloat
    var body: some View {
        Canvas { g, size in
            g.fill(Path(CGRect(origin: .zero,size: size)), with: .linearGradient(
                Gradient(colors: [0xc86c32,0xffce80,0xf59443,0xffbf6c,0xc56932].map(ink)),
                startPoint: .zero, endPoint: CGPoint(x:length,y:0)))
            let gap = grid.gap(0)
            for i in -1...grid.count {
                let r = CGRect(x:0,y:grid.seam(i)+2+gap/2,width:length,height:grid.pitch-gap)
                g.fill(Path(r), with: wash([0x9a623b,0x464044,0x29292c,0x121316,0x39251e],r))
            }
        }
    }
}

private struct Opening: View, Animatable {
    let grid: SlatGrid
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    var body: some View {
        Canvas { g, size in
            guard amount > 0 else { return }
            let w = size.width
            let reach = min(w/2, (w/2+16)*amount)
            let fade = min(19,reach*0.75)
            let start = w/2-reach
            let sheen = Gradient(stops: [
                .init(color:.clear,location:0),
                .init(color:.white,location:fade/(2*reach)),
                .init(color:.white,location:1-fade/(2*reach)),
                .init(color:.clear,location:1)])
            g.opacity = min(1,amount*3)
            g.drawLayer { layer in
                for i in 0...grid.count {
                    let h = grid.gap(amount)
                    let r = CGRect(x:start,y:grid.seam(i)-h/2,width:2*reach,height:h)
                    layer.fill(Path(r.insetBy(dx:0,dy:-1.4)), with: .color(ink(0xff872c).opacity(0.21)))
                    layer.fill(Path(r), with: wash([0xeb6e18,0xffb43f,0xffedaa,0xffc04e,0xff8523],r))
                }
                layer.blendMode = .destinationIn
                layer.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(sheen,startPoint:CGPoint(x:start,y:0),endPoint:CGPoint(x:w-start,y:0)))
            }
        }
    }
}
