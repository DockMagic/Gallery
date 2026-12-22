import Foundation
for w in [16,32,56,110,390,1400] {
    for h in [16,32,56,140,800] {
        let box = CGRect(x:3,y:4,width:w,height:h)
        let dots = Paint.wreath(box,spacing:7)
        expectEqual(dots.map{$0.x}.min(),box.minX,"left")
        expectEqual(dots.map{$0.x}.max(),box.maxX,"right")
        expectEqual(dots.map{$0.y}.max(),box.maxY,"bottom")
        expectEqual(dots.map{$0.y}.min(),box.minY,"top")
        for (i,p) in dots.enumerated() {
            let q = dots[(i+1)%dots.count]
            let gap = hypot(q.x-p.x,q.y-p.y)
            expect(gap >= 4.5 && gap <= 11,"dot spacing")
        }
    }
}
for tick in 0...32 {
    let t = Double(tick)/8
    let a = Paint.pulse(t,2)
    expect(a >= 0.87 && a <= 1.13,"gentle pulse")
    expect(abs(Paint.pulse(t+4,2)-a)<0.00001,"four second cycle")
}
expect(Paint.pulse(1,0) > Paint.pulse(3,0),"motion visible")
func luminance(_ r:Double,_ g:Double,_ b:Double) -> Double {
    func linear(_ x:Double) -> Double { x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4) }
    return 0.2126*linear(r)+0.7152*linear(g)+0.0722*linear(b)
}
for ink in [luminance(0.035,0.13,0.32),luminance(0.16,0.28,0.46)] {
    let contrast = (luminance(0.96,0.83,0.61)+0.05)/(ink+0.05)
    print(contrast)
    expect(contrast>4.5,"cream contrast")
}
for width in [32, 72, 260, 1000] {
    let ring = Paint.wreath(CGRect(x:0,y:0,width:width,height:60),spacing:7)
    let steps = Paint.revealSteps(ring.count)
    expectEqual(steps.first,1,"starts with one dot")
    expectEqual(steps.last,ring.count,"completes the ring")
    expectEqual(steps.count,ring.count,"one step per dot")
    let delay = Paint.delay(ring.count)
    expect(delay >= 17_000_000 && delay <= 36_000_000,"visible step interval")
}
for length in [150.0, 1334.0] {
    let size = CGSize(width:length,height:71)
    let divider = CGRect(x:length-80,y:14,width:1,height:43)
    let add = CGRect(x:length-55,y:10,width:22,height:22)
    let stops = [divider.insetBy(dx:-3,dy:-3),add.insetBy(dx:-1.5,dy:-1.5)]
    let center = CGPoint(x:(stops[0].maxX+stops[1].minX)/2,y:35.5)
    let r = Paint.availableRadius(center,size,[],stops,13)
    expect(r >= 8,"room for main sun")
    expect(center.x-r >= divider.maxX+3 && center.x+r <= add.minX-1.5,"clear divider and button")
    expect(Paint.availableRadius(CGPoint(x:3,y:12),size,[],[],13)<5,"skip clipped suns")
}
for height in [210,1200] {
    let tiles = [CGRect(x:5,y:26,width:67,height:98),CGRect(x:5,y:128,width:67,height:72)]
    for x in [7.0,70.0] {
        let r = Paint.availableRadius(CGPoint(x:x,y:126),CGSize(width:77,height:height),tiles,[],13)
        expect(r >= 5 && r <= 5.3,"sun fits side gap")
    }
}
