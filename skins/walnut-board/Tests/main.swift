import SwiftUI

expect(abs(sweep(13)-0.5)<0.001,"sheen crosses midpoint")
expect(sweep(26)==sweep(0) && sweep(0) < -0.28 && sweep(25.9)>1.28,"reset outside board")
func luminance(_ rgb:Int) -> Double {
    let channels = [rgb>>16,(rgb>>8)&255,rgb&255].map { pow((Double($0)/255+0.055)/1.055,2.4) }
    return channels[0]*0.2126+channels[1]*0.7152+channels[2]*0.0722
}
for ink in [0xfff3d9,0xefd8b6] {
    expect((luminance(ink)+0.05)/(luminance(0x784527)+0.05)>4.5,"cream on lit walnut")
}
for side in [true,false] {
    for count in [1,2,6,24] {
        var tiles:[CGRect] = []
        var cursor:CGFloat = side ? 24 : 12
        for i in 0..<count {
            let len:CGFloat = i%2==0 ? 70 : 145
            tiles.append(side ? CGRect(x:3,y:cursor,width:71,height:len) : CGRect(x:cursor,y:6,width:len,height:65))
            cursor += len + (side ? 6 : 10)
        }
        let controls = side ? [CGRect(x:30,y:4,width:16,height:16),CGRect(x:15,y:cursor+2,width:46,height:1),CGRect(x:14,y:cursor+10,width:49,height:22)] : [CGRect(x:cursor+4,y:15,width:1,height:46),CGRect(x:cursor+32,y:6,width:30,height:65)]
        let layout = Layout(size:side ? CGSize(width:77,height:cursor+36) : CGSize(width:cursor+85,height:77),side:side,tiles:tiles,controls:controls)
        for i in tiles.indices {
            let (fixed,drop) = layout.stones(i)
            expect(drop != nil,"stone for hover")
            expect(!fixed.isEmpty,"resting stones")
            for s in fixed+[drop].compactMap({$0}) {
                expect(s.radius>=4 && layout.clearance(s.p)>s.radius,"whole stone clear of plates and hardware")
            }
        }
    }
}
