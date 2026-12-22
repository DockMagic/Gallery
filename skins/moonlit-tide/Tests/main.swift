import SwiftUI
for side in [true,false] {
    for width in (side ? [36.0,56,92] : [55.0,870,2400]) {
        let h = min(50,width)
        let tile = CGRect(x:0,y:0,width:min(width,176),height:h)
        var valid = true
        var low = 1.0, high = 0.0
        for frame in 0...256 {
            let t = Double(frame)/8
            let light = Tide.shimmer(t,2)
            low = min(low,light)
            high = max(high,light)
            for j in 0...32 {
                let x = width*Double(j)/32
                var previous = 1.0
                for i in [0.0,1,2] {
                    let y = Tide.depth(x,h,width,i,t,0,tile,side)
                    let idle = Tide.depth(x,h,width,i,t,0,nil,side)
                    let next = Tide.depth(x,h,width,i,t+0.125,0,tile,side)
                    valid = valid && y >= idle && y <= previous && idle >= 0 && abs(next-y)*h < 1
                    previous = y
                }
            }
        }
        expect(valid,"Layers stay ordered, rise on hover and move smoothly at width \(width)")
        expect(low < 0.01 && high > 0.99,"Shimmer cycles")
        let x = tile.midX
        expect(Tide.depth(x,h,width,0,0,0,tile,side) > Tide.depth(x,h,width,0,0,0,nil,side),"Center rises")
    }
}
func luminance(_ r:Double,_ g:Double,_ b:Double) -> Double {
    func linear(_ v:Double) -> Double { pow((v+0.055)/1.055,2.4) }
    return 0.2126*linear(r)+0.7152*linear(g)+0.0722*linear(b)
}
let secondary = luminance(0.81,0.88,0.96)
expect((secondary+0.05)/(luminance(0.105,0.266,0.42)+0.05)>4.5,"Secondary text over sea")

func checkSpace(_ size: CGSize, _ side: Bool, _ tile: CGRect, _ pin: CGRect?, _ divider: CGRect?, _ add: CGRect?, _ gear: CGRect?) {
    guard let slot = Tide.space(size,side,[tile],pin,divider,add,gear) else {
        expect(false,"Expected room for moon")
        return
    }
    let occupied = [tile,pin,divider,add,gear].compactMap { $0 }
    expect(!occupied.contains { $0.intersects(slot) }, "Clear of all content")
    let count = max(3,min(12,Int(slot.height/5.4)))
    var valid = true
    for frame in 0...192 {
        let t = Double(frame)/8
        for j in 0..<count {
            let stroke = Tide.stroke(slot,t,j,count)
            valid = valid && slot.contains(stroke)
        }
        valid = valid && Tide.stroke(slot,t,0,count).width < Tide.stroke(slot,t,count-1,count).width
    }
    expect(valid,"Tapered reflection stays inside the gap")
}
for w in [104.0,874,2400] {
    checkSpace(CGSize(width:w,height:50),false,CGRect(x:8,y:4,width:w-68,height:40),nil,
               CGRect(x:w-52,y:10,width:1,height:28),CGRect(x:w-35,y:4,width:19,height:19),
               CGRect(x:w-35,y:26,width:19,height:19))
    for i in [0.0,1,2] {
        expect(Tide.depth(w,50,w,i,0,0,nil,false)>0,"No taper at right edge")
    }
}
for h in [100.0,422,1600] {
    checkSpace(CGSize(width:56,height:h),true,CGRect(x:3,y:18,width:50,height:h-56),
               CGRect(x:22,y:4,width:12,height:12),nil,nil,nil)
}
