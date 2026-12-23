import DockMagicKit
import SwiftUI

struct NacreInlaySkin: DockSkin {
    let id = "nacre-inlay"
    let name = "Nacre Inlay"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 14) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.98, green: 0.97, blue: 0.95), secondaryText: Color(white: 0.81),
                   separator: Color(red: 0.87, green: 0.73, blue: 0.49))
    }
    func background(_ c: SkinContext) -> some View { InlayBar(c: c) }
}

struct InlayBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced

    var body: some View {
        let side = c.edge != .bottom
        let target = c.pressedIndex ?? c.hoveredIndex
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                lacquer(&g, size: size, side: side)
            }
            ForEach(c.tiles.indices, id: \.self) { index in
                let rect = c.tiles[index]
                let room = clearance(index)
                Plate(c: c, index: index, side: side, room: room, target: target,
                      pressed: c.pressedIndex == index, reduced: reduced)
                    .frame(width: rect.width + 2 * room, height: rect.height)
                    .offset(x: rect.minX - room, y: rect.minY)
            }
        }.frame(width: c.size.width, height: c.size.height)
    }

    // Borrow only unused space beyond the ends, preserving a strip of lacquer.
    func clearance(_ i: Int) -> CGFloat {
        let r = c.tiles[i]
        guard c.edge == .bottom, r.width > 1.38 * r.height else { return 0 }
        var gap = min(r.minX, c.size.width - r.maxX)
        for other in c.occupied + [c.separator].compactMap({$0}) where other != r {
            gap = min(gap, max(other.minX - r.maxX, r.minX - other.maxX))
        }
        return min(2.3, max(0, (gap - 5) / 2))
    }

    func lacquer(_ g: inout GraphicsContext, size: CGSize, side: Bool) {
        let r = CGRect(origin: .zero, size: size)
        func box(_ inset: CGFloat) -> Path {
            Path(roundedRect: r.insetBy(dx: inset, dy: inset), cornerRadius: 14 - inset)
        }
        func across(_ stops: [(Double, Double)]) -> GraphicsContext.Shading {
            .linearGradient(Gradient(stops: stops.map { .init(color: Color(white: $0.1), location: $0.0) }),
                            startPoint: .zero, endPoint: side ? CGPoint(x: r.width, y: 0) : CGPoint(x: 0, y: r.height))
        }
        g.fill(box(0), with: across([(0, 0.59), (0.026, 0.18), (0.055, 0.04), (0.073, 0.35), (0.08, 0.18), (0.13, 0.06),
                                  (0.29, 0.06), (0.56, 0.013), (0.89, 0.07), (0.923, 0.18), (0.96, 0.045), (0.98, 0.04), (1, 0)]))
        let glints: [(Double, Double)] = [(0, 0), (0.12, 0.06), (0.15, 0), (0.47, 0), (0.52, 0.11),
                                         (0.53, 0.065), (0.55, 0), (0.81, 0), (0.894, 0.065), (0.901, 0.12), (0.907, 0.065), (0.955, 0), (0.963, 0.045), (1, 0)]
        let polish = Gradient(stops: glints.map { .init(color: Color.white.opacity($0.1), location: $0.0) })
        g.fill(box(1), with: .linearGradient(polish, startPoint: .zero, endPoint: CGPoint(x: r.width, y: r.height)))
        let brass = Gradient(colors: [Color(red: 0.57, green: 0.34, blue: 0.14),
                                    Color(red: 1, green: 0.89, blue: 0.58),
                                    Color(red: 0.66, green: 0.46, blue: 0.21)])
        g.stroke(box(1.65), with: .color(.black), lineWidth: 2.4)
        g.stroke(box(1.65), with: .linearGradient(brass, startPoint: .zero, endPoint: CGPoint(x: r.width, y: r.height)), lineWidth: 1.35)
        if let add = c.addButton, let settings = c.settingsButton {
            let controls = add.union(settings)
            let margin = r.insetBy(dx: 4.5, dy: 4.5)
            var block = controls.insetBy(dx: side ? -5 : -6, dy: side ? -3.5 : -2.5)
            block = block.intersection(margin)
            if !block.isEmpty {
                let line = Path(roundedRect: block, cornerRadius: min(9, block.height * 0.32))
                let gold = GraphicsContext.Shading.linearGradient(brass,
                    startPoint: CGPoint(x: block.minX, y: block.minY),
                    endPoint: CGPoint(x: block.maxX, y: block.maxY))
                g.stroke(line, with: .color(.black), lineWidth: 2.1)
                g.stroke(line, with: gold, lineWidth: 0.95)
            }
        }
        for (key, rect) in [(c.hoveredControl == .pin, c.pinButton), (c.hoveredControl == .add, c.addButton),
                           (c.hoveredControl == .settings, c.settingsButton)] {
            if key, let rect {
                let glow = Color(red: 0.60, green: 1, blue: 0.91).opacity(c.pressedControl == nil ? 0.14 : 0.28)
                g.fill(Path(roundedRect: rect, cornerRadius: 5), with: .color(glow))
            }
        }
    }
}

