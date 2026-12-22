import SwiftUI

expect(WinePhase(age:0,released:nil).draw < 0.3,"Start with a partial stroke")
expect(WinePhase(age:0.31,released:nil).draw == 1,"Complete the ring")
expect(WinePhase(age:1,released:nil).wet > WinePhase(age:3,released:nil).wet,"Highlight dries")
expect(WinePhase(age:4,released:nil).wet == 0,"Stop shine")
expect(WinePhase(age:10,released:nil).opacity == 1,"Still visible while hovering")
expect(WinePhase(age:2,released:1.6).opacity > 0.3,"Leave a trail")
expect(WinePhase(age:4,released:3.2).opacity == 0,"No permanent trace")
for size in [CGSize(width:52,height:50), CGSize(width:48,height:245), CGSize(width:245,height:40), CGSize(width:12,height:12)] {
    let frame = CGRect(origin:CGPoint(x:5,y:3),size:size)
    let path = wineLoop(frame)
    expect(frame.insetBy(dx:-0.5,dy:-0.5).contains(path.boundingRect),"Fits the tile")
    expect(path.boundingRect.width >= size.width-1 && path.boundingRect.height >= size.height-1,"Full span")
    expect(path.contains(CGPoint(x:frame.midX,y:frame.midY)),"Surrounds center")
}
var a = Grain(), b = Grain()
for _ in 0..<1000 {
    let x = a.next()
    expect(x == b.next() && x >= 0 && x < 1,"Stable texture")
}
func luminance(_ rgb: [Double]) -> Double {
    let v = rgb.map { pow(($0/255+0.055)/1.055,2.4) }
    return 0.2126*v[0]+0.7152*v[1]+0.0722*v[2]
}
let brightest = [29.0,9,7].map { 0.69*$0 + 0.31*255 }
for text in [[255.0,245,215],[255,226,181]] {
    let ratio = (luminance(text)+0.05)/(luminance(brightest)+0.05)
    print(ratio)
    expect(ratio > 4.5,"Cream on brightest possible plate")
}

for side in [true,false] {
    for n in [1,3,12,32] {
        let span = CGFloat(n*60)
        let size = side ? CGSize(width:56,height:span+54) : CGSize(width:span+68,height:48)
        let bounds = CGRect(origin:.zero,size:size)
        let tiles = (0..<n).map { i -> CGRect in
            let t = CGFloat(i*60)
            return side ? CGRect(x:3,y:18+t,width:50,height:56) : CGRect(x:8+t,y:4,width:54,height:40)
        }
        let pin: CGRect? = side ? CGRect(x:22,y:3,width:12,height:12) : nil
        let divider = side ? CGRect(x:10,y:span+18,width:36,height:1) : CGRect(x:span+9,y:10,width:1,height:28)
        let buttons = [0,20].map { offset -> CGRect in
            side ? CGRect(x:10+offset,y:Int(span)+30,width:16,height:16) :
                CGRect(x:Int(span)+34,y:offset+4,width:19,height:19)
        }
        let slots = endSpaces(bounds,side:side,tiles:tiles,pin:pin,divider:divider,buttons:buttons)
        expect(!slots.leaves.isEmpty,"Leaf at end")
        expect(slots.corks.count == (side ? 2:1),"Corks beside controls")
        let obstacles = tiles + buttons + [divider] + [pin].compactMap { $0 }
        for slot in slots.leaves + slots.corks {
            expect(bounds.insetBy(dx:2,dy:2).contains(slot),"Whole inside rim")
            expect(!obstacles.contains { $0.intersects(slot) },"No decoration under content")
        }
    }
}
