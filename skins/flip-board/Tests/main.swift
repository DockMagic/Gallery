import SwiftUI

expect(Turn.hoverDuration < 0.3, "Quick hover")
expect(Turn(0).height == 1 && Turn(1).height == 1, "Flat at rest")
expect(Turn(0.5).height < 0.001 && Turn(0.5).lift == 1, "Edge on at midpoint")
var last = -1.0
for sample in 0...100 {
    let p = Double(sample) / 100
    let turn = Turn(p)
    let tip = turn.upper ? -turn.height : turn.height
    expect(tip >= last && tip <= 1, "One downward arc")
    last = tip
}
expect(Roll.duration / Roll.interval < 0.07, "Still over 93% of the time")
expect(Roll(time:0) == Roll(time:3.99), "Quiet start")
expect(Roll(time:5) == Roll(time:10.99), "No idle redraw changes")
for count in [1,2,3,14,19,54] {
    var colors = (0..<count).map { Roll(time:0).state($0,count:count).1 }
    let start = colors
    if count >= 3 { expect(Set(colors).count == 3, "All three colours") }
    for tick in 0..<(3*count) {
        let t = 4 + Double(tick) * Roll.interval
        let mid = Roll(time:t + Roll.duration / 2)
        expect(abs(mid.progress - 0.5) < 0.001, "Halfway through roll")
        var changed = 0
        for i in 0..<count {
            let (from,to,_) = mid.state(i,count:count)
            expect(from == colors[i], "No jump at rollover")
            if to != from {
                changed += 1
                expect(to == from.next, "Next colour")
            }
            colors[i] = Roll(time:t + 1).state(i,count:count).1
            expect(colors[i] == to, "Lands on destination")
        }
        expect(changed == 1, "Only one flap moves")
    }
    expect(colors == start, "Full sequence returns to start")
}

func check(_ layout: FlapLayout) {
    let leaves = layout.leaves
    let keepClear = layout.tiles + layout.controls + [layout.divider].compactMap { $0 }
    let safe = CGRect(origin:.zero,size:layout.size).insetBy(dx:layout.rim,dy:layout.rim)
    expect(!leaves.isEmpty, "Visible flaps on \(layout.size)")
    for (i,leaf) in leaves.enumerated() {
        let painted = leaf.insetBy(dx:-0.25,dy:-0.25)
        expect(safe.contains(painted), "Inside steel rim")
        expect(leaf.width >= 5.5 && leaf.height >= 4.3, "Whole flap")
        expect(!keepClear.contains { $0.intersects(painted) }, "No tile, button or divider overlap")
        expect(!leaves.prefix(i).contains { $0.intersects(painted) }, "No overlapping leaves")
    }
}

for n in [0,1,2,6,20] {
    for height in [42.0, 67, 78, 102] {
        var x = 12.0
        var tiles: [CGRect] = []
        for i in 0..<n {
            let tile = CGRect(x:x,y:6,width:(height-12)*Double(i%3+1),height:height-12)
            x = tile.maxX + 10
            tiles.append(tile)
        }
        let buttons = [0.25,0.75].map { CGRect(x:x+25,y:$0*height-0.18*height,width:0.36*height,height:0.36*height) }
        check(FlapLayout(size:CGSize(width:buttons[0].maxX+18,height:height),side:false,
                         tiles:tiles,controls:buttons,divider:CGRect(x:x,y:10,width:1,height:height-20)))
    }
    for width in [42.0,55,77,94] {
        var y = 24.0
        var tiles: [CGRect] = []
        for i in 0..<n {
            let tile = CGRect(x:3,y:y,width:width-6,height:width*Double(i%3+2)/3)
            y = tile.maxY + Double(4+i%3)
            tiles.append(tile)
        }
        let buttons = [0.32,0.68].map { CGRect(x:width*($0-0.145),y:y+13,width:width*0.29,height:width*0.29) }
        let pin = CGRect(x:width/2-8,y:4,width:16,height:16)
        check(FlapLayout(size:CGSize(width:width,height:buttons[0].maxY+8),side:true,tiles:tiles,
                         controls:buttons+[pin],divider:CGRect(x:10,y:y+2,width:width-20,height:1)))
    }
}
