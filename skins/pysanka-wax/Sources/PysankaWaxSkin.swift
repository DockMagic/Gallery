import DockMagicKit
import SwiftUI

struct PysankaWaxSkin: DockSkin {
    let id = "pysanka-wax"
    let name = "Pysanka Wax"

    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: ink(0x91310E, 0.07), text: ink(0x35190F),
                   secondaryText: ink(0x65341A), separator: ink(0xF4B243))
    }

    func background(_ c: SkinContext) -> some View { PaintedShell(c: c) }
}

func ink(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: alpha)
}

let wax = ink(0xFFF1CA)
let soot = ink(0x170E10)
let poppy = ink(0xC71F0C)
let yolk = ink(0xFFB50D)

func oval(_ r: CGRect, _ radius: CGFloat) -> Path {
    Path(roundedRect: r, cornerRadius: max(0, min(radius, r.width / 2, r.height / 2)), style: .circular)
}

func wash(_ r: CGRect, _ colors: [Color]) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x:r.midX, y:r.minY),
                    endPoint: CGPoint(x:r.midX, y:r.maxY))
}

// Work along the length of the bar on all three edges.
struct ShellLayout {
    let side: Bool
    let length: CGFloat
    let breadth: CGFloat
    var scale: CGFloat { min(1.7, max(0.8, breadth / 48)) }
    var bounds: CGRect { CGRect(x:0, y:0, width:length, height:breadth) }
    var shape: Path { oval(bounds, breadth * 0.415) }

    init(_ size: CGSize, side: Bool) {
        self.side = side
        breadth = side ? size.width : size.height
        length = side ? size.height : size.width
    }

    func orient(_ frame: CGRect) -> CGRect {
        guard side else { return frame }
        return CGRect(x: frame.minY, y: breadth - frame.maxX, width: frame.height, height: frame.width)
    }

    func rotate(_ g: inout GraphicsContext) {
        if side {
            g.translateBy(x:breadth, y:0)
            g.rotate(by:.degrees(90))
        }
    }

    func plate(_ tile: CGRect) -> Plate {
        let x = side ? 0.95 : 1.45
        let margin = min(tile.minY, breadth - tile.maxY)
        let y = min(5, max(0, margin - (side ? 0.40 : 1.05)))
        let outer = tile.insetBy(dx:-x, dy:-y)
        let clear = tile.insetBy(dx:min(side ? 3.85 : 2.65, tile.width * 0.1), dy:min(side ? 4.0 : 3.60, tile.height * 0.11))
        return Plate(frame:outer, reserve:clear, radius:min(9 * scale, min(outer.width, outer.height) * 0.27))
    }
}

