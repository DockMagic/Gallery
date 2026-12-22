import SwiftUI

let push = Push(source: 300, start: 10)
expect(push.displacement(at: 300, now: 10.22) > 0.7, "nearest arm moves first")
expectEqual(push.displacement(at: 435, now: 10.25), 0)
let next = push.displacement(at: 435, now: 10.52)
expect(next > 0.3 && next < 0.6, "wave reaches the next arm with less force")
expectEqual(next, push.displacement(at: 165, now: 10.52))
expect(push.displacement(at: 300, now: 10.85) < 0, "swing reverses")
expectEqual(push.displacement(at: 600, now: 17), 0)
expectEqual(push.displacement(at: 841, now: 11.45), 0)
let morning = Air.light(hour: 6), evening = Air.light(hour: 18)
expect(morning.width > 4 && evening.width < -4, "shadows change sides")
expect(Air.light(hour: 12).height < morning.height, "shortest at noon")
expect(abs(Air.light(hour: 0).width - Air.light(hour: 24).width) < 0.001, "continuous at midnight")
var narrowest = 1.0, widest = 0.0
var peak = 0.0
for frame in 0...250 {
    let t = Double(frame)*0.1
    let a = Air(time:t, now:t, pushes:Array(repeating:push,count:4))
    narrowest = min(narrowest,a.facing(1))
    widest = max(widest,a.facing(1))
    peak = max(peak,abs(a.swing(300,1)))
}
expect(narrowest > 0.67 && widest - narrowest > 0.31, "turns without going edge on")
expect(peak > 0.6 && peak <= 1, "rapid passes stay bounded")

for side in [true,false] {
    for n in [0,1,2,6,25] {
        let length = CGFloat(n * 58 + 18)
        let tiles = (0..<n).map { k -> CGRect in
            let p = CGFloat(18 + k*58)
            return side ? CGRect(x:2,y:p,width:52,height:54) : CGRect(x:p,y:4,width:52,height:40)
        }
        let size = side ? CGSize(width:56,height:length+32) : CGSize(width:length+60,height:48)
        let controls = side ? [CGRect(x:22,y:3,width:12,height:12), CGRect(x:10,y:length+1,width:36,height:1),
                               CGRect(x:10,y:length+8,width:16,height:16), CGRect(x:30,y:length+8,width:16,height:16)]
                            : [CGRect(x:length+6,y:10,width:1,height:28), CGRect(x:length+25,y:4,width:19,height:19),
                               CGRect(x:length+25,y:25,width:19,height:19)]
        let rig = Rig(size:size,side:side,tiles:tiles,controls:controls)
        expectEqual(rig.gaps.count,max(0,n-1))
        expect(rig.ends.contains { side ? $0.midY > length : $0.midX > length }, "art continues by buttons")
        for rect in rig.ends + rig.gaps {
            expect(!(tiles+controls).contains { !$0.intersection(rect).isEmpty }, "safe space")
        }
    }
}

for slot in [CGRect(x:0,y:0,width:5.4,height:42), CGRect(x:2,y:2,width:15,height:12),
             CGRect(x:1,y:1,width:47,height:55), CGRect(x:0,y:0,width:162,height:40)] {
    for disc in [true,false] {
        for k in -10...10 {
            let item = Artist.Pendant(CGPoint(x:slot.maxX,y:slot.minY), 30, 26, disc:disc,
                                      angle:Double(k)*0.1, face:0.84, in:slot)
            expect(slot.insetBy(dx:-0.001,dy:-0.001).contains(item.path.boundingRect), "full silhouette")
        }
    }
}

func linear(_ x: Double) -> Double {
    x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4)
}
for active in [false, true] {
    for down in [false, true] {
        let rgb = Paint.plate(active: active, pressed: down).resolve(in: EnvironmentValues())
        func channel(_ value: Float) -> Double {
            linear(0.971 + (Double(value) - 0.971) * Double(rgb.opacity))
        }
        let l = 0.2126*channel(rgb.red) + 0.7152*channel(rgb.green) + 0.0722*channel(rgb.blue)
        expect(1+20*l > 12, "black on the darkest part of each plate")
    }
}

// Every point on a quadratic is in the convex hull of its three points.
// Test an enclosing rectangle including stroke thickness and round caps.
func strokeBox(_ wire: Artist.Wire) -> CGRect {
    let xs = [wire.start.x, wire.end.x, wire.control.x]
    let ys = [wire.start.y, wire.end.y, wire.control.y]
    return CGRect(x: xs.min()! - wire.width/2, y: ys.min()! - wire.width/2,
                  width: xs.max()! - xs.min()! + wire.width, height: ys.max()! - ys.min()! + wire.width)
}

func check(_ side: Bool, _ size: CGSize, _ tiles: [CGRect], _ controls: [CGRect]) {
    let rig = Rig(size: size, side: side, tiles: tiles, controls: controls)
    let bounds = CGRect(origin: .zero, size: size).insetBy(dx: -0.001, dy: -0.001)
    func clear(_ rect: CGRect) -> Bool {
        bounds.contains(rect) && !(tiles + controls).contains { !$0.intersection(rect).isEmpty }
    }
    var moved = false
    for step in 0..<36 {
        let t = Double(step) * 0.1
        let pushes = Array(repeating: Push(source: side ? size.height/2 : size.width/2, start: 0), count: 4)
        let art = Artist(rig, air: Air(time: t, now: t, pushes: pushes))
        expect(!art.pieces.isEmpty, "art survives short Docks")
        expect(art.wires.allSatisfy { clear(strokeBox($0)) }, "arms and wires clear at full stroke width")
        for (item, _, slot) in art.pieces {
            expect(clear(slot), "pendant and entire shadow region outside occupied frames")
            expect(slot.insetBy(dx: -0.001, dy: -0.001).contains(item.path.boundingRect), "uncut pendant")
        }
        if step == 6 {
            let still = Artist(rig, air: Air(time: t, now: t, pushes: []))
            moved = zip(art.pieces, still.pieces).contains {
                $0.item.path.boundingRect != $1.item.path.boundingRect
            }
        }
    }
    expect(moved, "hover changes the drawn sculpture")
}

for count in [0, 1, 2, 6, 25] {
    var bottom: [CGRect] = [], side: [CGRect] = []
    var x = 12.0, y = 24.0
    for i in 0..<count {
        let length = [196.0, 273, 63, 274, 353, 71][i%6]
        let height = [98.0, 69, 53, 107, 82, 69][i%6]
        bottom.append(CGRect(x: x, y: 6, width: length, height: 65))
        side.append(CGRect(x: 3, y: y, width: 71, height: height))
        x += length + Double(9 + i%2)
        y += height + Double(5 + i%2)
    }
    check(false, CGSize(width: x+86, height: 77), bottom,
          [CGRect(x: x+5, y: 15, width: 1, height: 46),
           CGRect(x: x+33, y: 6, width: 30, height: 30),
           CGRect(x: x+33, y: 41, width: 30, height: 30)])
    check(true, CGSize(width: 77, height: y+44), side,
          [CGRect(x: 30, y: 4, width: 16, height: 16),
           CGRect(x: 15, y: y+2, width: 46, height: 1),
           CGRect(x: 14, y: y+13, width: 22, height: 22),
           CGRect(x: 41, y: y+13, width: 22, height: 22)])
}
