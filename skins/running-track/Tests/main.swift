import Foundation
for side in [false,true] {
    for width in [45,75,135,225] {
        let size = CGSize(width:side ? 45 : width,height:side ? width : 45)
        let box = LaneBox(CGRect(origin:.zero,size:size),side:side)
        expect(abs(box.distance(0)) < 0.0001,"start")
        expect(abs(box.distance(0.5)-0.5) < 0.0001,"opposite corner")
        expect(abs(box.distance(1)-1) < 0.0001,"one lap")
        let steps = (1...1000).map { i in
            box.distance(CGFloat(i)/1000)-box.distance(CGFloat(i-1)/1000)
        }
        let slow = steps.min() ?? 0
        let fast = steps.max() ?? 0
        expect(slow > 0 && abs(fast/slow-1.23)<0.0001,"continuous forward movement and faster straights")
        expect(box.radius*2 < min(box.rect.width,box.rect.height),"room for bends")
    }
}

for height: CGFloat in [35,45,90,225] {
    let box = LaneBox(CGRect(x:0,y:0,width:50,height:height),side:true)
    expect(box.rect.height/2-box.radius > 5.5*box.unit,"ticks stay on straight sides")
    expect(box.rect.height-2*3.45*box.unit >= 27,"space inside side frame")
    let samples = (0...69).map { box.distance(CGFloat($0)/69) }
    expect(zip(samples,samples.dropFirst()).allSatisfy { $0 < $1 },"30 fps lap advances on each frame")
}
