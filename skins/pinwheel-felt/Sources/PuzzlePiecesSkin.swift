import DockMagicKit
import SwiftUI

struct PuzzlePiecesSkin: DockSkin {
    let id = "puzzle-pieces"
    let name = "Puzzle Pieces"
    var shell: SkinShell { SkinShell(cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .white.opacity(0.14),
                   text: Color(white: 0.15), secondaryText: Color(white: 0.26),
                   separator: Color(white: 0.34))
    }
    func background(_ c: SkinContext) -> some View {
        let pieces = Cut.board(c)
        return ZStack {
            LinearGradient(colors: [Color(red: 0.84, green: 0.75, blue: 0.64),
                                    Color(red: 0.69, green: 0.57, blue: 0.46)],
                           startPoint: .top, endPoint: .bottom)
            Rectangle().fill(Card.grain).opacity(0.13)
            DMAnimation(c, fps: 6) { t in
                Board(cuts: pieces, sway: Sway(t, count: c.tiles.count)).equatable()
            }
        }
    }
}

struct Sway: Equatable {
    var index = -1
    var amount = 0.0
    init(_ time: Double, count: Int) {
        let phase = time.truncatingRemainder(dividingBy: 17)
        if count > 0 && phase > 0 && phase < 1.5 {
            index = Int(time / 17) % count
            amount = sin(phase * 2 * .pi / 1.5) * sin(phase * .pi / 1.5)
        }
    }
}

struct Cut: Equatable {
    var rect: CGRect
    var vertical: Bool
    var socket: CGFloat
    var knob: CGFloat
    var color: Int
    var hot: Bool
    var down: Bool
    var small = false

    static func row(_ frames: [CGRect], vertical: Bool, margin: CGFloat) -> [Cut] {
        func start(_ r: CGRect) -> CGFloat { vertical ? r.minY : r.minX }
        func end(_ r: CGRect) -> CGFloat { vertical ? r.maxY : r.maxX }
        func width(_ r: CGRect) -> CGFloat { vertical ? r.width : r.height }
        func joint(_ i: Int) -> CGFloat {
            guard i > 0 && i < frames.count else { return 0 }
            let b = frames[i]
            return min(width(b) * (vertical ? 0.29 : 0.30), (end(b) - start(b)) * (width(b) < 24 ? 0.31 : 0.30))
        }
        return frames.indices.map { i in
            let f = frames[i]
            let a = i == 0 ? start(f) - margin : (end(frames[i-1]) + start(f))/2
            let b = i+1 == frames.count ? end(f) + margin : (end(f) + start(frames[i+1]))/2
            let rect = vertical
                ? CGRect(x: f.minX, y: a, width: f.width, height: b-a)
                : CGRect(x: a, y: f.minY, width: b-a, height: f.height)
            // Leave a channel between matching die cuts for the cardboard edge.
            let gap: CGFloat = width(f) < 24 ? 0.35 : vertical ? 1.25 : 1.15
            var inset = rect.insetBy(dx:vertical ? 0 : gap, dy:vertical ? gap : 0)
            if !vertical && width(f) >= 24 {
                inset.origin.y -= 1
                inset.size.height += 1
            }
            return Cut(rect: inset, vertical: vertical, socket: joint(i), knob: joint(i+1),
                       color: i % 4, hot: false, down: false)
        }
    }

    static func board(_ c: SkinContext) -> [Cut] {
        let side = c.edge != .bottom
        var list = row(c.tiles, vertical: side, margin: side ? 0.6 : 3)
        for i in list.indices {
            list[i].hot = c.hoveredIndex == i
            list[i].down = c.pressedIndex == i
        }
        let buttons = [c.addButton, c.settingsButton].compactMap { $0 }.sorted {
            side ? $0.minX < $1.minX : $0.minY < $1.minY
        }
        var corners = row(buttons, vertical: !side, margin: 0.5)
        for i in corners.indices {
            let add = buttons[i] == c.addButton
            corners[i].small = true
            corners[i].color = add ? 2 : 3
            corners[i].hot = c.hoveredControl == (add ? .add : .settings)
            corners[i].down = c.pressedControl == (add ? .add : .settings)
        }
        if let pin = c.pinButton {
            corners.append(Cut(rect: pin, vertical: side, socket: 0, knob: 0, color: 1,
                               hot: c.hoveredControl == .pin, down: c.pressedControl == .pin, small: true))
        }
        return list + corners
    }

