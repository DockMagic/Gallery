import Foundation
for side in [true,false] {
    for length in [60.0,410,1200] {
        for lane in [9.0,61] {
            let path = Route(side:side,lane:side ? lane:9,low:24,high:length)
            let count = length-24 > 560 ? 3:2
            let tile = CGRect(x:4,y:side ? length-38:4,width:62,height:42)
            let start = path.flight(0,0,count,nil)
            let trip = Trip(start:start,began:0)
            for step in 0...1200 {
                let t = Double(step)/12
                let end = path.flight(t,0,count,tile)
                let p = trip.position(end,t,path)
                if step == 0 { expectEqual(p,start) }
                if t >= 0.65 {
                    expect(hypot(p.x-end.x,p.y-end.y)<0.001,"arrival")
                    expect(abs(p.x-tile.midX)<=18 && p.y<tile.minY+7,"orbit")
                } else if side && t>0.13 && t<0.52 {
                    expect(abs(p.x-lane)<0.01,"side transit")
                }
                for i in 0..<count {
                    let q = path.flight(t,i,count,nil)
                    let axis = side ? q.y:q.x
                    expect(axis>=24 && axis<=length,"clear of controls")
                }
            }
        }
    }
}
print("100 seconds per route, short through long")
func luminance(_ rgb:Int) -> Double {
    func channel(_ shift:Int) -> Double {
        let v = Double((rgb >> shift)&255)/255
        return v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for text in [0x36200f,0x553516] {
    for background in [0xffffeb,0xfff7be,0x98c956,0xeeb652] {
        expect((luminance(background)+0.05)/(luminance(text)+0.05)>4.5,"text contrast")
    }
}
