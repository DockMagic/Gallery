import DockMagicKit
import SwiftUI

struct PaperSlatesSkin: DockSkin {
    let id = "paper-slates"
    let name = "Paper Slates"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .black.opacity(0.06),
                   text: .black, secondaryText: Color(white: 0.23), separator: Color(white: 0.32))
    }

    // Reserve space only on the edge shared with the stylus channel.
    private func frame(_ tile: CGRect, in c: SkinContext) -> CGRect {
        let margin = Refresh.channelMargin
        var safe = CGRect(origin: .zero, size: c.size)
        switch c.edge {
        case .bottom: safe.size.height -= margin
        case .left:
            safe.origin.x += margin
            safe.size.width -= margin
        case .right: safe.size.width -= margin
        }
        let clipped = tile.intersection(safe)
        return clipped.isEmpty ? tile : clipped
    }

    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Housing(c: c)
            ForEach(c.tiles.indices, id: \.self) { i in
                Slate(c: c, rect: frame(c.tiles[i], in: c), active: c.hoveredIndex == i,
                      pressed: c.pressedIndex == i)
            }
        }.frame(width: c.size.width, height: c.size.height)
    }
}

private let paper = Color(red: 0.866, green: 0.888, blue: 0.891)
private let ink = Color(red: 0.16, green: 0.16, blue: 0.14)

private func shape(_ r: CGRect, _ radius: CGFloat) -> Path {
    Path(roundedRect: r, cornerRadius: radius, style: .continuous)
}

private struct Housing: View {
    let c: SkinContext
    var body: some View {
        Canvas { g, size in
            let bounds = CGRect(origin: .zero, size: size)
            let radius = min(10, min(size.width, size.height) * 0.16)
            let outline = shape(bounds, radius)
            g.fill(outline, with: .color(Color(white: 0.28)))
            let body = shape(bounds.insetBy(dx: 0.8, dy: 0.8), radius - 0.8)
            g.fill(body, with: .linearGradient(Gradient(colors: [
                Color(red: 0.84, green: 0.82, blue: 0.78),
                Color(red: 0.76, green: 0.74, blue: 0.70),
                Color(red: 0.70, green: 0.68, blue: 0.64)
            ]), startPoint: .zero, endPoint: c.edge == .bottom ?
                CGPoint(x: 0, y: size.height) : CGPoint(x: size.width, y: 0)))
            g.stroke(body, with: .color(.white.opacity(0.48)), lineWidth: 0.7)

            // Work along the binding, with the screen edge at local y = height.
            g.drawLayer { layer in
                let side = c.edge != .bottom
                let length = side ? size.height : size.width
                let height = side ? size.width : size.height
                if side {
                    layer.translateBy(x: c.edge == .left ? height : 0, y: 0)
                    layer.rotate(by: .degrees(90))
                    if c.edge == .right { layer.scaleBy(x: 1, y: -1) }
                }
                let slot = CGRect(x: radius + 3, y: height - Refresh.channelMargin + 0.45,
                                  width: max(0, length - 2 * radius - 6), height: Refresh.channelWidth)
                let sign: CGFloat = c.edge == .left ? -1 : 1
                layer.fill(shape(slot.offsetBy(dx: 0, dy: sign * 0.85), 2.45),
                           with: .color(Color(white: 0.94)))
                layer.fill(shape(slot, 2.45), with: .color(Color(white: 0.18)))
                let bed = slot.insetBy(dx: 1.1, dy: 0.65).offsetBy(dx: 0, dy: sign * 0.55)
                layer.fill(shape(bed, 1.8), with: .linearGradient(
                    Gradient(colors: [Color(white: 0.36), Color(white: 0.65)]),
                    startPoint: CGPoint(x: 0, y: bed.midY - sign * 1.8),
                    endPoint: CGPoint(x: 0, y: bed.midY + sign * 1.8)))
                let key = CGRect(x: length - 6.3, y: height * 0.25, width: 4.6, height: height * 0.50)
                layer.fill(shape(key.insetBy(dx: -0.9, dy: -1), 2.7), with: .color(ink))
                layer.fill(shape(key, 2), with: .color(Color(red: 0.82, green: 0.27, blue: 0.04)))
                layer.fill(shape(key.insetBy(dx: 0.35, dy: 0.9).offsetBy(dx: -0.2, dy: -0.65), 1.7),
                           with: .color(Color(red: 1, green: 0.47, blue: 0.09)))
            }
            func button(_ frame: CGRect?, _ hot: Bool, _ down: Bool) {
                guard let r = frame else { return }
                let p = shape(r, min(4, r.width * 0.28))
                g.fill(p, with: .color(down ? Color(white: 0.72) : paper.opacity(hot ? 1 : 0.78)))
                g.stroke(p, with: .color(ink.opacity(hot ? 1 : 0.6)), lineWidth: hot ? 1.4 : 0.8)
            }
            button(c.pinButton, c.hoveredControl == .pin, c.pressedControl == .pin)
            button(c.addButton, c.hoveredControl == .add, c.pressedControl == .add)
            button(c.settingsButton, c.hoveredControl == .settings, c.pressedControl == .settings)
        }
    }
}

