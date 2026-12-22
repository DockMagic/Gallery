import DockMagicKit
import SwiftUI

struct GalleryShelfSkin: DockSkin {
    let id = "gallery-shelf"
    let name = "Gallery Shelf"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .black.opacity(0.06),
                   text: .black, secondaryText: .black, separator: .gray)
    }
    func background(_ c: SkinContext) -> some View { GalleryDisplay(c: c) }
}

enum Exhibit {
    static let fade = 0.28
    static let opacity = 0.82
    static func ledge(_ size: CGSize, side: Bool, right: Bool) -> CGRect {
        let scale = min(1, (side ? size.width : size.height) / 44)
        let depth = (side ? 3 : 4) * scale
        let gap = 2 * scale
        if side {
            return CGRect(x: right ? size.width - depth - gap : gap, y: 0,
                          width: depth, height: size.height)
        }
        return CGRect(x: 0, y: size.height - depth - gap, width: size.width, height: depth)
    }

    static func plate(_ tile: CGRect, shelf: CGRect, right: Bool) -> CGRect {
        let inset = max(0, right ? tile.maxX - shelf.minX : shelf.maxX - tile.minX)
        return CGRect(x: tile.minX + (right ? 0 : inset), y: tile.minY,
                      width: max(0, tile.width - inset), height: tile.height)
    }

    static func radius(at level: CGFloat, width: CGFloat) -> CGFloat {
        let source = min(5, width * 0.07)
        return source + (width * 0.59 - source) * level
    }
}

struct Spotlight: View {
    let lit: Bool
    private let overscan: CGFloat = 9

    var body: some View {
        Canvas { context, size in
            let x = size.width / 2
            let h = size.height
            let visibleHeight = max(1, h - overscan)
            // Nested washes accumulate light towards the axis of the cone.
            let wash = Gradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: .white.opacity(0.13), location: 0.16),
                .init(color: Color(red: 1, green: 0.96, blue: 0.77).opacity(0.085), location: 0.68),
                .init(color: .white.opacity(0.07), location: 1)
            ])
            for i in 1...24 {
                let spread = 0.08 + CGFloat(i) / 20
                let top = Exhibit.radius(at: 0, width: size.width) * spread
                let base = Exhibit.radius(at: h / visibleHeight, width: size.width) * spread
                var path = Path()
                path.move(to: CGPoint(x: x - top, y: 0))
                path.addLine(to: CGPoint(x: x + top, y: 0))
                path.addLine(to: CGPoint(x: x + base, y: h))
                path.addLine(to: CGPoint(x: x - base, y: h))
                path.closeSubpath()
                context.fill(path, with: .linearGradient(wash, startPoint: .zero, endPoint: CGPoint(x: 0, y: visibleHeight)))
            }
        }
        // Extend the wash through the foot before blurring, then fade only the source.
        .padding(.bottom, -overscan)
        .blur(radius: 2.8)
        .mask(LinearGradient(colors: [.clear, .white], startPoint: .top,
                             endPoint: UnitPoint(x: 0.5, y: 0.22)))
        .mask(LinearGradient(colors: [.white, .white, .clear], startPoint: .top,
                             endPoint: UnitPoint(x: 0.5, y: lit ? 2.1 : 0.65)))
    }
}

struct GalleryDisplay: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var side: Bool { c.edge != .bottom }
    private var shelf: CGRect { Exhibit.ledge(c.size, side: side, right: c.edge == .right) }


    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            let right = c.edge == .right
            let face: UnitPoint = side ? (right ? .leading : .trailing) : .top
            let underside: UnitPoint = side ? (right ? .trailing : .leading) : .bottom
            let outward: CGFloat = side ? (right ? 1 : -1) : 0
            RoundedRectangle(cornerRadius: 0.55)
                .fill(LinearGradient(stops: [
                    .init(color: .white, location: 0),
                    .init(color: .white, location: 0.42),
                    .init(color: Color(white: 0.87), location: 0.62),
                    .init(color: Color(white: 0.52), location: 1)
                ], startPoint: face, endPoint: underside))
                .frame(width: shelf.width, height: shelf.height)
                .shadow(color: .black.opacity(0.62), radius: 1, x: outward, y: side ? 0 : 1)
                .shadow(color: .black.opacity(0.42), radius: 2.5, x: outward, y: side ? 0 : 1)
                .position(x: shelf.midX, y: shelf.midY)
            ForEach(c.tiles.indices, id: \.self) { i in
                card(c.tiles[i], active: c.hoveredIndex == i, down: c.pressedIndex == i)
            }
            if let r = c.addButton {
                card(r, active: c.hoveredControl == .add, down: c.pressedControl == .add, tiny: true)
            }
            if let r = c.settingsButton {
                card(r, active: c.hoveredControl == .settings, down: c.pressedControl == .settings, tiny: true)
            }
            if let r = c.pinButton {
                card(r, active: c.hoveredControl == .pin, down: c.pressedControl == .pin, tiny: true)
            }
        }.frame(width: c.size.width, height: c.size.height)
    }

    private func card(_ tile: CGRect, active: Bool, down: Bool, tiny: Bool = false) -> some View {
        let r = side ? Exhibit.plate(tile, shelf: shelf, right: c.edge == .right) : tile
        let lit = active || down
        let shape = RoundedRectangle(cornerRadius: min(tiny ? 5 : 9, min(r.width,r.height)*0.2), style: .continuous)
        return ZStack(alignment: .topLeading) {
            shape.fill(Color(red: 0.94, green: 0.96, blue: 0.98).opacity(Exhibit.opacity))
                .overlay(shape.strokeBorder(.white.opacity(0.85), lineWidth: 0.8))
                .shadow(color: .black.opacity(0.22), radius: 2, y: 1)
                .frame(width: r.width, height: r.height)
                .position(x: r.midX, y: r.midY)
            Group {
                ZStack {
                    Color(red: 1, green: 0.93, blue: 0.79).opacity(down ? 0.68 : 0.42)
                    Spotlight(lit: lit)
                }
                .frame(width: r.width, height: r.height)
                .clipShape(shape)
                .position(x: r.midX, y: r.midY)

                LinearGradient(colors: [.white.opacity(0), .white, .white, .white.opacity(0)],
                               startPoint: side ? .top : .leading,
                               endPoint: side ? .bottom : .trailing)
                    .frame(width: side ? shelf.width : r.width, height: side ? r.height : shelf.height)
                    .position(x: side ? shelf.midX : r.midX, y: side ? r.midY : shelf.midY)
            }
            .opacity(lit ? 1 : 0)
            .animation(reduce ? nil : .easeInOut(duration: Exhibit.fade), value: lit)
        }.frame(width: c.size.width, height: c.size.height)
    }
}
