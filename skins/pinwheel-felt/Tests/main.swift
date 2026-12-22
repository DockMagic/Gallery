import SwiftUI

for side in [true,false] {
    for count in [0,1,2,6,24] {
        var frames = [CGRect]()
        var pos: CGFloat = 5
        for i in 0..<count {
            let length = CGFloat([38,70,180][i%3])
            frames.append(side ? CGRect(x:3,y:pos,width:50,height:length) :
                                CGRect(x:pos,y:4,width:length,height:40))
            pos += length + 5
        }
        let row = Cut.row(frames,vertical:side,margin:1)
        expectEqual(row.count,count)
        for i in row.indices {
            let item = row[i]
            expectEqual(item.color,i%4)
            expect(item.path.boundingRect.width <= item.rect.width + (side ? 0 : item.knob) + 0.01,"width")
            expect(item.path.boundingRect.height <= item.rect.height + (side ? item.knob : 0) + 0.01,"height")
            if i == 0 { expectEqual(item.socket,0) }
            if i == count-1 { expectEqual(item.knob,0) }
            if i > 0 {
                let prev = row[i-1]
                expectEqual(item.socket,prev.knob)
                let gap = side ? item.rect.minY - prev.rect.maxY : item.rect.minX - prev.rect.maxX
                expect((2...3).contains(gap), "reserved edge channel")
                expect(item.socket - gap >= 8, "visible interlock")
                expect(item.rect.contains(CGPoint(x:frames[i].midX,y:frames[i].midY)), "tile centre")
                for k in 1...15 {
                    let d = CGFloat(k)*item.socket/16
                    for delta in [-0.4,0.0,0.4] {
                    let point = side ? CGPoint(x:item.rect.width*0.24+delta,y:d) : CGPoint(x:d,y:item.rect.height*0.195+delta)
                    let prior = side ? CGPoint(x:point.x,y:point.y+prev.rect.height) : CGPoint(x:point.x+prev.rect.width,y:point.y)
                    expect(prev.path.cgPath.contains(prior) && !item.path.cgPath.contains(point),"tab fits socket")
                    }
                }
            }
        }
    }
}
expectEqual(Sway(0.4,count:0).index,-1)
for i in 0..<20 {
    let t = Double(i)*17
    expectEqual(Sway(t+0.4,count:6).index,i%6)
    expect(Sway(t+0.4,count:6).amount > 0.6,"first tilt")
    expect(Sway(t+1.1,count:6).amount < -0.6,"return tilt")
    expectEqual(Sway(t+1.5,count:6).amount,0)
    expectEqual(Sway(t+16.9,count:6).index,-1)
}
func linear(_ c: Double) -> Double { pow((c+0.055)/1.055,2.4) }
for color in Card.paper {
    let rgb = NSColor(color).usingColorSpace(.sRGB)!
    let y = 0.2126*linear(rgb.redComponent)+0.7152*linear(rgb.greenComponent)+0.0722*linear(rgb.blueComponent)
    expect((y*0.72+0.05)/(linear(0.26)+0.05)>4.5,"secondary contrast")
}
