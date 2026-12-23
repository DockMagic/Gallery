import DockMagicKit
import SwiftUI

struct ColourFieldSkin: DockSkin {
    let id = "colour-field"
    let name = "Colour Field"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 15, shadow: true) }
    var colors: SkinColors {
        SkinColors(palette: .rosewood, hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 1, green: 0.944, blue: 0.82),
                   secondaryText: Color(red: 1, green: 0.872, blue: 0.74),
                   separator: .clear)
    }
    func background(_ c: SkinContext) -> some View { Field(c: c) }
}

struct Block: Identifiable {
    let id: Int
    let tile: CGRect
    let button: Bool
    let hover: Bool
    let down: Bool
    let side: Bool
    let bar: CGSize

    var extent: CGRect {
        let dx: CGFloat = button ? 2.8 : (side ? 3.5 : 3.8)
        let dy: CGFloat = button ? 2.8 : (side ? 2.4 : 5)
        return tile.insetBy(dx: -dx, dy: -dy).intersection(CGRect(origin: .zero, size: bar))
    }

    var washBounds: CGRect {
        extent.insetBy(dx: -Pigment.padding, dy: -Pigment.padding)
    }

    func breath(_ t: Double) -> CGFloat {
        button ? 0 : 0.44 * sin(t * .pi / 6 + Double(id)*1.41)
    }

    @MainActor func paint(_ coat: Pigment.Coat? = nil) -> CGImage? {
        let base: Pigment.Coat = id.isMultiple(of: 2) ? .rust : .plum
        return Pigment.texture(coat ?? base, size: extent.size,
                               seed: id+32, side: side, button: button,
                               span: Float(min(tile.width, tile.height)))
    }
}

private struct Field: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }

    var blocks: [Block] {
        var result = c.tiles.enumerated().map { index, tile in
            Block(id: index, tile: tile, button: false, hover: c.hoveredIndex == index,
                  down: c.pressedIndex == index, side: side, bar: c.size)
        }
        func add(_ frame: CGRect?, _ hover: Bool, _ down: Bool, _ id: Int) {
            if let frame {
                result.append(Block(id: id, tile: frame, button: true, hover: hover,
                                    down: down, side: side, bar: c.size))
            }
        }
        add(c.pinButton, c.hoveredControl == .pin, c.pressedControl == .pin, -1)
        add(c.addButton, c.hoveredControl == .add, c.pressedControl == .add, -2)
        add(c.settingsButton, c.hoveredControl == .settings, c.pressedControl == .settings, -3)
        return result.filter { !$0.extent.isEmpty }
    }

    var body: some View {
        let pieces = blocks
        let paint = pieces.map { ($0, $0.paint()) }
        ZStack(alignment: .topLeading) {
            Color(red: 0.28, green: 0.04, blue: 0.11)
            if let ground = Pigment.texture(.ground, size: c.size, side: side) {
                Image(decorative: ground, scale: 1).resizable()
            }
            DMAnimation(c, fps: 5) { t in
                Canvas { g, _ in
                    for (block, image) in paint {
                        guard let image else { continue }
                        let b = block.breath(t)
                        let bounds = block.extent.insetBy(dx: b, dy: b)
                        g.draw(Image(decorative: image, scale: 1), in: bounds)
                    }
                }
            }
            ForEach(pieces) { block in
                Ignition(block: block, preview: c.isPreview, visible: c.dockVisible)
                    .frame(width: block.washBounds.width, height: block.washBounds.height)
                    .position(x: block.extent.midX, y: block.extent.midY)
            }
        }.frame(width: c.size.width, height: c.size.height).clipped()
    }
}

