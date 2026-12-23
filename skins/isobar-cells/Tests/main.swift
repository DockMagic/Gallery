import SwiftUI

expect(FrontState(elapsed: 0).progress == 0, "starts at the western tip")
expect(FrontState(elapsed: 0.45).progress == 0.5, "half the drawing in 0.45 s")
expect(FrontState(elapsed: 0.9).progress == 1, "the two halves meet after 0.9 s")
expect(abs(FrontState(elapsed: 1.9).travel - 6) < 0.001, "6 pt of drift per second")
expect(FrontState.kick(0.15) == 5 && FrontState.kick(0.3) == 10, "press advances by 10 pt")
expect(FrontState.kick(1) == 10, "release does not rewind")

func checkCell(_ box: CGRect, size: CGSize, side: Bool, index: Int, tiles: [CGRect]) {
    let cell = Cell(box, side:side, index:index, size:size, tiles:tiles)
    let center = CGPoint(x:box.midX, y:box.midY)
    let curve = cell.outer
    let half = curve.length / 2
    expect(curve.at(0).x < center.x && curve.at(half).x > center.x, "west to east")
    expect(curve.at(half/2).y < center.y && curve.at(-half/2).y > center.y, "cold above, warm below")
    expect((curve.at(half)-curve.at(-half)).length < 0.01, "joined front")
    expect((curve.at(-6)-curve.at(curve.length-6)).length < 0.01, "wraparound")
    expect(cell.inner.points.allSatisfy { curve.loop.contains($0) }, "nested lines")
    let pen = FrontPen(cell:cell,state:FrontState(elapsed:3, pressDistance:10),pressed:true)
    let sheet = CGRect(origin:.zero,size:size)
    let pressedRadius = (cell.compact ? 1.5 : 1.9)*cell.scale
    expect(sheet.contains(curve.loop.boundingRect.insetBy(dx:-pressedRadius,dy:-pressedRadius)), "pressed stroke on paper")
    var onSheet = true
    var outside = true
    let face = cell.inner.loop
    for i in 0..<96 {
        let distance = curve.length * CGFloat(i)/96
        for cold in [true,false] {
            let symbol = pen.symbol(at:distance,width:14.4*cell.scale,cold:cold,amount:1)
            if !sheet.contains(symbol.boundingRect.insetBy(dx:-0.28*cell.scale,dy:-0.56*cell.scale)) { onSheet = false }
            symbol.forEach { part in
                if case .line(let to) = part, face.contains(to) { outside = false }
            }
        }
    }
    expect(onSheet, "symbol and shadow stay within the sheet")
    expect(outside, "symbols stay outside the eye")
    // Sample content bounds measured from the layout render at 77 pt thickness.
    if index == 2 && cell.compact {
        let clearance = cell.inner.points.map { ($0-center).length }.min() ?? 0
        expect(clearance - 0.6 >= (side ? 20 : 23.5) + 8, "8 pt to the sample gauge")
    } else if (side && index == 1) || (!side && !cell.compact) {
        let x: CGFloat = side ? 19 : box.width/2-6.2
        let y: CGFloat = side ? 16 : 14.7
        let distances = cell.inner.points.map { p in
            hypot(max(0, abs(p.x-center.x)-x), max(0, abs(p.y-center.y)-y))
        }
        expect((distances.min() ?? 0)-0.6 >= (side ? 8 : 5), "clock and wide label clearance")
    }
}

let columns: [(CGFloat,CGFloat)] = [(12,196),(218,273),(501,65),(575,274),(858,353),(1221,71)]
let rows: [(CGFloat,CGFloat)] = [(24,98),(128,69),(202,53),(260,107),(371,82),(458,69)]
let bottom = columns.map { CGRect(x:$0.0,y:6,width:$0.1,height:65) }
let side = rows.map { CGRect(x:3,y:$0.0,width:71,height:$0.1) }
for i in bottom.indices {
    checkCell(bottom[i],size:CGSize(width:1388,height:77),side:false,index:i,tiles:bottom)
    checkCell(side[i],size:CGSize(width:77,height:576),side:true,index:i,tiles:side)
}
for w in [45,65,130,195,260,325] {
    let item = CGRect(x:12,y:6,width:w,height:65)
    checkCell(item,size:CGSize(width:w+52,height:77),side:false,index:0,tiles:[item])
}
