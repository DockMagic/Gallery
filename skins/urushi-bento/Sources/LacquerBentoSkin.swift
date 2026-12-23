import DockMagicKit
import SwiftUI

struct LacquerBentoSkin: DockSkin {
    let id = "lacquer-bento"
    let name = "Lacquer Bento"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: lacquer(0xFFF1D7), secondaryText: lacquer(0xE6CDAA),
                   separator: lacquer(0xCD7151))
    }

    func background(_ c: SkinContext) -> some View { BentoTray(c: c) }
}

private struct BentoTray: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }

    var body: some View {
        Canvas { g, size in
            Urushi.box(&g, size, side, c.tiles)
            if let r = c.addButton {
                Urushi.seat(&g, r, c.hoveredControl == .add, c.pressedControl == .add)
            }
            if let r = c.settingsButton {
                Urushi.seat(&g, r, c.hoveredControl == .settings, c.pressedControl == .settings)
            }
            if let r = c.pinButton {
                Urushi.seat(&g, r, c.hoveredControl == .pin, c.pressedControl == .pin)
            }
        }
        .overlay(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                ForEach(c.tiles.indices, id: \.self) { i in
                    let rect = c.tiles[i]
                    let down = c.pressedIndex == i && c.dockVisible
                    let over = (c.hoveredIndex == i && c.dockVisible) || down
                    let well = Well(rect: rect, side: side)
                    if c.isPreview || reduced || !c.dockVisible {
                        Compartment(well: well, lift: over ? 1 : 0, pressure: down ? 1 : 0,
                                    gold: over ? 1 : 0, shine: over ? 0.5 : 0)
                    } else {
                        Travel(target: down, motion: .easeInOut(duration: down ? 0.1 : 0.2)) { pressure in
                            Travel(target: over, motion: .easeInOut(duration: over ? 0.4 : 0.35)) { lift in
                                Travel(target: over, motion: .easeInOut(duration: over ? 0.6 : 0.3)) { gold in
                                    Travel(target: over, motion: over ? .linear(duration: 1.4) : nil) { shine in
                                        Compartment(well: well, lift: lift, pressure: pressure,
                                                    gold: gold, shine: shine)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }
}

// Each property has a separate transaction so a click doesn't restart the reflection.
private struct Travel<Content: View>: View {
    let target: Bool
    let motion: Animation?
    let content: (CGFloat) -> Content
    var body: some View {
        Track(animatableData: target ? 1 : 0, content: content)
            .animation(motion, value: target)
    }

    struct Track: View, Animatable {
        var animatableData: CGFloat
        let content: (CGFloat) -> Content
        var body: some View { content(animatableData) }
    }
}

private struct Compartment: View {
    let well: Well
    let lift, pressure, gold, shine: CGFloat
    var body: some View {
        Canvas { g, _ in
            g.translateBy(x: -well.canvas.minX, y: -well.canvas.minY)
            Urushi.wall(&g, well, lift, pressure, gold, shine)
        }
        .frame(width: well.canvas.width, height: well.canvas.height)
        .offset(x: well.canvas.minX, y: well.canvas.minY)
    }
}

struct Well {
    let rect: CGRect
    let side: Bool
    var canvas: CGRect { rect.insetBy(dx: -8, dy: -8) }
    var scale: CGFloat { min(1.28, (side ? rect.width / 71 : rect.height / 65)) }
    var narrow: Bool { side ? rect.height < 0.9 * rect.width : rect.width < 1.22 * rect.height }
    var radius: CGFloat { min(18 * scale, min(rect.width, rect.height) * 0.29) }
    var floor: CGRect {
        // Reserve the gauge plus eight points of black all round, borrowing
        // from the shared divider when the slot is shallower than the gauge.
        if narrow {
            let diameter = min(rect.width, rect.height) * (side ? 0.76 : 0.73)
            let room = diameter / 2 + 8
            return rect.insetBy(dx: min(side ? 4 * scale : 0.6, rect.width / 2 - room),
                                dy: min(side ? -2 : 0.5, rect.height / 2 - room))
        }
        return rect.insetBy(dx: side ? 4 * scale : -0.75, dy: (side ? 5.9 : 5.6) * scale)
    }
    private var top: CGFloat {
        narrow ? min(floor.minY - rect.minY - 0.8, side ? -2.75 : -0.7) : 1.6
    }
    private var headroom: CGFloat { narrow ? max(0, top + 4.35) : 5 }

    // The tangent where each rounded shoulder meets its side travels 5 pt.
    // Tighten the bend to take up any travel the centre can't accommodate.
    func bend(_ lift: CGFloat, _ pressure: CGFloat) -> CGFloat {
        radius + (5 - headroom) * (1 - max(0, lift - 0.6 * pressure))
    }
    func rim(_ lift: CGFloat, _ pressure: CGFloat) -> CGRect {
        let travel = max(0, lift - 0.6 * pressure)
        let y = top - headroom * travel
        let x: CGFloat = side ? -0.3 - 1.25 * travel : -3 - 1.35 * travel
        let base = narrow ? max(1.75, floor.maxY - rect.maxY + 0.8) : (side ? -1.6 : 0)
        return CGRect(x: rect.minX + x, y: rect.minY + y, width: rect.width - 2*x,
                      height: rect.height + base - y - (narrow ? 0 : 1.3 * travel))
    }
}