    var path: Path {
        let w = vertical ? rect.height : rect.width
        let h = vertical ? rect.width : rect.height
        let r = min(small ? 3 : 6, min(w,h)*0.2)
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            vertical ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
        }
        var p = Path()
        func edge(_ x: CGFloat, _ d: CGFloat, _ sign: CGFloat) {
            guard d > 0 else { return }
            func q(_ a: CGFloat, _ b: CGFloat) -> CGPoint { pt(x+a*d,h * (small ? 0.5 : vertical ? 0.24 : 0.195)+b*d*sign) }
            p.addLine(to:q(0,-0.57))
            p.addCurve(to:q(0.30,-0.31), control1:q(0,-0.34), control2:q(0.13,-0.18))
            p.addCurve(to:q(1,0), control1:q(0.64,-0.61), control2:q(1,-0.38))
            p.addCurve(to:q(0.30,0.31), control1:q(1,0.38), control2:q(0.64,0.61))
            p.addCurve(to:q(0,0.62), control1:q(0.13,0.18), control2:q(0,0.34))
        }
        let l: CGFloat = socket > 0 ? 0.6 : r
        let b: CGFloat = knob > 0 ? 0.6 : r
        p.move(to:pt(l,0))
        p.addLine(to:pt(w-b,0))
        p.addQuadCurve(to:pt(w,b),control:pt(w,0))
        edge(w,knob,1)
        p.addLine(to:pt(w,h-b))
        p.addQuadCurve(to:pt(w-b,h),control:pt(w,h))
        p.addLine(to:pt(l,h))
        p.addQuadCurve(to:pt(0,h-l),control:pt(0,h))
        edge(0,socket,-1)
        p.addLine(to:pt(0,l))
        p.addQuadCurve(to:pt(l,0),control:pt(0,0))
        p.closeSubpath()
        return p
    }
}

struct Board: View, Equatable {
    let cuts: [Cut]
    let sway: Sway
    var body: some View {
        ZStack {
            ForEach(cuts.indices, id: \.self) { i in
                let item = cuts[i]
                Card(cut:item, tilt: i == sway.index && !item.small ? sway.amount : 0)
                    .position(x:item.rect.midX, y:item.rect.midY)
                    .zIndex(item.hot || item.down ? 2 : i == sway.index ? 1 : 0)
            }
        }
    }
}

struct Card: View {
    let cut: Cut
    let tilt: Double
    @Environment(\.accessibilityReduceMotion) var reduce
    static let paper = [Color(red:1,green:0.89,blue:0.55), Color(red:0.62,green:0.84,blue:0.98),
                        Color(red:1,green:0.72,blue:0.79), Color(red:0.72,green:0.9,blue:0.68)]
    static let grain: ImagePaint = {
        var seed: UInt32 = 327
        let pixels: [UInt8] = (0..<16384).map { _ in
            seed = seed &* 1664525 &+ 1013904223
            return UInt8(seed >> 24)
        }
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        let cg = CGImage(width:128,height:128,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:128,
                         space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGBitmapInfo(rawValue:0),
                         provider:provider,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
        return ImagePaint(image:Image(decorative:cg,scale:1),scale:0.6)
    }()
    var body: some View {
        let raised = cut.hot && !cut.down
        let moving = !reduce && !cut.hot && !cut.down ? tilt : 0
        let p = cut.path
        let ink = Color(red:0.31,green:0.21,blue:0.16)
        let lift: CGFloat = cut.small ? 0.75 : 2
        ZStack {
            p.fill(ink.opacity(0.86))
                .offset(x:cut.small ? 0 : 0.45, y:cut.small ? 1 : 2.1)
            p.fill(Color(red:0.71,green:0.52,blue:0.35))
                .offset(x:cut.small ? 0 : 0.3, y:cut.small ? 0.6 : 1.45)
            p.fill(Self.paper[cut.color].opacity(0.96))
            p.fill(LinearGradient(colors:[.white.opacity(0.32),.white.opacity(0.01)],
                                  startPoint:.top,endPoint:.bottom))
            p.stroke(ink.opacity(0.21),lineWidth:cut.small ? 1.6 : 3.8)
                .offset(y:-1.1).clipShape(p)
            p.fill(Self.grain).opacity(0.115)
            p.fill(.white.opacity(raised ? 0.24 : 0))
            p.stroke(.white.opacity(raised ? 1 : 0.79),lineWidth:raised ? 5 : 2.1).clipShape(p)
            p.stroke(raised || cut.down ? Color(red:0.16,green:0.31,blue:0.36) : ink.opacity(0.72),lineWidth:raised ? 1.9 : (cut.small ? 0.65 : 0.95))
        }
        .frame(width:cut.rect.width,height:cut.rect.height)
        .compositingGroup()
        .shadow(color:ink.opacity(raised ? 0.78 : 0.55),radius:raised ? 2.7 : 1.05,y:raised ? 3 : 0.85)
        .rotationEffect(.degrees(moving * min(2, 155 / max(cut.rect.width, cut.rect.height))))
        .offset(y:reduce ? 0 : raised ? -lift : cut.down ? 0.6 : -abs(moving))
        .animation(reduce ? nil : .spring(response:0.28,dampingFraction:0.69), value:raised)
        .animation(reduce ? nil : .linear(duration:0.17), value:tilt)
    }
}