enum Refresh {
    static let channelWidth: CGFloat = 4.9
    static let channelMargin = channelWidth + 1.95
    static func pitch(_ width: CGFloat, _ height: CGFloat) -> CGFloat {
        min(2.3, min(width, height) * 0.075)
    }
    static let duration = 1.05
    static func progress(_ seconds: Double) -> Double {
        min(1, max(0, (seconds - 0.17) / (duration - 0.17)))
    }
    static func dot(_ position: Int, _ row: Int, alternate: Bool) -> Bool {
        if alternate { return (position + row) % 5 < 2 }
        return position % 2 == row
    }
}

private struct Slate: View {
    let c: SkinContext
    let rect: CGRect
    let active: Bool
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var start: Date?

    var body: some View {
        Group {
            if let start, !reduce {
                DMAnimation(c, fps: 12) { _ in
                    surface(Refresh.progress(Date().timeIntervalSince(start)))
                }
            } else {
                surface(1)
            }
        }
        .frame(width: rect.width, height: rect.height)
        .position(x: rect.midX, y: rect.midY)
        .onChange(of: active) { _, _ in start = reduce ? nil : Date() }
        .task(id: start) {
            guard start != nil else { return }
            do { try await Task.sleep(for: .seconds(Refresh.duration)) }
            catch { return }
            start = nil
        }
    }

    private func surface(_ progress: Double) -> some View {
        Canvas { g, size in
            guard size.width > 3, size.height > 3 else { return }
            let r = CGRect(x: 0, y: 0, width: size.width, height: size.height - 0.9)
            let radius = min(6, min(size.width, size.height) * 0.13)
            let rim = shape(r, radius)
            g.fill(shape(r.offsetBy(dx: 0, dy: 0.95), radius), with: .color(.white.opacity(0.95)))
            g.fill(rim, with: .color(ink))
            let face = r.insetBy(dx: 0.85, dy: 0.75)
            let field = shape(face, radius - 0.85)
            g.fill(field, with: .color(pressed ? Color(white: 0.83) : paper))
            g.clip(to: field)
            // Shade only the inside of the top and left walls.
            for shift: CGFloat in [1.95, 1.35, 0.7] {
                var shade = Path(face)
                shade.addPath(shape(face.offsetBy(dx: shift, dy: shift), radius - 0.85))
                g.fill(shade, with: .color(.black.opacity(0.28)), style: FillStyle(eoFill: true))
            }
            if c.edge != .bottom {
                g.translateBy(x: size.width, y: 0)
                g.rotate(by: .degrees(90))
            }
            let box = c.edge == .bottom ? face : CGRect(x: face.minY, y: face.minX,
                                                        width: face.height, height: face.width)
            let pitch = Refresh.pitch(box.width, box.height)
            let depth = 2 * pitch
            let inner = box.insetBy(dx: depth, dy: depth)
            var ring = Path(box)
            ring.addPath(shape(inner, max(1, radius - depth)))
            g.clip(to: ring, style: FillStyle(eoFill: true))
            let columns = max(1, Int((box.width / pitch).rounded()))
            let rows = max(1, Int((box.height / pitch).rounded()))
            let dx = box.width / CGFloat(columns)
            let dy = box.height / CGFloat(rows)
            let split = Int(Double(columns) * progress)
            // The unwritten end retains the negative of the previous pattern.
            let wipe = CGRect(x: box.minX + CGFloat(split) * dx, y: box.minY,
                              width: CGFloat(columns - split) * dx, height: box.height)
            if split < columns {
                let grey = 0.34 + min(0.30, progress * 2)
                g.fill(Path(wipe), with: .color(Color(white: grey)))
            }
            if pressed { g.fill(Path(box), with: .color(ink)) }
            var black = Path()
            var white = Path()
            for x in 0..<columns {
                let end = min(x, columns - 1 - x)
                let inverted = x >= split
                let alternate = inverted ? !active : active
                func pixel(_ y: Int) {
                    let side = min(y, rows - 1 - y)
                    let row = min(end, side)
                    guard Refresh.dot(end < side ? y : x, row, alternate: alternate) else { return }
                    let scale: CGFloat = alternate ? 1 : 0.88
                    let cell = CGRect(x: box.minX + CGFloat(x) * dx, y: box.minY + CGFloat(y) * dy,
                                      width: dx, height: dy)
                    let dot = cell.insetBy(dx: dx * (1 - scale) / 2, dy: dy * (1 - scale) / 2)
                    if inverted || pressed { white.addRect(dot) } else { black.addRect(dot) }
                }
                if end < 2 {
                    for y in 0..<rows { pixel(y) }
                } else {
                    for y in 0..<2 { pixel(y); pixel(rows - 1 - y) }
                }
            }
            g.fill(black, with: .color(ink.opacity(active ? 1 : 0.59)))
            g.fill(white, with: .color(paper))
        }
    }
}
