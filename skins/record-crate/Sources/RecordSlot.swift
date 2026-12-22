import SwiftUI
import DockMagicKit

struct RecordSlot {
    let index: Int
    let tucked: CGPoint
    let playing: CGPoint
    let radius: CGFloat
    let side: Bool
    let inward: CGFloat
    let clearance: CGFloat
    let armOffset: CGFloat
    static let papers = [0xe85c37, 0xffbd4d, 0x41b6ae, 0xec7656, 0x9bbf76, 0xe8a353, 0x6da3cb]
    var paper: Int { Self.papers[index % Self.papers.count] }

    static func plate(_ f: CGRect, side: Bool) -> CGRect {
        let inset = side ? min(3.35,f.height*0.145) : min(3.35,f.height*0.065)
        return f.insetBy(dx: side ? 0 : inset, dy: side ? inset : 0)
    }

    static func sleeve(_ f: CGRect, edge: DockEdge) -> Path {
        let side = edge != .bottom
        let box = plate(f,side:side)
        let d = min(box.width,box.height)
        let wide = d * (side ? 0.40 : 0.325)
        let small = d * 0.21
        let radii = RectangleCornerRadii(topLeading:edge == .left ? small : wide,
            bottomLeading:edge == .right ? wide : small,
            bottomTrailing:edge == .left ? wide : small,
            topTrailing:edge == .right ? small : wide)
        return UnevenRoundedRectangle(cornerRadii:radii,style:.circular).path(in:box)
    }

    func center(_ slide: Double) -> CGPoint {
        CGPoint(x: tucked.x + (playing.x - tucked.x) * slide,
                y: tucked.y + (playing.y - tucked.y) * slide)
    }

    // Coordinates along the shelf and across it, measured from the exposed spindle.
    func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
        let offset = across * inward
        return side ? CGPoint(x:playing.x+offset,y:playing.y+along)
                    : CGPoint(x:playing.x+along,y:playing.y+offset)
    }

    var armScale: CGFloat { min(1.2,max(0.82,radius/11)) }
    var pivot: CGPoint { point(armOffset, radius*2.03) }
    func stylus(_ progress: Double) -> CGPoint {
        let extent = min(clearance, radius*0.78)
        let angle = asin(extent / (1.36*radius)) * (1 - Cue.swing(progress))
        return point(armOffset + sin(angle)*1.36*radius,
                     radius*(2.03 - cos(angle)*1.36))
    }

    static func layout(_ c: SkinContext) -> [RecordSlot] {
        let side = c.edge != .bottom
        let span = side ? c.size.width : c.size.height
        let length = side ? c.size.height : c.size.width
        let inward: CGFloat = c.edge == .left ? -1 : 1
        func start(_ f: CGRect) -> CGFloat { side ? f.minY : f.minX }
        func end(_ f: CGRect) -> CGFloat { side ? f.maxY : f.maxX }
        let plates = c.tiles.map { plate($0,side:side) }
        let controls = [c.pinButton,c.separator,c.addButton,c.settingsButton].compactMap { $0 }
        var slots: [RecordSlot] = []
        func pos(_ along: CGFloat,_ across: CGFloat) -> CGPoint {
            let x = inward == 1 ? across : span - across
            return side ? CGPoint(x:x,y:along) : CGPoint(x:along,y:x)
        }
        guard let first = plates.first else { return [] }
        // Use the extra space near the pin only if the entire disc clears it.
        let lead = start(first)
        let r0 = min(span*0.16,lead*0.78)
        let front = pos(lead-r0*0.22,r0*1.41)
        let lip = CGRect(x:front.x-r0-1,y:front.y-r0-1,width:2*r0+2,height:2*r0+2)
        if r0 >= 6 && !controls.contains(where: { $0.intersects(lip) }) {
            slots.append(RecordSlot(index:6+plates.count,tucked:front,playing:front,
                radius:r0,side:side,inward:inward,clearance:0,armOffset:0))
        }
        for i in plates.indices {
            let a = end(plates[i])
            let b = i+1 < plates.count ? start(plates[i+1]) : length
            let stop = controls.map(start).filter { $0 >= a }.min() ?? length
            let gap = min(b,stop) - a
            let terminal = i == plates.count-1
            let r = min(span * 0.238, terminal ? max(5.25,gap*0.72) : max(8,gap*1.05))
            let spindle = min(a+gap*0.5,stop-r-0.85)
            let open = min(6,terminal ? -r*0.78 : gap*0.64)
            let armOffset = a + gap*0.40 - spindle
            let travel = min(r * (terminal ? 0.13 : 0.24), abs(open)*0.55)
            slots.append(RecordSlot(index:i,
                tucked:pos(spindle-travel,r*(terminal ? 1.62 : 1.44)), playing:pos(spindle,r*1.10),
                radius:r,side:side,inward:inward,clearance:open,armOffset:armOffset))
        }
        return slots
    }
}
