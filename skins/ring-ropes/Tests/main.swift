import Foundation

let pull = RopePull(start: 0, from: 0, pressed: false, release: false)
let press = RopePull(start: 0, from: 1, pressed: true, release: false)
let hold = RopePull(start: 0, from: 0, pressed: true, release: false)
let release = RopePull(start: 0, from: 0.94, pressed: false, release: true)
expectEqual(pull.position(0), 0)
expectEqual(pull.position(0.3), 1)
expectEqual(pull.position(1.5), 0)
expectEqual(press.position(0.18), 0)
expectEqual(hold.position(0.18), 0.94)
expectEqual(release.position(0), 0.94)
expectEqual(release.position(1.2), 0)

let wide = RingLayout(tile: CGRect(x:12,y:6,width:273,height:65),
                      size: CGSize(width:1400,height:77), side:false)
for (i, peak) in [8.0,-5,3,-2,1,-0.44,0].enumerated() {
    let t = Double(i)*0.2
    expect(abs(wide.bow(0,pull.position(0.3+t))-peak) < 0.001, "hover peak \(i)")
    expect(abs(wide.bow(2,release.position(t))-0.94*peak) < 0.001, "release peak \(i)")
}

// Content estimates from the gauge, clock, chart and label previews.
func check(_ width: CGFloat, _ height: CGFloat, _ side: Bool, _ face: CGSize) {
    let size = side ? CGSize(width:width+6,height:600) : CGSize(width:1450,height:height+12)
    let r = CGRect(x:side ? 3 : 12,y:side ? 75 : 6,width:width,height:height)
    let ring = RingLayout(tile:r, size:size, side:side)
    let rim = ring.rim
    let margins = [rim.minY,ring.bounds.width-rim.maxX,ring.bounds.height-rim.maxY,rim.minX]
    var clearance = CGFloat.infinity
    var padding = CGFloat.infinity
    for i in 0..<4 {
        let span = i%2 == 0 ? rim.width : rim.height
        let colored = (i%2 == 0) != side
        expect(ring.bow(i,1) >= 5, "minimum travel on edge \(i) at \(r.size)")
        expect(ring.bow(i,-0.625) < ring.bow(i,-0.25), "shrinking reverse swing")
        for frame in 0...150 {
            let amount = pull.position(Double(frame)/100)
            let rise = ring.bow(i,amount)
            let w = (colored ? ring.thickness : ring.endWidth)*(1-max(0,amount)*0.16)
            padding = min(padding, margins[i]-rise-w*0.575)
            let gap = (i%2 == 0 ? rim.height-face.height : rim.width-face.width)/2
            clearance = min(clearance, gap+rise-w*0.575)
            let cuff = ring.bindingLength(span,amount,linen: !colored)
            expect(cuff > 0 && cuff <= span*(colored ? 0.22 : 0.13), "binding leaves visible body")
        }
    }
    print(r.size, ring.travel, "face gap",clearance,"outer gap",padding)
    expect(padding > 0, "stroke fits")
    expect(clearance >= (ring.compact ? 2.5 : 3), "clear of content")
}
check(273,65,false,CGSize(width:261,height:32))
check(63,65,false,CGSize(width:46,height:46))
check(71,65,false,CGSize(width:25,height:32))
check(71,69,true,CGSize(width:38,height:35))
check(71,53,true,CGSize(width:39,height:39))
check(71,82,true,CGSize(width:43,height:40))
check(45,45,false,CGSize(width:27,height:27))
check(225,45,false,CGSize(width:213,height:19))
check(55,45,true,CGSize(width:31,height:31))
check(88,88,false,CGSize(width:62,height:62))
check(88,110,true,CGSize(width:49,height:44))
