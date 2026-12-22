import DockMagicKit
import SwiftUI

struct MixingDeskSkin: DockSkin {
    let id = "mixing-desk"
    let name = "Mixing Desk"
    var colors: SkinColors {
        SkinColors(palette: .graphite, hover: .clear, pressed: .white.opacity(0.08),
                   selected: .white.opacity(0.06), text: .white,
                   secondaryText: .white.opacity(0.87), separator: .white.opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View { Desk(c: c) }
}

struct Channel {
    let tile: CGRect
    let side: Bool
    let index: Int
    var scale: CGFloat { min(1.12, tile.height / 40, tile.width / (side ? 51 : 40)) }
    var accent: Color {
        [Color(red: 1, green: 0.46, blue: 0.29), Color.mint,
         Color(red: 1, green: 0.76, blue: 0.23), Color.cyan,
         Color(red: 0.79, green: 0.63, blue: 1), Color.pink][index % 6]
    }
    var x: CGFloat { tile.minX + (side ? 2 : -0.6) * scale }
    var rail: CGRect {
        let height = min(32 * scale, tile.height - 7 * scale)
        return CGRect(x: x - 1.5 * scale, y: tile.midY - height/2, width: 3 * scale, height: height)
    }
    func cap(_ lift: CGFloat) -> CGRect {
        let rest: CGFloat = [0.78, 0.61, 0.72, 0.54, 0.81, 0.65][index % 6]
        let y = rail.minY + rail.height * (rest + (0.18 - rest) * lift)
        return CGRect(x: x - 3.85 * scale, y: y - 5 * scale, width: 7.7 * scale, height: 10 * scale)
    }
    func level(_ time: Double, _ lane: Int) -> CGFloat {
        let p = time * 1.55 + Double(index) * 2.37
        return 0.59 + 0.21 * sin(p + Double(lane)*0.48) + 0.15 * sin(p*1.67 + Double(lane)*1.8)
    }
    func meter(_ lane: Int) -> CGRect {
        if side {
            return CGRect(x: tile.maxX.rounded() - 4 + CGFloat(lane)*3, y: tile.midY - 14*scale,
                          width: 2, height: 28*scale)
        }
        return CGRect(x: tile.midX - 15*scale, y: tile.maxY.rounded() - 1 + CGFloat(lane)*3,
                      width: 30*scale, height: 2)
    }
}

private struct Desk: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let channels = c.tiles.enumerated().map { Channel(tile: $0.element, side: side, index: $0.offset) }
        let active = c.pressedIndex ?? c.hoveredIndex
        ZStack {
            LinearGradient(colors: [Color(white: 0.46), Color(red: 0.24, green: 0.28, blue: 0.33),
                                    Color(red: 0.22, green: 0.26, blue: 0.31), Color(red: 0.19, green: 0.22, blue: 0.26)],
                           startPoint: side ? .leading : .top, endPoint: side ? .trailing : .bottom)
            Canvas { g, size in
                for ch in channels {
                    let r = ch.tile
                    let hot = active == ch.index
                    let seam = side
                        ? CGRect(x: 1, y: r.minY-2.1, width: size.width-2, height: 1.3)
                        : CGRect(x: r.minX-3.6, y: 1, width: 1.4, height: size.height-2)
                    g.fill(Path(seam.offsetBy(dx: side ? 0 : 1, dy: side ? 1 : 0)), with: .color(.white.opacity(0.32)))
                    g.fill(Path(seam), with: .color(.black.opacity(0.88)))
                    let panel = Path(roundedRect: r, cornerRadius: 5)
                    g.fill(panel, with: .color(.black.opacity(hot ? 0.23 : 0.32)))
                    if hot { g.fill(panel, with: .color(ch.accent.opacity(0.16))) }
                    g.stroke(panel, with: .color(hot ? ch.accent : .white.opacity(0.14)), lineWidth: hot ? 2 : 0.8)
                    let lamp = CGRect(x: r.midX-6, y: r.minY, width: 12, height: 4)
                    g.fill(Path(roundedRect: lamp.insetBy(dx: -1, dy: -1), cornerRadius: 3), with: .color(.black))
                    if hot {
                        g.drawLayer { light in
                            light.addFilter(.blur(radius: 3))
                            light.fill(Path(lamp), with: .color(ch.accent))
                        }
                    }
                    g.fill(Path(roundedRect: lamp, cornerRadius: 2), with: .color(hot ? .white : Color(white: 0.26)))
                    g.fill(Path(roundedRect: ch.rail.offsetBy(dx: 0.65, dy: 0.7), cornerRadius: 2), with: .color(.white.opacity(0.4)))
                    g.fill(Path(roundedRect: ch.rail, cornerRadius: 2), with: .color(.black))
                    for i in 0...8 {
                        let mark = CGRect(x: ch.rail.maxX+0.6, y: ch.rail.minY + CGFloat(i)*ch.rail.height/8,
                                          width: i%4 == 0 ? 1.9 : 1, height: 0.8)
                        g.fill(Path(mark), with: .color(.white.opacity(0.8)))
                    }
                }
                for (button, lit) in [(c.addButton, c.hoveredControl == .add), (c.settingsButton, c.hoveredControl == .settings), (c.pinButton, c.hoveredControl == .pin)] {
                    guard let button else { continue }
                    let bezel = Path(roundedRect: button, cornerRadius: button.height*0.28)
                    g.fill(bezel, with: .linearGradient(Gradient(colors: [Color(white: 0.11), Color(white: 0.24)]), startPoint: button.origin, endPoint: CGPoint(x: button.minX, y: button.maxY)))
                    g.stroke(bezel, with: .color(lit ? .mint : .white.opacity(0.42)), lineWidth: lit ? 1.6 : 0.8)
                }
            }
            ForEach(channels, id: \.index) { ch in
                Fader(ch: ch, lift: active == ch.index ? 1 : 0)
                    .animation(reduce ? nil : .easeInOut(duration: 0.32), value: active == ch.index)
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g, _ in
                    for ch in channels {
                        for lane in 0...1 {
                            let r = ch.meter(lane)
                            g.fill(Path(r.insetBy(dx: -0.5, dy: -0.5)), with: .color(Color(white: 0.035)))
                            let level = ch.level(t, lane)
                            let fill = side ? CGRect(x: r.minX, y: r.maxY-r.height*level, width: r.width, height: r.height*level)
                                            : CGRect(x: r.minX, y: r.minY, width: r.width*level, height: r.height)
                            let stops: [Gradient.Stop] = [.init(color: .mint, location: 0), .init(color: Color(red: 0.42, green: 1, blue: 0.48), location: 0.55), .init(color: .yellow, location: 0.76), .init(color: .orange, location: 1)]
                            g.fill(Path(fill), with: .linearGradient(Gradient(stops: stops), startPoint: CGPoint(x: r.minX, y: r.maxY), endPoint: side ? r.origin : CGPoint(x: r.maxX, y: r.maxY)))
                        }
                    }
                }
            }
        }
    }
}

private struct Fader: View, Animatable {
    let ch: Channel
    var lift: CGFloat
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }
    var body: some View {
        let r = ch.cap(lift)
        RoundedRectangle(cornerRadius: 1.5)
            .fill(ch.accent)
            .overlay(RoundedRectangle(cornerRadius: 1.5).fill(LinearGradient(colors: [.white.opacity(0.7), .clear, .black.opacity(0.35), .clear, .black.opacity(0.45)], startPoint: .top, endPoint: .bottom)))
            .overlay(Rectangle().fill(.white).frame(height: 1.3))
            .overlay(RoundedRectangle(cornerRadius: 1.5).stroke(.black, lineWidth: 0.8))
            .frame(width: r.width, height: r.height)
            .shadow(color: .black, radius: 1, y: 1)
            .position(x: r.midX, y: r.midY)
    }
}
