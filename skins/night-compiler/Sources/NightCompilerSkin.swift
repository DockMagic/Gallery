import DockMagicKit
import SwiftUI

struct NightCompilerSkin: DockSkin {
    let id = "night-compiler"
    let name = "Night Compiler"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    var colors: SkinColors {
        SkinColors(palette: .graphite, hover: .white.opacity(0.045),
                   pressed: .white.opacity(0.085), selected: .white.opacity(0.09),
                   text: .white, secondaryText: Color(white: 0.81), separator: .white.opacity(0.21))
    }

    func background(_ c: SkinContext) -> some View {
        EditorStrip(c: c)
    }
}

enum EditorInk {
    static let tokens = [Color(red: 0.76, green: 0.59, blue: 1),
                         Color(red: 1, green: 0.65, blue: 0.39),
                         Color(red: 0.55, green: 0.83, blue: 0.59),
                         Color(red: 0.41, green: 0.72, blue: 1)]
    static func blink(_ time: Double) -> Double {
        0.71 + 0.29 * cos(time * .pi)
    }

    static func band(_ r: CGRect, _ size: CGSize, side: Bool) -> CGRect {
        side ? CGRect(x: 0, y: r.minY - 1, width: size.width, height: r.height + 2)
             : CGRect(x: r.minX - 1, y: 0, width: r.width + 2, height: size.height)
    }

    static func cursor(_ preferred: CGPoint, _ size: CGSize, _ frames: [CGRect],
                       _ gaps: [ClosedRange<CGFloat>], side: Bool) -> CGRect {
        let bounds = CGRect(origin: .zero, size: size)
        func fits(_ rect: CGRect) -> Bool {
            bounds.contains(rect) && !frames.contains { $0.intersects(rect) }
        }
        let rect = CGRect(x: preferred.x - 0.9, y: preferred.y - 5, width: 1.8, height: 10)
        if fits(rect) { return rect }
        for gap in gaps.reversed() {
            let mid = (gap.lowerBound + gap.upperBound)/2
            let fallback = side
                ? CGRect(x: size.width - 6, y: gap.lowerBound + 0.25, width: 1.5, height: min(9, gap.upperBound - gap.lowerBound - 0.5))
                : CGRect(x: mid - 0.75, y: size.height/2 - 5, width: 1.5, height: 10)
            if fits(fallback) { return fallback }
        }
        return .zero
    }

    static func gaps(_ frames: [CGRect], side: Bool, length: CGFloat) -> [ClosedRange<CGFloat>] {
        var end: CGFloat = 0
        var result: [ClosedRange<CGFloat>] = []
        for r in frames.sorted(by: { side ? $0.minY < $1.minY : $0.minX < $1.minX }) {
            let start = min(length, side ? r.minY : r.minX)
            if start - end >= 3 { result.append(end...start) }
            end = max(end, side ? r.maxY : r.maxX)
        }
        if length - end >= 3 { result.append(end...length) }
        return result
    }
}

struct EditorStrip: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var frames: [CGRect] { c.occupied + [c.separator].compactMap { $0 } }

    var body: some View {
        let size = c.size
        let w = size.width
        let h = size.height
        let gaps = EditorInk.gaps(frames, side: side, length: side ? h : w)
        let preferred = side ? CGPoint(x: w * 0.23, y: c.pinButton?.midY ?? 7)
                         : CGPoint(x: c.addButton.map { $0.minX - 5 } ?? w - 5, y: h * 0.5)
        let cursor = EditorInk.cursor(preferred, size, frames, gaps, side: side)
        let caret = CGPoint(x: cursor.midX, y: cursor.midY)
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(red: 0.161, green: 0.169, blue: 0.196),
                                    Color(red: 0.113, green: 0.121, blue: 0.144)],
                           startPoint: .top, endPoint: .bottom)
            Canvas { g, _ in
                func dash(_ x: CGFloat, _ y: CGFloat, _ length: CGFloat, _ height: CGFloat, _ color: Color) {
                    let rect = CGRect(x: x, y: y, width: length, height: height)
                    g.fill(Path(roundedRect: rect, cornerRadius: min(length,height)/2), with: .color(color))
                }
                func number(_ i: Int, _ x: CGFloat, _ y: CGFloat, _ font: CGFloat) {
                    let label = Text(String(i % 10)).font(.system(size: font, weight: .medium, design: .monospaced))
                    g.draw(label.foregroundColor(Color(white: 0.65)), at: CGPoint(x: x, y: y))
                }
                if let index = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(index) {
                    let r = EditorInk.band(c.tiles[index], size, side: side)
                    g.fill(Path(roundedRect: r, cornerRadius: 5), with: .color(.white.opacity(0.09)))
                    let accent = EditorInk.tokens[0].opacity(0.85)
                    if side { dash(0.25, r.minY + 4, 1.5, r.height - 8, accent) }
                    else { dash(r.minX + 4, 0.5, r.width - 8, 1.5, accent) }
                }
                let gutter = min(side ? 2 : 8, frames.map(\.minX).min() ?? 0)
                if gutter > 1 {
                    g.fill(Path(CGRect(x: 0, y: 0, width: gutter, height: h)), with: .color(.black.opacity(0.22)))
                    dash(gutter - 0.5, 0, 0.5, h, .white.opacity(0.18))
                }
                if !side && gutter >= 5 {
                    let count = max(1, Int((h - 8) / 9))
                    for row in 0..<count {
                        number(row + 1, gutter/2, h/2 + (CGFloat(row) - CGFloat(count-1)/2)*9, 6)
                    }
                }
                for (i, gap) in gaps.enumerated() {
                    let a = gap.lowerBound
                    let b = gap.upperBound
                    let mid = (a + b)/2
                    guard a > 0 && b < (side ? h : w) else { continue }
                    if side {
                        if let divider = c.separator, a >= divider.maxY { continue }
                        number(i, 5, mid, min(5, b-a))
                        var x: CGFloat = i % 3 == 1 ? 15 : 10
                        for j in 0..<(i % 2 + 2) {
                            let len = CGFloat([9, 5, 12, 6][(i+j)%4])
                            if x + len > w - 8 { break }
                            dash(x, mid - 0.9, len, 1.8, EditorInk.tokens[(i+j)%4].opacity(0.78))
                            x += len + 2
                        }
                    } else if !gap.contains(caret.x) {
                        let width = min(6, b-a-1)
                        for j in 0..<(i % 2 + 2) {
                            let y = h * (i % 3 == 0 ? 0.52 : 0.25) + CGFloat(j)*4
                            let len = j == 1 ? width * 0.6 : width
                            dash(mid - width/2, y, len, 2, EditorInk.tokens[(i+j)%4].opacity(0.8))
                        }
                    }
                }
            }
            if !cursor.isEmpty {
                DMAnimation(c, fps: 6) { t in
                    Capsule().fill(.white.opacity(EditorInk.blink(t)))
                        .frame(width: cursor.width, height: cursor.height)
                        .position(caret)
                }
            }
        }
    }
}
