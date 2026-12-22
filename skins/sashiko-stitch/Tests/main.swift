import SwiftUI
for side in [true,false] {
    for length in [65.0,115,420,873,1700] {
        let size = side ? CGSize(width:56,height:length) : CGSize(width:length,height:56)
        let plan = StitchPlan(size:size,side:side)
        let paths = plan.panels()
        expectEqual(paths.count,plan.count)
        expectEqual(plan.phase(12),0.5)
        expectEqual(plan.phase(Double(plan.count)*24),0)
        for p in paths {
            expect(CGRect(origin:.zero,size:size).insetBy(dx:-0.01,dy:-0.01).contains(p.boundingRect),"whole embroidery")
            expect(!p.trimmedPath(from:0,to:0.3).isEmpty,"stitches appear")
        }
    }
}
for w in [40.0,51,170,300] {
    let r = CGRect(x:3,y:7,width:w,height:48)
    let p = embroidery(r)
    expectEqual(p.boundingRect,r)
    let duration = max(9,(w+48)/9)
    expect(abs(needlePhase(tile:r,elapsed:duration)-0.055)<0.001,"needle wraps")
    let points = (0..<8).map { i in
        p.trimmedPath(from:0,to:needlePhase(tile:r,elapsed:duration*Double(i)/8)).cgPath.currentPoint
    }
    expect(points.allSatisfy { r.insetBy(dx:-1,dy:-1).contains($0) },"needle follows tile")
    expect(points[0] != points[4],"needle moves")
}
// White on the brightest possible stitch under a plate, with weave and pressed tint.
let base = [0.018,0.065,0.17]
let cyan = [0.0,1.0,1.0]
for tint in [0.0,0.13,0.16] {
    var luminance = 0.0
    for i in 0..<3 {
        let plate = 0.85*base[i]+0.15
        let woven = plate*0.915+0.085
        let channel = woven*(1-tint)+cyan[i]*tint
        luminance += [0.2126,0.7152,0.0722][i]*pow((channel+0.055)/1.055,2.4)
    }
    print(1.05/(luminance+0.05))
    expect(1.05/(luminance+0.05)>4.5,"white contrast")
}
for side in [true,false] {
    for width: CGFloat in [42, 74, 105] {
        for length: CGFloat in [120, 580, 1450] {
            let size = side ? CGSize(width:width,height:length) : CGSize(width:length,height:width)
            let divider = side ? CGRect(x:10,y:length-38,width:width-20,height:1)
                               : CGRect(x:length-38,y:10,width:1,height:width-20)
            let plan = StitchPlan(size:size,side:side,divider:divider)
            let pin = side ? CGRect(x:width/2-7,y:3,width:14,height:14) : nil
            let patch = plan.patch(pin:pin)
            expect(!patch.intersects(pin ?? .null),"patch clears pin")
            expect(CGRect(origin:.zero,size:size).contains(patch),"whole patch")
            expect(!plan.endSeam.boundingRect.intersects(divider),"hem clears divider")
            for p in plan.panels() {
                let bounds = p.boundingRect.insetBy(dx:-1.4,dy:-1.4)
                expect(!bounds.intersects(divider),"thread clears divider")
            }
        }
    }
}
