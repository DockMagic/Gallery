import DockMagicKit
import SwiftUI

struct GreenLedgerSkin: DockSkin {
    let id = "green-ledger"
    let name = "Green Ledger"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5, shadow: false) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: Color.orange.opacity(0.12),
                   selected: Color.green.opacity(0.09), text: Ledger.ink,
                   secondaryText: Ledger.secondary, separator: Ledger.ink.opacity(0.55))
    }

    func background(_ c: SkinContext) -> some View { LedgerPage(c: c) }
}

enum Ledger {
    static let ink = Color(red: 0.065, green: 0.14, blue: 0.13)
    static let secondary = Color(red: 0.19, green: 0.26, blue: 0.24)
    static let yellow = Color(red: 1, green: 0.87, blue: 0.04)
    static let duration = 0.32

    static func binding(_ length: CGFloat, ranges: [CGRect]) -> CGFloat {
        let clearance = ranges.reduce(length / 2) { min($0, $1.minX, length - $1.maxX) }
        return max(0, min(13, clearance))
    }
}

// A broad chisel nib leaves a slanted end and uneven, overlapping edges.
struct Marker: Shape {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width * min(1, max(0, progress))
        guard w > 0 else { return p }
        let bevel = min(w * 0.16, rect.height * 0.19)
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x, y: rect.minY + y * rect.height)
        }
        p.move(to: point(bevel, 0.09))
        p.addQuadCurve(to: point(w, 0.03), control: point(w * 0.57, 0.12))
        p.addLine(to: point(w - bevel * 0.3, 0.45))
        p.addLine(to: point(w - bevel * 0.53, 0.49))
        p.addLine(to: point(w - bevel, 0.9))
        p.addQuadCurve(to: point(0, 0.97), control: point(w * 0.4, 0.91))
        p.addLine(to: point(bevel * 0.16, 0.68))
        p.addLine(to: point(bevel * 0.38, 0.64))
        p.closeSubpath()
        return p
    }
}

struct LedgerPage: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let w = size.width, h = size.height
                let side = c.edge != .bottom
                let length = side ? h : w
                let breadth = side ? w : h
                let frames = c.occupied + [c.separator].compactMap { $0 }
                let ranges = frames.map { side ? CGRect(x: $0.minY, y: 0, width: $0.height, height: w) : $0 }
                let cap = Ledger.binding(length, ranges: ranges)
                let paper = Color(red: 1, green: 0.971, blue: 0.866)
                let blue = Color(red: 0.13, green: 0.4, blue: 0.67)
                let red = Color(red: 0.77, green: 0.15, blue: 0.12)
                func fill(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: Color) {
                    g.fill(Path(CGRect(x: x, y: y, width: width, height: height)), with: .color(color))
                }
                fill(0, 0, w, h, paper)
                let row = min(20, max(10, breadth / 4))
                for i in 0...Int(h / row) {
                    let y = CGFloat(i) * row
                    if i.isMultiple(of: 2) { fill(0, y, w, row, Color(red: 0.3, green: 0.65, blue: 0.44).opacity(0.23)) }
                    fill(0, y, w, 0.6, Ledger.ink.opacity(0.21))
                }
                let margin = side ? w * 0.18 : cap + 10
                let pitch = side ? w * 0.31 : max(33, breadth * 0.81)
                for i in 1...max(1, Int(w / pitch)) {
                    let x = margin + CGFloat(i) * pitch
                    fill(x, 0, 0.85, h, blue.opacity(0.49))
                    if !side { fill(x - pitch * 0.26, 0, 0.65, h, blue.opacity(0.32)) }
                }
                for x in [margin, margin + 3] { fill(x, 0, 1, h, red.opacity(0.73)) }
                for r in c.occupied {
                    g.fill(Path(roundedRect: r, cornerRadius: 5), with: .color(paper.opacity(0.54)))
                }
                for i in 0..<4 {
                    fill(0, h - CGFloat(i+1), w, 1, Color.brown.opacity(0.045 * Double(4-i)))
                }
                // Only the fabric follows the ends. The printed grid always stays upright.
                for far in [false, true] {
                    func strip(_ u: CGFloat, _ v: CGFloat, _ a: CGFloat, _ b: CGFloat, _ color: Color) {
                        let pos = far ? length - u - a : u
                        if side { fill(v, pos, b, a, color) }
                        else { fill(pos, v, a, b, color) }
                    }
                    strip(0, 0, cap, breadth, Ledger.ink)
                    if cap >= 3 {
                        strip(cap - 1, 0, 1, breadth, .black.opacity(0.42))
                        strip(0, 0, 1, breadth, .white.opacity(0.13))
                        for y in stride(from: CGFloat(0), to: breadth, by: 2) {
                            strip(0, y, cap, 0.7, .white.opacity(0.12))
                        }
                        for y in stride(from: CGFloat(4), through: breadth - 7, by: 7) {
                            strip(floor(cap * 0.53), y, 1, 4, paper.opacity(0.83))
                        }
                    }
                }
            }
            ForEach(c.tiles.indices, id: \.self) { index in
                let r = c.tiles[index]
                let active = (c.pressedIndex ?? c.hoveredIndex) == index
                ZStack {
                    Marker(progress: active ? 1 : 0).fill(Ledger.yellow.opacity(0.8))
                    Marker(progress: active ? 1 : 0).fill(Ledger.yellow.opacity(0.55))
                        .scaleEffect(x: 0.97, y: 0.88, anchor: .bottomLeading)
                }
                .frame(width: r.width, height: r.height)
                .position(x: r.midX, y: r.midY)
                .animation(active && !reduce ? .easeInOut(duration: Ledger.duration) : nil, value: active)
            }
            ForEach([c.addButton, c.settingsButton, c.pinButton].indices, id: \.self) { i in
                if let r = [c.addButton, c.settingsButton, c.pinButton][i],
                   c.hoveredControl == [.add, .settings, .pin][i] {
                    Marker(progress: 1).fill(Ledger.yellow.opacity(0.8))
                        .frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY)
                }
            }
        }
    }
}
