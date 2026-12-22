import DockMagicKit
import SwiftUI

struct CardTableSkin: DockSkin {
    let id = "card-table"
    let name = "Card Table"
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .white.opacity(0.04), pressed: .black.opacity(0.16),
                   selected: .white.opacity(0.09), text: .white, secondaryText: .white.opacity(0.91),
                   separator: ivory.opacity(0.75))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    func background(_ c: SkinContext) -> some View { Table(c: c) }
}

private let ivory = Color(red: 1, green: 0.94, blue: 0.77)
private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

enum Deal {
    static func lamp(_ time: Double) -> Double {
        0.5 + 0.28 * sin(time * .pi / 48)
    }

    // Leave the content inset intact. Adjacent rounded plate corners form a pocket.
    static func plate(_ tile: CGRect) -> CGRect {
        tile.insetBy(dx: 3, dy: 3)
    }

    static func pockets(_ tiles: [CGRect], size: CGSize, side: Bool, left: Bool,
                        blocked: [CGRect]) -> [CGRect] {
        var boxes: [CGRect] = []
        let breadth = side ? size.width : size.height
        for i in stride(from: 0, to: tiles.count-1, by: 2) {
            let a = tiles[i], b = tiles[i+1]
            let start = side ? a.maxY : a.maxX
            let end = side ? b.minY : b.minX
            let middle = (start+end)/2
            let d = min(18, breadth*0.32, (end-start+7.8)/(side ? 0.80 : 1))
            guard d >= 10 else { continue }
            let h = d*0.80
            let x = side ? (left ? 3 : breadth-d-3) : middle-d/2
            let y = side ? middle-h/2 : breadth-h-3
            let r = CGRect(x:x,y:y,width:d,height:h)
            if CGRect(origin:.zero,size:size).contains(r),
               !blocked.contains(where: { $0.intersects(r) }),
               !tiles.contains(where: { $0.insetBy(dx:4,dy:4).intersects(r) }) {
                boxes.append(r)
            }
        }
        return boxes
    }

    static func card(_ tile: CGRect, size: CGSize, side: Bool, left: Bool,
                     next: CGFloat) -> CGRect {
        let breadth = side ? size.width : size.height
        let h = min(62, breadth-5, side ? tile.height-1 : tile.width*1.35)
        let w = h*0.71
        let gap = max(0,min(9,next-(side ? tile.maxY : tile.maxX)+2))
        let x = side ? (left ? breadth-w-0.9 : 0.9) : tile.maxX+gap-w
        let y = side ? tile.maxY+gap-h : 0.9
        return CGRect(x:x,y:y,width:w,height:h)
    }

    static func stacks(_ size: CGSize, blocked: [CGRect], side: Bool) -> [CGRect] {
        let bounds = CGRect(origin: .zero, size: size)
        var result: [CGRect] = []
        // Search from the controls inward. Keep a full footprint for each stack.
        let breadth = side ? size.width : size.height
        let length = side ? size.height : size.width
        let depth = min(length, breadth * 1.6)
        let targets = side ? [0.25, 0.75] : [0.31, 0.69]
        for fraction in targets {
            search: for d in stride(from: min(22, Int(breadth * 0.34)), through: 11, by: -1) {
                let w = CGFloat(d), h = w * 0.88
                for step in 0...Int(depth) {
                    let x = side ? breadth * fraction : length - CGFloat(step)
                    let y = side ? CGFloat(step) : breadth * fraction
                    let box = CGRect(x:x-w/2,y:y-h/2,width:w,height:h)
                    if bounds.insetBy(dx: 2, dy: 2).contains(box)
                        && !(blocked + result).contains(where: { $0.intersects(box.insetBy(dx:-0.6,dy:-0.6)) }) {
                        result.append(box)
                        break search
                    }
                }
            }
        }
        return result
    }
}