struct Bloom: View, Animatable {
    let image: CGImage
    let face: CGImage
    let side: Bool
    let button: Bool
    var heat: CGFloat
    var pressure: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(heat, pressure) }
        set { heat = newValue.first; pressure = newValue.second }
    }

    nonisolated static func inset(heat: CGFloat, pressure: CGFloat) -> CGFloat {
        (1 - heat) * (1 - 0.65 * heat) * 6.8 + pressure * 4
    }

    nonisolated static func front(progress: CGFloat, pressure: CGFloat, length: CGFloat) -> (CGFloat, CGFloat) {
        // Pull the saturated portion back by up to 22 points at either end.
        let retreat = pressure * min(0.54, 44 / max(1, length))
        let reach = min(1.48 - 0.48 * pressure - retreat * 0.5, progress * 2.3)
        let full = min(1 - retreat, max(0, (progress - 0.14) * 1.71))
        return (reach, min(reach, full))
    }

    var body: some View {
        Canvas { g, size in
            let progress = max(heat, pressure * 0.86)
            guard progress > 0 else { return }
            let amount = Self.inset(heat: progress, pressure: pressure) * (button ? 0.37 : 1)
            let bounds = CGRect(origin: .zero, size: size)
            let faceRect = bounds.insetBy(dx: Pigment.padding, dy: Pigment.padding)
            let rect = bounds.insetBy(dx: amount, dy: amount)
            guard rect.width > 0, rect.height > 0 else { return }
            g.draw(Image(decorative: image, scale: 1), in: rect)
            g.draw(Image(decorative: face, scale: 1), in: faceRect)
            // A soft front runs from the middle towards both ends as the
            // entire translucent layer expands across the grain.
            let length = side ? faceRect.height : faceRect.width
            let (reach, full) = Self.front(progress: progress, pressure: pressure, length: length)
            let centre = CGPoint(x: size.width/2, y: size.height/2)
            let x = side ? 0 : centre.x
            let y = side ? centre.y : 0
            let grad = Gradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: .white, location: 0.5 - full/(2*reach)),
                .init(color: .white, location: 0.5 + full/(2*reach)),
                .init(color: .clear, location: 1)
            ])
            g.opacity = min(1, progress * 1.65)
            g.blendMode = .destinationIn
            g.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(grad,
                   startPoint: CGPoint(x: centre.x-x*reach, y: centre.y-y*reach),
                   endPoint: CGPoint(x: centre.x+x*reach, y: centre.y+y*reach)))
        }
    }
}

private struct Ignition: View {
    let block: Block
    let preview: Bool
    let visible: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var heat: CGFloat = 0
    @State private var pressure: CGFloat = 0
    @State private var pushing = false
    @State private var held = false

    var body: some View {
        let fixed = preview || reduced
        let level: CGFloat = preview ? 0.63 : 1
        ZStack {
            if (visible || preview), let image = block.paint(.ember), let face = block.paint(.sienna) {
                Bloom(image: image, face: face, side: block.side, button: block.button,
                      heat: fixed ? (block.hover ? level : 0) : heat,
                      pressure: fixed ? (block.down ? 1 : 0) : pressure)
            }
        }
        .onAppear { sync() }
        .onChange(of: visible) { _,_ in sync() }
        .onChange(of: reduced) { _,_ in sync() }
        .onChange(of: block.hover) { _,on in
            guard visible && !fixed else { return }
            withAnimation(.easeInOut(duration: on ? 2.4 : 1.8)) { heat = on ? 1 : 0 }
        }
        .onChange(of: block.down) { _,on in
            guard visible && !fixed else { return }
            held = on
            if on {
                pushing = true
                withAnimation(.easeOut(duration: 0.2), completionCriteria: .logicallyComplete) {
                    pressure = 1
                } completion: {
                    pushing = false
                    if !held { release() }
                }
            } else if !pushing {
                release()
            }
        }
    }

    private func release() {
        withAnimation(.easeInOut(duration: 0.6)) { pressure = 0 }
    }

    private func sync() {
        heat = visible && block.hover ? 1 : 0
        held = visible && block.down
        pushing = false
        pressure = held ? 1 : 0
    }
}