struct Plate: View {
    let c: SkinContext
    let index: Int
    let side: Bool
    let room: CGFloat
    let target: Int?
    let pressed, reduced: Bool
    @State private var ripple = Ripple()

    var body: some View {
        let tile = CGRect(origin: CGPoint(x: room, y: 0), size: c.tiles[index].size)
        let frame = ShellFrame(tile: tile, side: side, endRoom: room)
        let cuts = frame.pieces(seed: index)
        ZStack {
            Canvas { g, _ in
                var shape = Path()
                shape.addLines(frame.corners(frame.rim, frame.cut))
                shape.closeSubpath()
                g.stroke(shape, with: .color(.black), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                g.fill(shape, with: .color(.black))
            }
            if c.isPreview || reduced {
                band(cuts, frame: frame, transition: Ripple(target: target), elapsed: 3.2)
            } else if !ripple.previous.isEmpty || (ripple.target == index && !pressed) {
                // Only the hovered plate keeps a clock after the short ripple.
                DMAnimation(c, fps: ripple.previous.isEmpty ? 10 : 20) { _ in
                    let elapsed = Ripple.now - ripple.start
                    band(cuts, frame: frame, transition: ripple, elapsed: elapsed)
                        .onChange(of: elapsed >= Ripple.duration, initial: true) { _, done in
                            if done && !ripple.previous.isEmpty {
                                ripple.previous = []
                                ripple.delays = []
                            }
                        }
                }
            } else {
                band(cuts, frame: frame, transition: ripple, elapsed: Ripple.duration)
            }
            Canvas { g, _ in
                for piece in cuts {
                    piece.striations(g)
                    g.stroke(piece.joint, with: .color(.black.opacity(0.88)), lineWidth: 0.5)
                }
            }
        }
        .onChange(of: target, initial: true) { _, next in
            if c.isPreview || reduced {
                ripple = Ripple(target: next)
            } else if ripple.target != next {
                ripple = ripple.redirected(to: next, now: Ripple.now,
                                           index: index, pieces: cuts, tiles: c.tiles, room: room)
            }
        }
        .onChange(of: reduced) { _, _ in
            ripple = Ripple(target: target, start: Ripple.now)
        }
    }

    func band(_ cuts: [Sliver], frame: ShellFrame, transition: Ripple, elapsed: Double) -> some View {
        Canvas { g, _ in
            for (i, piece) in cuts.enumerated() {
                let light = transition.light(piece, at: i, index: index, elapsed: elapsed)
                piece.draw(&g, illumination: light, pressed: pressed)
            }
            func lip(_ rect: CGRect, _ cut: CGFloat, _ reverse: Bool) {
                var path = Path()
                path.addLines(frame.corners(rect, cut))
                path.closeSubpath()
                let top = CGPoint(x: rect.minX, y: rect.minY), base = CGPoint(x: rect.maxX, y: rect.maxY)
                let sheen = Gradient(colors: [.white.opacity(0.84), .white.opacity(0.22), .black.opacity(0.8), .white.opacity(0.38)])
                g.stroke(path, with: .color(.black.opacity(pressed ? 0.75 : 0.33)), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
                g.stroke(path, with: .linearGradient(sheen, startPoint: reverse ? base : top, endPoint: reverse ? top : base),
                         style: StrokeStyle(lineWidth: pressed ? 1.5 : 0.9, lineJoin: .round))
            }
            lip(frame.rim, frame.cut, pressed)
            lip(frame.face, frame.innerCut, !pressed)
        }
    }
}
