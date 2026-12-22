import Foundation
expectEqual(Spice.frames * Spice.interval,900)
for i in 0..<100 {
    expectEqual(Spice.hue(i),[0xff7811,0xf53117,0xffc309,0x635aff][i%4])
}
for side in [true,false] {
    for length in [32,50,120,350] {
        let r = CGRect(x:10,y:10,width:side ? 50 : length,height:side ? length : 40)
        let tray = Spice.bounds(r,side:side)
        expectEqual(tray.midX,r.midX)
        expectEqual(tray.midY,r.midY)
        expect(side ? tray.height <= r.height : tray.width <= r.width,"stays within slot")
        var last = Spice.cloud(r,0)
        expectEqual(last.opacity,0)
        for f in 1...Spice.frames {
            let p = Spice.cloud(r,Double(f)/Double(Spice.frames))
            expect(r.contains(p.center) && p.center.y < last.center.y && p.center.x > last.center.x,"rises and drifts")
            expect(p.center.x-2.1*p.radius >= r.minX && p.center.x+2.1*p.radius <= r.maxX,"cloud fits across tray")
            expect(p.center.y < r.midY,"cloud stays in upper half")
            expect(p.radius > last.radius && p.radius < min(r.width,r.height)*0.28,"small and expanding")
            expect(f <= 3 ? p.opacity > last.opacity : p.opacity < last.opacity,"blooms then fades")
            last = p
        }
        expectEqual(last.opacity,0)
    }
}