private struct Table: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var left: Bool { c.edge == .left }
    var controls: [CGRect] { [c.addButton,c.pinButton,c.settingsButton,c.separator].compactMap { $0 } }
    func cardFrame(_ i: Int) -> CGRect {
        let tile = c.tiles[i]
        let limit = side ? c.size.height : c.size.width
        let end = side ? tile.maxY : tile.maxX
        let control = controls.map { side ? $0.minY : $0.minX }.filter { $0 >= end }.min() ?? limit
        let neighbor = c.tiles.map { side ? $0.minY : $0.minX }.filter { $0 >= end }.min() ?? limit
        let next = min(neighbor,control-2.5)
        return Deal.card(tile,size:c.size,side:side,left:left,next:next)
    }
    var active: Int? { c.pressedIndex ?? c.hoveredIndex }
    var body: some View {
        ZStack {
            Canvas { g, s in
                let area = CGRect(origin:.zero,size:s)
                g.fill(Path(area),with:.linearGradient(Gradient(colors:[ink(0x07543b),ink(0x18784d),ink(0x075038)]),
                    startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)))
                var seed: UInt64 = 3249
                func random() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1
                    return CGFloat(seed >> 40)/16777216
                }
                for tone in [Color.white.opacity(0.105), Color.black.opacity(0.16)] {
                    var nap = Path()
                    for _ in 0..<Int(s.width*s.height*0.24) {
                        let x = random()*s.width, y = random()*s.height
                        nap.move(to: CGPoint(x:x,y:y))
                        nap.addLine(to: CGPoint(x:x+random()*1.6-0.8,y:y+random()*1.4))
                    }
                    g.stroke(nap,with:.color(tone),lineWidth:0.55)
                }
                for r in c.tiles {
                    g.fill(Path(roundedRect:r,cornerRadius:6),with:.color(ink(0x001e18).opacity(0.51)))
                }
            }
            DMAnimation(c, fps: 3) { t in
                Canvas { g,s in
                    let p = Deal.lamp(t)
                    let center = CGPoint(x:s.width*(side ? 0.42 : p), y:s.height*(side ? p : 0.42))
                    g.fill(Path(CGRect(origin:.zero,size:s)),with:.radialGradient(
                        Gradient(colors:[ink(0xffc559).opacity(0.115),ink(0xffb747).opacity(0)]),
                        center:center,startRadius:0,endRadius:max(s.width,s.height)*0.39))
                }
            }
            Canvas { g,s in
                let area = CGRect(origin:.zero,size:s)
                let width = min(6, (side ? s.width : s.height)*0.09)
                func rim(_ depth: CGFloat) -> Path {
                    Path(roundedRect:area.insetBy(dx:depth,dy:depth),cornerRadius:max(1,10-depth))
                }
                let tones = [0x1a0e0b,0x593729,0x875841,0x604031,0x42251d,0x2c1713,0x170e0b]
                for (i,tone) in tones.enumerated() {
                    g.stroke(rim(CGFloat(i)*width/6),with:.color(ink(tone)),lineWidth:width/6+0.65)
                }
                g.stroke(rim(width*0.61),with:.color(ink(0xf2bf85)),
                         style:StrokeStyle(lineWidth:0.8,lineCap:.round,dash:[3,2.5]))
                let buttons = [c.addButton,c.settingsButton,c.pinButton].compactMap{$0}
                for r in buttons {
                    let hot = (r == c.addButton && c.hoveredControl == .add) ||
                              (r == c.settingsButton && c.hoveredControl == .settings) ||
                              (r == c.pinButton && c.hoveredControl == .pin)
                    let path = Path(ellipseIn:r)
                    g.fill(path,with:.color(hot ? ink(0x9a3241) : ink(0x052920).opacity(0.66)))
                    g.stroke(path,with:.color(ivory.opacity(hot ? 1 : 0.44)),lineWidth:0.85)
                }
                let blocked = c.occupied + [c.separator].compactMap{$0}
                for (i,r) in Deal.stacks(s,blocked:blocked,side:side).enumerated() {
                    chips(&g,r,i == 0 ? ink(0xd53337) : ink(0x2766aa))
                }
            }
            ZStack {
                ForEach(c.tiles.indices,id:\.self) { i in
                    if active == i {
                        let r = cardFrame(i)
                        Back().frame(width:r.width,height:r.height)
                            .position(x:r.midX,y:r.midY)
                            .transition(.offset(x:side ? (left ? -12 : 12) : -12,
                                                y:side ? -12 : 12).combined(with:.opacity))
                    }
                }
            }
            .frame(width:c.size.width,height:c.size.height)
            .animation(reduce ? nil : .easeInOut(duration:0.29),value:active)
            .mask {
                Canvas { g,s in
                    var p = Path(CGRect(origin:.zero,size:s))
                    for t in c.tiles {
                        p.addRoundedRect(in:Deal.plate(t),cornerSize:CGSize(width:6,height:6))
                    }
                    for control in controls { p.addRect(control) }
                    g.fill(p,with:.color(.white),style:FillStyle(eoFill:true))
                }
            }
            Canvas { g,s in
                if let i = active, c.tiles.indices.contains(i) {
                    g.stroke(Path(roundedRect:Deal.plate(c.tiles[i]),cornerRadius:6),
                             with:.color(ivory.opacity(0.82)),lineWidth:1)
                }
                let gaps = Deal.pockets(c.tiles,size:s,side:side,left:left,blocked:controls)
                for (i,r) in gaps.enumerated() {
                    chips(&g,r,i.isMultiple(of:2) ? ink(0xd53337) : ink(0x2766aa))
                }
            }
        }.clipped()
    }

    func chips(_ g: inout GraphicsContext,_ r: CGRect,_ tint: Color) {
        g.translateBy(x:r.minX,y:r.minY)
        let unit = r.width/21
        let vertical = r.height/18
        g.scaleBy(x:unit,y:vertical)
        g.translateBy(x:0.5,y:0.2)
        for j in (0...2).reversed() {
            let y = CGFloat(j)*3+0.8
            let top = Path(ellipseIn:CGRect(x:0.5,y:y,width:19,height:10))
            g.stroke(top,with:.color(.black.opacity(0.8)),lineWidth:1.5)
            g.fill(top,with:.color(tint))
            g.stroke(top,with:.color(ivory),style:StrokeStyle(lineWidth:2,dash:[4,3.75]))
            if j == 0 {
                g.stroke(Path(ellipseIn:CGRect(x:4,y:y+2,width:12,height:6)),with:.color(ivory),lineWidth:1)
            }
        }
        g.translateBy(x:-0.5,y:-0.2)
        g.scaleBy(x:1/unit,y:1/vertical)
        g.translateBy(x:-r.minX,y:-r.minY)
    }
}

