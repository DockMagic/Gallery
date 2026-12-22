import DockMagicKit
import SwiftUI

enum PrintInk {
    static let paper = Color(red: 0.965, green: 0.901, blue: 0.746)
    static let plate = Color(red: 1, green: 0.952, blue: 0.833)
    static let red = Color(red: 0.91, green: 0.165, blue: 0.066)
    static let black = Color(white: 0.055)
    // Reserve only the outer padding, leaving the content on opaque paper.
    static func plateRect(_ r: CGRect, side: Bool) -> CGRect {
        let pad = min(2.5, (side ? r.width : r.height) * 0.06)
        return r.insetBy(dx: side ? pad : 0, dy: side ? 0 : pad)
    }

    static func landing(_ tile: CGRect, side: Bool, left: Bool) -> CGRect {
        var r = plateRect(tile, side: side)
        let inset = min(5.5, (side ? r.width : r.height) * 0.095)
        if side {
            if !left { r.origin.x += inset }
            r.size.width -= inset
        } else {
            r.size.height -= inset
        }
        return r
    }

    static func sideWedge(width: CGFloat, top: CGFloat, pin: CGRect?, drift: CGFloat) -> Path {
        let start = pin?.maxX ?? width * 0.18
        let gap = max(0, width - start)
        let dx = min(3, gap * 0.09) * drift / 3
        return triangle(.init(x: width-gap*0.12+dx,y:0),
                        .init(x: width-gap*0.12+dx,y:top*0.96),
                        .init(x: start+gap*0.11+dx,y:top*0.78))
    }

    static func pointer(_ tile: CGRect, size: CGSize, side: Bool, left: Bool) -> Path {
        let r = landing(tile, side: side, left: left)
        if side {
            let x = left ? size.width : 0
            let span = min(20,r.height*0.45)
            return triangle(.init(x:x,y:r.midY-span), .init(x:x,y:r.midY+span),
                            .init(x:left ? r.maxX : r.minX,y:r.midY))
        }
        let span = min(23,r.width*0.46)
        return triangle(.init(x:r.midX-span,y:size.height), .init(x:r.midX+span,y:size.height),
                        .init(x:r.midX,y:r.maxY))
    }
    static let flight = 0.24
    static func drift(_ time: Double) -> CGFloat {
        3 * sin(time * .pi / 6)
    }
    static func travel(_ r: CGRect, size: CGSize, side: Bool) -> CGFloat {
        let length = side ? size.height : size.width
        let center = side ? r.midY : r.midX
        return center <= length / 2 ? -(side ? r.maxY : r.maxX) : length - (side ? r.minY : r.minX)
    }
}

struct RedWedgeSkin: DockSkin {
    let id = "red-wedge"
    let name = "Red Wedge"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: PrintInk.red.opacity(0.09),
                   selected: PrintInk.red.opacity(0.06), text: .black,
                   secondaryText: Color(white: 0.19), separator: .black)
    }
    func background(_ c: SkinContext) -> some View { Poster(c: c) }
}

func triangle(_ a: CGPoint, _ b: CGPoint, _ tip: CGPoint) -> Path {
    Path { p in
        p.move(to: a)
        p.addLine(to: b)
        p.addLine(to: tip)
        p.closeSubpath()
    }
}