private struct PaintedShell: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced

    var body: some View {
        let bar = ShellLayout(c.size, side: c.edge != .bottom)
        let still = reduced || !c.dockVisible
        ZStack(alignment:.topLeading) {
            Canvas { g, _ in
                bar.rotate(&g)
                g.clip(to:bar.shape)
                g.fill(bar.shape, with:wash(bar.bounds, [soot, ink(0xA73413), ink(0x4C130E), ink(0x10090A)]))
                bar.border(&g)
                for frame in c.tiles where !frame.isEmpty {
                    bar.plate(bar.orient(frame)).paint(&g)
                }
                let tools = [c.addButton, c.settingsButton].compactMap { $0 }.map(bar.orient)
                if let last = tools.map({ $0.minX }).min() {
                    bar.cap(&g, start:last - (bar.side ? 5 : 10), end:bar.length - 4)
                }
                if let pin = c.pinButton {
                    bar.cap(&g, start:2.8, end:bar.orient(pin).maxX + 0.55)
                }
                for (id, frame) in [(SkinControl.add, c.addButton), (.settings, c.settingsButton), (.pin, c.pinButton)] {
                    if let frame, c.hoveredControl == id || c.pressedControl == id {
                        let pressed = c.pressedControl == id
                        g.fill(oval(bar.orient(frame), 5), with:.color(pressed ? ink(0xE27413,0.46) : ink(0xFFB31B,0.36)))
                    }
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let frame = c.tiles[i]
                let active = !frame.isEmpty && (c.hoveredIndex == i || c.pressedIndex == i) && c.dockVisible
                let pressed = c.pressedIndex == i
                let plate = bar.plate(bar.orient(frame))
                // Keep the last bath in place until the overlay has faded out.
                let soak = active ? Animation.linear(duration:1.48) : Animation.linear(duration:0.01).delay(0.36)
                Dye(plate:plate, side:bar.side, phase:active ? 1 : 0, pressed:pressed)
                    .frame(width:bar.side ? plate.frame.height : plate.frame.width,
                           height:bar.side ? plate.frame.width : plate.frame.height)
                    .position(x:frame.midX, y:frame.midY)
                    .animation(still ? nil : soak, value:active)
                    .opacity(active ? 1 : 0)
                    .animation(still ? nil : .easeOut(duration:active ? 0.08 : 0.36), value:active)
            }
            DMAnimation(c, fps:8) { t in
                Canvas { g, _ in
                    bar.rotate(&g)
                    let w = min(bar.length * 0.35, bar.breadth * 3.7)
                    let center = bar.highlight(t)
                    let shine = Gradient(colors:[.clear, .white.opacity(0.05), .white.opacity(0.21), .white.opacity(0.05), .clear])
                    let strip = CGRect(x:center-w-20,y:0,width:w*2+40,height:bar.breadth)
                    g.fill(Path(strip), with:.linearGradient(shine, startPoint:CGPoint(x:center-w,y:0),
                                                              endPoint:CGPoint(x:center+w,y:0.26*bar.breadth)))
                }
            }
        }
        .frame(width:c.size.width, height:c.size.height)
        .clipShape(RoundedRectangle(cornerRadius:bar.breadth * 0.415, style:.circular))
    }
}

extension ShellLayout {
    func highlight(_ seconds: Double) -> CGFloat {
        CGFloat(0.5 - 0.55 * cos(seconds * .pi / 17)) * length
    }

    func border(_ g: inout GraphicsContext) {
        let depth = 6.6 * scale
        for _ in 0..<2 {
            let band = CGRect(x:0,y:0,width:length,height:depth)
            g.fill(Path(band), with:wash(band,[ink(0x601009),poppy,ink(0xAE1309),soot]))
            g.stroke(wave(length:length, depth:depth), with:.color(wax), lineWidth:1.22)
            g.translateBy(x:length, y:breadth)
            g.rotate(by:.degrees(180))
        }
        g.stroke(shape, with:wash(bounds,[wax, .clear, ink(0x090507)]), lineWidth:1.6)
    }

    func cap(_ g: inout GraphicsContext, start: CGFloat, end: CGFloat) {
        let barInset = side ? 6.5 * scale : 3.4
        let r = CGRect(x:start,y:barInset,width:end-start,height:breadth-2*barInset)
        let path = oval(r, min(r.width/2, r.height*0.43))
        g.stroke(path, with:.color(soot), lineWidth:3)
        g.stroke(path, with:.color(yolk), lineWidth:1.6)
        g.fill(path, with:wash(r,[ink(0xFFE2A5),ink(0xFFFAE9),ink(0xFFF3D6),ink(0xF4CE91)]))
    }
}

func wave(length: CGFloat, depth: CGFloat) -> Path {
    let n = max(1, Int((length / (depth * 2.7)).rounded()))
    var line = Path()
    line.move(to:CGPoint(x:0,y:depth/2))
    let step = length / CGFloat(n * 2)
    for j in 0..<(n * 2) {
        let x = CGFloat(j) * step
        let y = j.isMultiple(of:2) ? depth * 0.025 : depth * 0.975
        line.addCurve(to:CGPoint(x:x+step,y:depth/2), control1:CGPoint(x:x+step*0.35,y:y),
                      control2:CGPoint(x:x+step*0.65,y:y))
    }
    return line
}
