import Foundation
for h in 0..<24 {
    let expected: Sky = (6...16).contains(h) ? .day : ((17...20).contains(h) ? .dusk : .night)
    expect(Sky.at(h) == expected, "hour \(h)")
}
for sky in [Sky.day,.dusk,.night] {
    let alpha = sky == .day ? 0.32 : (sky == .night ? 0.03 : 0.49)
    func linear(_ c: Int) -> Double {
        let value = Double(c & 255)/255
        return pow((value + 0.055)/1.055,2.4)
    }
    for rgb in sky.bands {
        func channel(_ shift:Int) -> Double {
            let v = Double((rgb >> shift) & 255)*(1-alpha) + Double((0x090921 >> shift) & 255)*alpha
            return linear(Int(v.rounded()))
        }
        let lum = channel(16)*0.2126 + channel(8)*0.7152 + channel(0)*0.0722
        expect(1.05/(lum+0.05) >= 4.5,"white contrast")
    }
}
expect(City.comet(0)==0 && City.comet(4)==0.5 && City.comet(8)==nil && City.comet(96)==nil && City.comet(97)==0,"comet")
for i in 0..<80 {
    let changes = (1...204).filter { City.on(i,Double($0)) != City.on(i,Double($0-1)) }
    expect(!changes.isEmpty && changes.count <= 4,"window switches")
}
for side in [true,false] {
    for length in [40,80,351,1800] {
        for thickness in 24...96 {
            let w = CGFloat(side ? thickness : length)
            let h = CGFloat(side ? length : thickness)
            let tile = CGRect(x:0,y:0,width:w,height:h)
            let control = CGRect(x:side ? 0 : w+3,y:side ? h+3 : 0,width:16,height:16)
            let slot = tile.insetBy(dx:4,dy:0)
            let city = City(.day,CGSize(width:w,height:h),side,[slot],[control])
            expect(!city.panes.isEmpty,"windows present")
            expect(city.masonry.allSatisfy { tile.contains($0.0) && !control.intersects($0.0) },"roofs in bounds")
            expect(city.masonry.contains { $0.1 == 0x50324e },"tower present")
        }
    }
}
print("Checked palettes, motion and 584 sizes")


for side in [false,true] {
    for count in [1,2,6,20] {
        let length = CGFloat(count)*56
        let size = side ? CGSize(width:56,height:length+40) : CGSize(width:length+56,height:48)
        let tiles = (0..<count).map { i -> CGRect in
            let start = 3+CGFloat(i)*56
            return side ? CGRect(x:3,y:start,width:50,height:50) : CGRect(x:start,y:4,width:50,height:40)
        }
        let divider = side ? CGRect(x:8,y:length,width:40,height:1) : CGRect(x:length,y:8,width:1,height:32)
        let button = side ? CGRect(x:8,y:length+7,width:40,height:26) : CGRect(x:length+12,y:4,width:32,height:40)
        let city = City(.dusk,size,side,tiles,[divider,button])
        let corner = CGPoint(x:size.width-0.5,y:size.height-0.5)
        expect(city.blocks.contains { $0.contains(corner) },"sky reaches far corner")
        expect(city.masonry.contains { $0.0.contains(corner) },"roof reaches far corner")
        expect(city.fixtures.count >= count,"gutter decorations")
        for item in city.fixtures {
            expect(!tiles.contains { $0.insetBy(dx:side ? 6 : 4,dy:0).intersects(item) },"label clearance")
            expect((side ? item.maxY : item.maxX) <= length,"control clearance")
        }
    }
}
