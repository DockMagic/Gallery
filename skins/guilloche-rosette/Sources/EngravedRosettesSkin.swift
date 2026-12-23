import DockMagicKit
import SwiftUI

struct EngravedRosettesSkin: DockSkin {
    let id = "engraved-rosettes"
    let name = "Engraved Rosettes"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 8) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Ink.dark.opacity(0.055),
                   text: Ink.text, secondaryText: Ink.secondary, separator: Ink.dark.opacity(0.75))
    }
    func background(_ c: SkinContext) -> some View { Engraving(c: c) }
}

enum Ink {
    static let text = Color(red: 0.015, green: 0.175, blue: 0.174)
    static let secondary = Color(red: 0.065, green: 0.292, blue: 0.275)
    static let dark = Color(red: 0.005, green: 0.235, blue: 0.233)
    static let teal = Color(red: 0.025, green: 0.405, blue: 0.374)
    static let jade = Color(red: 0.12, green: 0.565, blue: 0.51)
    static let cream = Color(red: 1, green: 0.976, blue: 0.881)
    static let light = Color(red: 1, green: 1, blue: 0.943)
}

struct Engraving: View {
    let c: SkinContext
    var body: some View {
        let side = c.edge != .bottom
        let paper = Paper(length: side ? c.size.height : c.size.width,
                          breadth: side ? c.size.width : c.size.height)
        let active = c.pressedIndex ?? c.hoveredIndex
        ZStack {
            Canvas { g, _ in
                paper.orient(&g, side)
                paper.printBase(&g)
            }
            MovingLines(c: c, side: side, paper: paper)
            Canvas { g, _ in
                // The same engraving runs under the controls with less ink.
                for rect in [c.pinButton, c.addButton, c.settingsButton].compactMap({ $0 }) {
                    let center = CGPoint(x: rect.midX, y: rect.midY)
                    let pale = Color(red: 0.78, green: 0.95, blue: 0.865)
                    let radius = max(rect.width, rect.height) * 0.82
                    g.fill(Path(rect.insetBy(dx: -radius, dy: -radius)), with: .radialGradient(
                        Gradient(colors: [pale.opacity(0.64), pale.opacity(0)]),
                        center: center, startRadius: radius * 0.34, endRadius: radius))
                }
                var border = g
                paper.orient(&border, side)
                paper.teeth(&border)
                for (i, f) in c.tiles.enumerated() where i != active {
                    Cartouche(f, side: side, index: i).draw(&g, phase: 0, hover: false, press: false)
                }
            }
            if let i = active, c.tiles.indices.contains(i) {
                let frame = c.tiles[i]
                let tile = Cartouche(frame, side: side, index: i)
                DMAnimation(c, fps: 12) { time in
                    Canvas { g, _ in
                        g.translateBy(x: 3 - frame.minX, y: 3 - frame.minY)
                        let phase = Cartouche.phase(time, preview: c.isPreview)
                        tile.draw(&g, phase: phase, hover: true, press: c.pressedIndex == i)
                    }
                }
                .frame(width: frame.width + 6, height: frame.height + 6)
                .position(tile.center)
            }
        }
        .clipped()
    }
}

struct MovingLines: View {
    let c: SkinContext
    let side: Bool
    let paper: Paper
    var body: some View {
        // Slide the entire printed sheet. Its paths don't change between frames.
        let sheet = Canvas { g, _ in
            paper.orient(&g, side)
            g.translateBy(x: 18, y: 0)
            g.stroke(paper.waves(moving: true), with: .color(Ink.teal.opacity(0.63)), lineWidth: 0.57)
        }
        .frame(width: c.size.width + (side ? 0 : 36), height: c.size.height + (side ? 36 : 0))
        DMAnimation(c, fps: 6) { t in
            let offset = Paper.drift(t)
            sheet.offset(x: side ? 0 : offset, y: side ? offset : 0)
        }
        .frame(width: c.size.width, height: c.size.height)
    }
}