private struct Back: View {
    var body: some View {
        Canvas { g,s in
            let rect = CGRect(origin:.zero,size:s)
            func edge(_ d: CGFloat) -> Path {
                Path(roundedRect:rect.insetBy(dx:d,dy:d),cornerRadius:max(2,7-d))
            }
            g.fill(edge(0),with:.color(ivory))
            g.fill(edge(1.6),with:.color(ink(0x921735)))
            g.clip(to:edge(2))
            var weave = Path()
            for row in 0...Int(s.height/6) {
                for col in 0...Int(s.width/12) {
                    let x = CGFloat(col*12 + (row%2)*6), y = CGFloat(row*6)+5
                    weave.move(to:CGPoint(x:x-6,y:y))
                    weave.addLine(to:CGPoint(x:x,y:y-6))
                    weave.addLine(to:CGPoint(x:x+6,y:y))
                    weave.addEllipse(in:CGRect(x:x-1.25,y:y-1.25,width:2.5,height:2.5))
                }
            }
            g.stroke(weave,with:.color(ivory.opacity(0.78)),lineWidth:0.85)
            // Two mirrored rows of brass lozenges along the card back.
            for vertical in [false, true] {
                let span = vertical ? s.height : s.width
                let count = max(1,Int((span-12)/11))
                for i in 0..<count {
                    let along = 6 + (span-12)*(CGFloat(i)+0.5)/CGFloat(count)
                    for cross in [3.8, (vertical ? s.width : s.height)-3.8] {
                        let x = vertical ? cross : along
                        let y = vertical ? along : cross
                        let dx: CGFloat = vertical ? 1.8 : 3.7
                        let dy: CGFloat = vertical ? 3.7 : 1.8
                        var gem = Path()
                        gem.move(to:CGPoint(x:x-dx,y:y))
                        gem.addLine(to:CGPoint(x:x,y:y-dy))
                        gem.addLine(to:CGPoint(x:x+dx,y:y))
                        gem.addLine(to:CGPoint(x:x,y:y+dy))
                        gem.closeSubpath()
                        g.fill(gem,with:.color(ink(0xffda84)))
                    }
                }
            }

            g.stroke(edge(5.3),with:.color(ivory.opacity(0.86)),lineWidth:0.85)
        }
    }
}