struct Poster: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var w: CGFloat { c.size.width }
    var h: CGFloat { c.size.height }
    var thickness: CGFloat { side ? w : h }

    func paperFrame(_ rect: CGRect) -> CGRect {
        c.tiles.contains(rect) ? PrintInk.plateRect(rect, side: side) : rect
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            PrintInk.paper
            Canvas { g, _ in
                func rule(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat,
                          _ weight: CGFloat, _ color: Color = PrintInk.black) {
                    var p = Path()
                    p.move(to: CGPoint(x: x*w, y: y*h))
                    p.addLine(to: CGPoint(x: u*w, y: v*h))
                    g.stroke(p, with: .color(color), lineWidth: weight)
                }
                func ring(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ weight: CGFloat, _ color: Color) {
                    let r = radius * thickness
                    let box = CGRect(x: x*w-r, y: y*h-r, width: 2*r, height: 2*r)
                    g.stroke(Path(ellipseIn: box), with: .color(color), lineWidth: weight*thickness)
                }
                let t = thickness
                if side {
                    rule(-0.2,0.31,1.2,0.18,t*0.49)

                    rule(-0.2,0.39,1.2,0.25,t*0.054)
                    rule(0.1,0,0.91,0.55,1)
                    rule(0.18,0,0.99,0.55,0.6)
                    rule(-0.2,0.69,1.2,0.83,t*0.37)
                    rule(-0.2,0.92,1.2,0.79,t*0.43)
                    rule(0.87,0.47,0.14,1,1.3)
                    ring(0.24,10/h,0.133,0.046,PrintInk.black)
                    ring(0.83,1-14/h,0.16,0.06,PrintInk.red)
                } else {
                    rule(0.05,1.3,0.17,-0.3,t*0.46)
                    rule(0.09,1.3,0.21,-0.3,t*0.085)
                    rule(0,0.12,0.48,0.97,1.3)
                    rule(0,0.21,0.48,1.06,0.65)
                    rule(0.54,-0.3,0.65,1.3,t*0.53)
                    rule(0.69,1.3,0.84,-0.3,t*0.58)
                    rule(0.74,1.3,0.89,-0.3,t*0.09)
                    rule(0.51,1,1,0.09,1.4,PrintInk.red)
                    ring(4/w,0.51,0.134,0.046,PrintInk.black)
                    ring(1-10/w,0.5,0.146,0.052,PrintInk.red)
                }
            }
            DMAnimation(c, fps: 6) { time in
                let d = PrintInk.drift(time)
                Canvas { g, _ in
                    let shape = side
                        ? PrintInk.sideWedge(width: c.edge == .right ? w-3 : w, top: c.tiles.map(\.minY).min() ?? min(w*0.4,h), pin: c.pinButton, drift: d)
                        : triangle(.init(x: w*0.22+d,y: -4), .init(x: w*0.28+d,y: h+4), .init(x: w*0.59+d,y: h*0.018))
                    g.fill(shape, with: .color(PrintInk.red))
                }
            }
            Canvas { g, _ in
                // Fixed flecks keep the paper grain still as the ink moves.
                var seed: UInt64 = 121
                func unit() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1
                    return CGFloat(seed >> 48) / 65536
                }
                var grain = Path()
                for _ in 0..<min(5000, Int(w*h/15)) {
                    grain.addRect(CGRect(x: w*unit(), y: h*unit(), width: 0.4+unit(), height: 0.55))
                }
                g.fill(grain, with: .color(.brown.opacity(0.14)))
                for r in c.occupied {
                    g.fill(Path(paperFrame(r)), with: .color(PrintInk.plate))
                }
                for (control, frame) in [(SkinControl.add, c.addButton), (.settings, c.settingsButton), (.pin, c.pinButton)] {
                    if let frame, control == (c.pressedControl ?? c.hoveredControl) {
                        g.stroke(Path(frame), with: .color(PrintInk.red), lineWidth: 1.5)
                    }
                }
            }
            Canvas { g, _ in
                let base = side ? CGRect(x:c.edge == .left ? 0 : w-3,y:0,width:3,height:h)
                                : CGRect(x:0,y:h-3,width:w,height:3)
                g.fill(Path(base), with: .color(PrintInk.black))
            }
            ZStack {
                if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                    let r = c.tiles[i]
                    let shift = PrintInk.travel(r, size: c.size, side: side)
                    Canvas { g, _ in
                        let arrow = PrintInk.pointer(r, size: c.size, side: side, left: c.edge == .left)
                        g.stroke(arrow, with: .color(PrintInk.plate), style: StrokeStyle(lineWidth: 5, lineJoin: .round))
                        g.stroke(arrow, with: .color(PrintInk.black), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
                        g.fill(arrow, with: .color(PrintInk.red))
                    }
                    .id(i)
                    .transition(reduced ? .identity : .offset(x: side ? 0 : shift, y: side ? shift : 0))
                }
            }
            .frame(width:w,height:h)
            .mask {
                Canvas { g, _ in
                    g.fill(Path(CGRect(origin:.zero,size:c.size)), with:.color(.white))
                    g.blendMode = .destinationOut
                    for r in c.occupied {
                        var frame = paperFrame(r)
                        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i), c.tiles[i] == r {
                            // Only the arrow cuts into the paper. The rest stays opaque.
                            frame = PrintInk.landing(r, side: side, left: c.edge == .left)
                        }
                        g.fill(Path(frame), with:.color(.black))
                    }
                }
            }
            .animation(reduced ? nil : .easeOut(duration: PrintInk.flight), value: c.pressedIndex ?? c.hoveredIndex)
        }.clipped()
    }
}
