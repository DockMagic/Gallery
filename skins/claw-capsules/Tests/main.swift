import Foundation

let rest = Vend(time: Vend.duration)
expectEqual(Vend(time: 0).turn, 0)
expectEqual(rest.turn, 225)
expectEqual(Vend(time: 0.49).turn, 249)
expectEqual(Vend(time: 0.27).release, 0)
expectEqual(Vend(time: 0.67).fall, 1)
expect(Vend(time: 0.74).fall < 0.9, "bounce")
expectEqual(Vend(time: 0.77).open, 0)
expect(Vend(time: 0.99).open > 1, "halves overshoot")
expect(abs(rest.open-1) < 0.0001 && rest.burst == 1 && rest.fall == 1, "settled")
expect(Vend(time: 0.1).jiggle(0) > 0.5, "prizes move")
expect((0..<10).allSatisfy { rest.jiggle($0) == 0 }, "all balls stop")

func luminance(_ rgb: Int) -> Double {
    func channel(_ shift: Int) -> Double {
        let c = Double((rgb >> shift) & 255)/255
        return c <= 0.04045 ? c/12.92 : pow((c+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for text in [Ink.primary,Ink.secondary] {
    let white = 1.05/(luminance(text)+0.05)
    print("Contrast on white",white)
    expect(white >= 7,"ink contrast")
}
expect(Paint.pairs.allSatisfy { $0.count == 4 && $0[1] != $0[3] }, "two-tone pairs")

func check(_ layout: MachineLayout, _ obstacles: [CGRect]) {
    let bounds = CGRect(origin:.zero,size:layout.size)
    let occupied = layout.tiles+obstacles
    func clear(_ rect: CGRect) -> Bool {
        bounds.contains(rect) && occupied.allSatisfy { !$0.intersects(rect) }
    }
    let dial = layout.dial
    expect(clear(dial) && dial.width == dial.height && dial.width >= 15,"round crank clear of controls")
    for window in layout.windows {
        expect(clear(window) && !window.intersects(dial) && !window.intersects(layout.chamber),"window clearance")
        let balls = MachineLayout.balls(in:window)
        expect(!balls.isEmpty && balls.allSatisfy {
            $0.width == $0.height && $0.width >= 7 && window.contains($0.insetBy(dx:-0.45,dy:-0.80))
        }, "whole round capsules including jiggle")
    }
    let slot = Delivery(layout)
    expect(clear(slot.bay) && clear(layout.shelf) && clear(slot.tray),"separate collection space")
    expect(slot.tray.width > slot.diameter && slot.diameter >= 12 && slot.rest > slot.launch, "drop into a wider tray")
    if layout.side && layout.size.width >= 77 || !layout.side {
        expect(!layout.windows.isEmpty, "end contains a dedicated capsule window")
    }
    func box(_ center: CGPoint, _ r: CGFloat) -> CGRect {
        CGRect(x:center.x-r,y:center.y-r,width:2*r,height:2*r)
    }
    for tick in 0...146 {
        let v = Vend(time:Double(tick)/100)
        expect(abs(v.jiggle(tick)) <= 1,"jiggle bounded")
        if v.open == 0 {
            let ball = box(CGPoint(x:slot.bay.midX,y:slot.center(v)),slot.diameter/2)
            expect(clear(ball) && slot.bay.contains(ball),"whole drop")
        } else {
            let star = box(slot.starCenter(v),slot.starRadius*v.open*1.02)
            expect(clear(star) && slot.bay.contains(star),"whole star")
            let cups = slot.halves(v)
            let left = cups[0]
            let r = slot.cup/2
            let base = CGRect(x:left.x-r,y:left.y-0.25*r,width:2*r,height:1.25*r)
            expect(clear(base) && clear(box(cups[1],r)),"open halves clear of controls")
        }
    }
}
for h in [40.0,55,65,84] {
    for n in [1,2,6,21] {
        var x = 12.0
        var bottom = [CGRect]()
        var side = [CGRect]()
        var y = 24.0
        for i in 0..<n {
            let w = 0.86*h*Double(1+i%3)+Double(i%3)*10
            bottom.append(CGRect(x:x,y:6,width:w,height:h))
            x += w+10
            let length = h*(0.8+Double(i%3)*0.45)
            side.append(CGRect(x:3,y:y,width:h+6,height:length))
            y += length+6
        }
        let b = [CGRect(x:x+27,y:6,width:h*0.46,height:h*0.46), CGRect(x:x+27,y:6+h*0.54,width:h*0.46,height:h*0.46)]
        let d = CGRect(x:x,y:12,width:1,height:h-12)
        check(MachineLayout(size:CGSize(width:x+45+h*0.46,height:h+12),side:false,tiles:bottom,divider:d,buttons:b,pin:nil),b+[d])
        let mid = (h+12)/2
        let p = CGRect(x:mid-8,y:4,width:16,height:16)
        let line = CGRect(x:10,y:y,width:h-8,height:1)
        let controls = [CGRect(x:mid-20,y:y+7,width:18,height:18),CGRect(x:mid+2,y:y+7,width:18,height:18)]
        check(MachineLayout(size:CGSize(width:h+12,height:y+33),side:true,tiles:side,divider:line,buttons:controls,pin:p),controls+[line,p])
    }
}

for side in [false,true] {
    let size = side ? CGSize(width:77,height:210) : CGSize(width:230,height:77)
    let tiles = [CGRect(x:4,y:24,width:60,height:48),CGRect(x:side ? 4 : 90,y:side ? 95 : 24,width:60,height:48)]
    let m = MachineLayout(size:size,side:side,tiles:tiles,divider:nil,buttons:[],pin:nil)
    expect(m.windows.contains { $0.midX > 64 && $0.midX < 90 || $0.midY > 72 && $0.midY < 95 },"wide gap has glass")
}
