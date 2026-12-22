import Foundation

for side in [true,false] {
    for width: CGFloat in [34,50,58,82] {
        for count in [1,2,6,24] {
            func rect(_ x: CGFloat,_ length: CGFloat) -> CGRect {
                side ? CGRect(x:0,y:x,width:width,height:length) : CGRect(x:x,y:0,width:length,height:width)
            }
            let tiles = (0..<count).map { rect(20+CGFloat($0)*width,width-4) }
            let end = 20+CGFloat(count)*width
            let pattern = Pattern(side:side,size:rect(0,end+40).size,tiles:tiles,controls:[rect(0,18),rect(end,1),rect(end+4,30)])
            expect(!pattern.flowers.isEmpty,"Flowers present")
            for p in pattern.flowers {
                expect(pattern.axis(p)-pattern.radius >= 18 && pattern.axis(p)+pattern.radius <= end,"Clear controls")
                expect(pattern.radius < width/2,"Fits cloth")
            }
            for t in tiles {
                let mid = side ? t.midY : t.midX
                let distance = abs(pattern.axis(pattern.flowers[pattern.nearest(t)!])-mid)
                expect(pattern.flowers.allSatisfy { abs(pattern.axis($0)-mid) >= distance },"Closest flower")
            }
        }
    }
}
expectEqual(Pattern.fill(0),0)
expectEqual(Pattern.fill(1.8),0.5)
expectEqual(Pattern.fill(5),1)
func luminance(_ rgb:[Double]) -> Double {
    zip(rgb,[0.2126,0.7152,0.0722]).reduce(0) { $0 + $1.1*pow(($1.0+0.055)/1.055,2.4) }
}
for ink in [[0.20,0.09,0.045],[0.31,0.15,0.08]] {
    let ratio = (luminance([1,0.975,0.89])+0.05)/(luminance(ink)+0.05)
    print("Ivory contrast",ratio)
    expect(ratio>4.5,"Readable")
}
expectEqual(Pattern.stitches(0),3)
expectEqual(Pattern.stitches(2),8)
expectEqual(Pattern.stitches(3.6),12)
expectEqual(Pattern.stitches(90),12)
expectEqual(Pattern.turn(5),1.2)
for side in [true,false] {
    let frames = [0,100,200].map { x in
        side ? CGRect(x:0,y:x,width:60,height:50) : CGRect(x:x,y:0,width:50,height:60)
    }
    let p = Pattern(side:side,size:side ? CGSize(width:60,height:250) : CGSize(width:250,height:60),tiles:frames,controls:[])
    expectEqual(p.flowers.count,2)
    for f in p.flowers {
        let box = CGRect(x:f.x-p.radius,y:f.y-p.radius,width:p.radius*2,height:p.radius*2)
        expect(!frames.contains(where: { $0.intersects(box) }),"Large flowers fit open seams")
    }
}
for surface in [[1.0,0.84,0.69],[0.9,0.72,0.52]] {
    expect((luminance(surface)+0.05)/(luminance([0.31,0.15,0.08])+0.05)>4.5,"Warm hover contrast")
}
