import Foundation
for length: CGFloat in [65,120,350,900,2400] {
    for depth: CGFloat in [36,58,90] {
        let a = Colony.field(CGSize(width:length,height:depth),side:false)
        let b = Colony.field(CGSize(width:depth,height:length),side:true)
        expectEqual(a.count,b.count)
        expect(!a.isEmpty,"patches on short Docks")
        expect(Colony.nearest(a,to:nil) == nil,"no idle focus")
        for (p,q) in zip(a,b) {
            expectEqual(p.center.x,q.center.y)
            expectEqual(p.center.y,q.center.x)
            expect(p.radius > 0 && p.radius*Colony.spread < depth/3,"small growth")
            expectEqual(Colony.nearest(a,to:CGRect(origin:p.center,size:.zero)),p.id)
        }
        for x in stride(from:CGFloat(0),to:length,by:17) {
            let rect = CGRect(x:x-20,y:0,width:40,height:depth)
            let idx = Colony.nearest(a,to:rect)!
            func dist(_ p: Colony) -> CGFloat { hypot(p.center.x-x,p.center.y-depth/2) }
            expect(a.allSatisfy { dist($0) >= dist(a[idx]) },"closest patch")
        }
    }
}
expect((0.25...0.5).contains(Colony.duration),"brief easing")
expect((1.05...1.2).contains(Colony.spread),"subtle expansion")
func luminance(_ rgb:Int, _ factor:Double) -> Double {
    func linear(_ shift:Int) -> Double {
        let v = Double((rgb >> shift)&255)*factor/255
        return v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*linear(16)+0.7152*linear(8)+0.0722*linear(0)
}
for ink in [0x172522,0x2e403c] {
    let ratio = (luminance(0xe9eeec,0.73)+0.05)/(luminance(ink,1)+0.05)
    print("Contrast over black substrate",ratio)
    expect(ratio >= 4.5,"legible text")
}
