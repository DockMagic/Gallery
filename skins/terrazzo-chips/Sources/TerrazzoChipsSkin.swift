import DockMagicKit
import SwiftUI

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8) & 255)/255, blue: Double(n & 255)/255)
}

struct TerrazzoChipsSkin: DockSkin {
    let id = "terrazzo-chips"
    let name = "Terrazzo Chips"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 13) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: ink(0x984410).opacity(0.09),
                   selected: ink(0xeab349).opacity(0.12), text: ink(0x102440),
                   secondaryText: ink(0x2c4059), separator: ink(0x79501d))
    }
    func background(_ c: SkinContext) -> some View { FloorView(c: c) }
}

struct Mix {
    var seed: UInt64 = 234
    mutating func unit() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 40) / 16777216
    }

    struct Stone {
        let x, y, radius: CGFloat
        let color: Int
        let path: Path
    }

    // Work along the bar in fixed sections so extending it preserves existing cuts.
    mutating func scatter(_ size: CGSize, scale: CGFloat, side: Bool) -> [Stone] {
        let length = (side ? size.height : size.width)/scale
        let breadth = (side ? size.width : size.height)/scale
        var result = [Stone]()
        var previous = [Stone]()
        for start in stride(from: CGFloat(-4), through: length+8, by: 64) {
            var local = [Stone]()
            for attempt in 0..<225 {
                let x = start + unit()*64
                let y = unit()*(breadth+4)-2
                let r: CGFloat
                switch attempt {
                case 0..<4: r = 7.3 + 2.1*unit()
                case 4..<110: r = 2.6 + 2.2*unit()
                default: r = 0.55 + 0.91*unit()
                }
                func overlaps(_ other: Stone) -> Bool {
                    let dx = x-other.x, dy = y-other.y
                    let limit = (r+other.radius)*0.86 + 0.18
                    return dx*dx + dy*dy < limit*limit
                }
                if local.contains(where: overlaps) || (x-start < 20 && previous.contains(where: overlaps)) { continue }
                let angle = unit()*2*CGFloat.pi
                let u = cos(angle), v = sin(angle)
                let count = 4+Int(unit()*4)
                let aspect = 0.66+unit()*0.34
                var path = Path()
                for i in 0..<count {
                    let a = (CGFloat(i)+0.48*unit())*2*CGFloat.pi/CGFloat(count)
                    let radius = r*(0.84+0.21*unit())
                    let dx = cos(a)*radius, dy = sin(a)*radius*aspect
                    let along = (x+dx*u-dy*v)*scale
                    let across = (y+dx*v+dy*u)*scale
                    let point = CGPoint(x: side ? across : along, y: side ? along : across)
                    if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                path.closeSubpath()
                local.append(Stone(x:x, y:y, radius:r, color:Int(unit()*8), path:path))
            }
            previous = local
            result += local
        }
        return result
    }
}

struct Inlay {
    var paths = Array(repeating: Path(), count: 8)
    var polished = Array(repeating: Path(), count: 8)
    var reflection = Path()

    init(size: CGSize, scale: CGFloat, side: Bool, focus: CGRect?) {
        var mix = Mix()
        let area = focus?.insetBy(dx: -10, dy: -10)
        for stone in mix.scatter(size, scale: scale, side: side) {
            paths[stone.color].addPath(stone.path)
            if let area, area.intersects(stone.path.boundingRect) {
                polished[stone.color].addPath(stone.path)
                reflection.addPath(stone.path)
            }
        }
    }
}

