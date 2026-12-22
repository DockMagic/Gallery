import Foundation

for i in 0..<40 {
    expect((0..<1).contains(Pigment.hue(i)), "valid hue")
    expect(abs(Pigment.hue(i)-Pigment.hue(i+1)) > 0.35, "distinct neighbours")
    for step in 0...80 {
        let t = Double(step)/8
        let light = Pigment.shine(t,i)
        expect(abs(light)<=0.171 && abs(light-Pigment.shine(t+10,i))<0.00001, "ten-second glint stays on paint")
    }
}
for j in 0..<10 {
    let end = Pigment.reach(1,j)
    expect(end>=0.85 && end<1 && Pigment.reach(0.5,j)==end/2, "bristle sweep")
}
for side in [false,true] {
    for count in [1,2,6,18] {
        var tiles = [CGRect]()
        for i in 0..<count {
            let pos = CGFloat(i)*80
            tiles.append(side ? CGRect(x:3,y:24+pos,width:71,height:74) : CGRect(x:12+pos,y:6,width:70,height:65))
        }
        let end = CGFloat(count)*80
        let size = side ? CGSize(width:77,height:end+64) : CGSize(width:end+90,height:77)
        let reserved = side ? [CGRect(x:26,y:0,width:25,height:23),CGRect(x:5,y:end+24,width:67,height:40)] : [CGRect(x:end+10,y:14,width:3,height:48),CGRect(x:end+38,y:4,width:32,height:32),CGRect(x:end+38,y:40,width:32,height:32)]
        let plan = StudioLayout(size:size,side:side,tiles:tiles,reserved:reserved)
        expect(!plan.dabs.isEmpty,"paint present")
        expect(plan.dabs.contains { $0.height>=28 && (side ? $0.maxX<=26 : $0.minX>end+13) }, "large wet pool by controls")
        expect(plan.splashes.contains { $0.height>=20 && (side ? $0.minX>=51 : $0.minX>end+13) }, "dry splash by controls")
        if count>=6 { expect(plan.dabs.contains { $0.width>=40 }, "broad pool between tiles") }
        expectEqual(plan.brushes.count,side ? min(2,count):2)
        var blocked = reserved
        for r in plan.dabs + plan.splashes + plan.brushes {
            expect(CGRect(origin:.zero,size:size).contains(r),"whole decoration")
            expect(!blocked.contains{$0.intersects(r)},"clear controls and other tools")
            blocked.append(r)
        }
    }
}
