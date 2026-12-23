import SwiftUI

/// The packing order is already largest first. Only the gaps shrink on busy sheets.
struct PlacementTiming {
    let stagger: Double
    let duration: Double
    static let slide = 0.25

    init(count: Int) {
        let gaps = Double(max(0, count-1))
        stagger = min(0.095, 0.63 / max(1, gaps))
        duration = count == 0 ? 0 : gaps * stagger + Self.slide
    }

    func progress(_ index: Int, at seconds: Double) -> Double {
        if seconds >= duration { return 1 }
        let t = min(1, max(0, (seconds - Double(index)*stagger)/Self.slide))
        return t * (2 - t)
    }
}

/// Normal views use a single scale. For stock over 5:1, shorten the long
/// axis and mark the break. Positions and kerf use the same map as the parts.
struct SheetProjection {
    let board: BoardRect
    let size: CGSize
    let broken: Bool
    let miniature: Bool
    var vertical: Bool { board.h > board.w }
    var span: CGFloat { max(size.width,size.height) }
    var thickness: CGFloat { min(size.width,size.height) }
    var seam: CGFloat { span * 0.72 }
    var zig: CGFloat { min(6,thickness * 0.14) }
    var halfGap: CGFloat { min(7,thickness * 0.15) }

    init(_ board: BoardRect, in space: CGSize, miniature: Bool = false) {
        self.board = board
        self.miniature = miniature
        let long = CGFloat(max(board.w, board.h))
        let short = CGFloat(min(board.w, board.h))
        broken = long > short * 5
        let ratio = broken ? 4 : long/short
        let tall = board.h > board.w
        let width = max(0,space.width), height = max(0,space.height)
        let unit = min((tall ? height : width)/ratio, tall ? width : height)
        size = tall ? CGSize(width:unit,height:unit*ratio) : CGSize(width:unit*ratio,height:unit)
    }

    func map(_ r: BoardRect) -> CGRect {
        // Reserve the full width of the zigzag before mapping the long axis.
        // Even a short part at the break must extend beyond the break marks.
        let inset = broken ? halfGap + zig : 0
        let x = (size.width - (vertical ? 0 : 2*inset)) / CGFloat(board.w)
        let y = (size.height - (vertical ? 2*inset : 0)) / CGFloat(board.h)
        var rect = CGRect(x:CGFloat(r.x)*x,y:CGFloat(r.y)*y,width:CGFloat(r.w)*x,height:CGFloat(r.h)*y)
        if broken {
            let start = vertical ? rect.minY : rect.minX
            let end = vertical ? rect.maxY : rect.maxX
            if start >= seam-inset {
                if vertical { rect.origin.y += 2*inset } else { rect.origin.x += 2*inset }
            } else if end > seam-inset {
                if vertical { rect.size.height += 2*inset } else { rect.size.width += 2*inset }
            }
        }
        return rect
    }

    // Choose the larger uninterrupted part of a face for lettering and ticks.
    func labelBox(_ r: CGRect) -> CGRect {
        guard broken else { return r }
        let a = max(0,seam-halfGap-zig-2), b = min(span,seam+halfGap+zig+2)
        let first = vertical ? r.minY : r.minX
        let last = vertical ? r.maxY : r.maxX
        if last <= a || first >= b { return r }
        let before = max(0,a-first), after = max(0,last-b)
        let start = before >= after ? first : b, length = max(before,after)
        return vertical ? CGRect(x:r.minX,y:start,width:r.width,height:length)
                        : CGRect(x:start,y:r.minY,width:length,height:r.height)
    }

    func drawBreak(in g: inout GraphicsContext) {
        guard broken else { return }
        let overhang: CGFloat = miniature ? 0.45 : 4
        func edge(_ center: CGFloat) -> [CGPoint] {
            let depths: [CGFloat] = [-overhang, thickness*0.32, thickness*0.42,
                                      thickness*0.58, thickness*0.68, thickness+overhang]
            let offsets: [CGFloat] = [0,0,zig,-zig,0,0]
            return zip(depths,offsets).map { d,o in
                vertical ? CGPoint(x:d,y:center+o) : CGPoint(x:center+o,y:d)
            }
        }
        let left = edge(seam-halfGap), right = edge(seam+halfGap)
        g.poly(left + right.reversed(),Ink.light)
        for points in [left,right] {
            var stroke = Path()
            stroke.addLines(points)
            g.stroke(stroke,with:.color(Ink.pen),lineWidth:miniature ? 0.7 : 1.7)
        }
    }

    func drawStock(in g: inout GraphicsContext, sheet: Sheet, moving: Bool = false) {
        let box = CGRect(origin:.zero,size:size)
        g.fill(Path(box),with:.color(moving ? Ink.light : Ink.pen))
        for free in sheet.free {
            let r = map(free)
            g.fill(Path(r),with:.color(Ink.paper))
            g.hatch(r,pitch:miniature ? min(5,max(2,thickness/6)) : 6)
        }
        if moving {
            for piece in sheet.pieces {
                g.stroke(Path(map(piece.rect)),with:.color(Ink.pen.opacity(0.45)),lineWidth:0.8)
            }
        }
    }

    func drawFace(in g: inout GraphicsContext, rect: CGRect, row: Int, index: Int, cut: Bool) {
        let tint = Ink.stain[row % Ink.stain.count]
        if rect.width < 4 || rect.height < 3 {
            g.fill(Path(rect),with:.color(tint))
        } else {
            g.timber(rect,tint,seed:index,tiny:miniature && thickness < 33)
        }
        if cut { g.fill(Path(rect),with:.color(Ink.light.opacity(miniature ? 0.72 : 0.43))) }
        let border = min(min(rect.width,rect.height)*0.4,miniature ? min(1.6,thickness*0.065) : 1.4)
        if border > 0 {
            g.stroke(Path(rect),with:.color(Ink.pen),lineWidth:border)
        }
    }
}