private struct FloorView: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var scale: CGFloat { min(1.65, max(0.85, (side ? c.size.width : c.size.height)/48)) }
    var focus: CGRect? {
        guard let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
        return c.tiles[i]
    }

    var body: some View {
        let inlay = Inlay(size: c.size, scale: scale, side: side, focus: focus)
        ZStack {
            Canvas { g, size in
                let bar = Path(CGRect(origin: .zero, size: size))
                g.fill(bar, with: .color(ink(0xffedce)))
                let palette = [0xca5939,0x799e80,0xe7a120,0x1a3656,0xe57e56,0x547e69,0xf2b734,0x29425d]
                for (path, color) in zip(inlay.paths, palette) {
                    g.fill(path, with: .color(ink(color)))
                }
                g.fill(bar, with: .color(ink(0xffefda).opacity(0.045)))
                if let r = focus {
                    var gloss = g
                    gloss.clip(to: Path(roundedRect: r.insetBy(dx: -15, dy: -15), cornerRadius: 22))
                    gloss.blendMode = .multiply
                    for (path, color) in zip(inlay.polished, palette) {
                        gloss.fill(path, with: .color(ink(color).opacity(0.54)))
                    }
                }
            }
            if let r = focus {
                DMAnimation(c, fps: 9) { t in
                    Canvas { g, _ in
                        let phase = (1-cos(t*1.45))*0.5
                        let span = (side ? r.height : r.width) + 36
                        let offset = span*(phase-0.5)
                        let x = r.midX + (side ? 0 : offset)
                        let y = r.midY + (side ? offset : 0)
                        let dx: CGFloat = side ? 1.2 : 3.4
                        let dy: CGFloat = side ? 3.4 : 1.2
                        let light = ink(0xffd481)
                        let glint = Gradient(colors: [.clear, light.opacity(0.15), ink(0xffedb2).opacity(0.69), light.opacity(0.15), .clear])
                        g.fill(inlay.reflection, with: .linearGradient(glint,
                            startPoint: CGPoint(x:x-dx,y:y-dy), endPoint: CGPoint(x:x+dx,y:y+dy)))
                    }
                }
            }
            Canvas { g, size in
                for (i,r) in c.tiles.enumerated() {
                    let a = min((side ? 3.5 : 5.6)*scale, min(r.height,r.width)*0.15)
                    let b: CGFloat = side ? 1.7 : 2.1
                    let slab = r.insetBy(dx: side ? a : b, dy: side ? b : a)
                    plate(&g, slab, hot: i == c.hoveredIndex || i == c.pressedIndex, down: i == c.pressedIndex)
                }
                let controls = [c.addButton,c.settingsButton].compactMap { $0 }.reduce(CGRect.null) { $0.union($1) }
                if !controls.isNull {
                    let down = c.pressedControl == .add || c.pressedControl == .settings
                    let hot = c.hoveredControl == .add || c.hoveredControl == .settings
                    plate(&g, controls.insetBy(dx: side ? 2 : -1, dy: side ? -1 : 2), hot: hot || down, down: down)
                }
                for r in [c.pinButton,c.separator].compactMap({$0}) {
                    g.fill(Path(roundedRect:r.insetBy(dx:-1,dy:-1),cornerRadius:6),with:.color(ink(0xfff3dc).opacity(0.89)))
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(LinearGradient(colors:[.white.opacity(0.8),ink(0x643414).opacity(0.48)],startPoint:.top,endPoint:.bottom),lineWidth:1))
    }

    func plate(_ g: inout GraphicsContext, _ r: CGRect, hot: Bool, down: Bool) {
        let width = (side ? (hot ? 2.55 : 1.85) : (hot ? 1.65 : 1.25))*scale
        let radius = min(9*scale, min(r.width,r.height)*0.24)
        func shape(_ d: CGFloat, _ offset: CGFloat = 0) -> Path {
            Path(roundedRect:r.insetBy(dx:-d,dy:-d).offsetBy(dx:0,dy:offset),cornerRadius:radius+d)
        }
        g.fill(shape(width+0.35,0.65),with:.color(ink(0x50250b).opacity(0.36)))
        g.fill(shape(width),with:.color(ink(hot ? 0xe88200 : 0x774316)))
        let brass = hot ? [0xfffcda,0xffdf35,0xffffff,0xffcf05,0xfffdae] : [0xffe796,0xb57828,0xffea9c,0x99601b,0xf8c963]
        g.fill(shape(width*0.8),with:.linearGradient(Gradient(colors:brass.map(ink)),startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)))
        g.fill(shape(width*0.21),with:.color(ink(hot ? 0xffab00 : 0x9b631f)))
        let face = down ? [0xe9cca0,0xffebc8] : hot ? [0xfffef4,0xffe6a1] : [0xfffaec,0xf9eacd]
        g.fill(shape(0),with:.linearGradient(Gradient(colors:face.map(ink)),startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY)))
    }
}
