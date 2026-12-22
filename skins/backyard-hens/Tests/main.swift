import Foundation

for side in [false,true] {
    for count in 1...30 {
        let length = CGFloat(count*56+54)
        let size = side ? CGSize(width:56,height:length) : CGSize(width:length,height:50)
        var tiles = [CGRect]()
        for i in 0..<count {
            let a = CGFloat(16+56*i)
            tiles.append(side ? CGRect(x:3,y:a,width:50,height:53) : CGRect(x:a,y:5,width:50,height:40))
        }
        let end = side ? CGRect(x:0,y:length-38,width:56,height:38) : CGRect(x:length-38,y:0,width:38,height:50)
        let spots = Coop.arrange(tiles,size:size,side:side,blocked:[end])
        expectEqual(spots.count,min(5,max(1,count-1)),"fitted flock")
        expectEqual(spots.filter{$0.kind == .chick}.count,count >= 3 ? 1 : 0,"chick")
        for (i,spot) in spots.enumerated() {
            if spot.kind == .hen {expect(Coop.nearest(spots,to:spot.center) == i,"nearest hen")}
            expect(!end.contains(spot.center),"controls")
        }
    }
}
for i in 0...3000 {
    let t = Double(i)/100
    let pose = Coop.pose(t,age:t,birds:[0,1,2,4],nearest:2)
    expect((0...1).contains(pose.lift) && (0...1).contains(pose.dip),"range")
    expect(pose.lift*pose.dip == 0,"one action")
    if t < 1.65 {expect(pose.actor == 2,"hover wins")}
}
expect(Coop.pose(0.4,age:9,birds:[0],nearest:nil).dip > 0.99,"peck")
expect(Coop.pose(3,age:9,birds:[0],nearest:nil).actor == nil,"rest")
expect(Coop.pose(3,age:0.27,birds:[0],nearest:0).lift > 0.99,"hop")
func luminance(_ n:Int) -> Double {
    func channel(_ shift:Int) -> Double {
        let v = Double(n >> shift & 255)/255
        return v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for ink in [0x311b17,0x583323] {
    let ratio = (luminance(0xe3c498)+0.05)/(luminance(ink)+0.05)
    print(ratio)
    expect(ratio >= 4.5,"warm plate contrast")
}
