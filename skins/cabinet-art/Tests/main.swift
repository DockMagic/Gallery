import Foundation

for i in 0...480 {
    let t = Double(i)/6
    let a = Panel.light(t)
    expect(a >= 0.049 && a <= 0.731, "glow opacity bounds")
    expect(abs(a-Panel.light(t+8)) < 0.00001, "eight second cycle")
    expect(abs(a-Panel.light(t+1/6)) < 0.046, "gentle steps")
}
expect(Panel.light(2) > Panel.light(6)+0.65, "visible breathing")
expect(Panel.lean(.zero,nil) == .zero, "upright at rest")
for p in [CGPoint(x:-20,y:0),CGPoint(x:3,y:400),CGPoint(x:20,y:-8)] {
    let v = Panel.lean(.zero,p)
    expect(abs(hypot(v.x,v.y)-1)<0.00001 && v.x*p.x+v.y*p.y>0,"leans toward tile")
}
for n in [1,2,6,24] {
    let end = CGFloat(n)*54+8
    let bottom = CGSize(width:end+55,height:50)
    var occupied = (0..<n).map { CGRect(x:8+54*$0,y:5,width:48,height:40) }
    occupied += [CGRect(x:end,y:10,width:1,height:30),CGRect(x:end+17,y:5,width:19,height:40)]
    let vertical = CGSize(width:56,height:end+50)
    var stack = (0..<n).map { CGRect(x:3,y:18+54*$0,width:50,height:50) }
    stack += [CGRect(x:22,y:3,width:12,height:12),CGRect(x:10,y:end+11,width:36,height:1),CGRect(x:10,y:end+17,width:36,height:30)]
    for (size,side,frames) in [(bottom,false,occupied),(vertical,true,stack)] {
        if let slot = Panel.socket(size,side:side,blocked:frames) {
            expect(CGRect(origin:.zero,size:size).contains(slot),"whole lever")
            expect(!frames.contains(where:{$0.intersects(slot)}),"hardware clear")
            expect(slot.width >= 14 && slot.height >= 15,"recognizable size")
        } else { expect(false,"missing lever") }
    }
}
for side in [true,false] {
    for count in [1,2,6,24] {
        let size = side ? CGSize(width:56,height:54*count+58) : CGSize(width:54*count+63,height:50)
        let frames: [CGRect] = (0..<count).map { i in
            side ? CGRect(x:3,y:18+54*i,width:50,height:50) : CGRect(x:12+54*i,y:5,width:44,height:40)
        }
        let hardware = side ? [CGRect(x:22,y:3,width:12,height:12),CGRect(x:10,y:19+54*count,width:36,height:1),CGRect(x:10,y:25+54*count,width:36,height:30)] : [CGRect(x:8+54*count,y:10,width:1,height:30),CGRect(x:25+54*count,y:5,width:19,height:40)]
        if let slot = Panel.socket(size,side:side,blocked:frames+hardware) {
            let rest = Panel.parts(slot,nil,side:side)
            for (i,r) in frames.enumerated() {
                let parts = Panel.parts(slot,CGPoint(x:r.midX,y:r.midY),side:side)
                expect(slot.insetBy(dx:-0.001,dy:-0.001).contains(parts.cap) && slot.insetBy(dx:-0.001,dy:-0.001).contains(parts.base),"ball and base fit")
                expect(parts.cap.width >= 10 && parts.base.width >= 14,"lever size")
                expect(hypot(parts.cap.midX-rest.cap.midX,parts.cap.midY-rest.cap.midY)>2,"visible tilt")
                if let b = Panel.buttonBox(r,i == 0 ? nil : frames[i-1],side:side,size:size,blocked:hardware+[slot]) {
                    expect(b.width >= 12 && b.width <= 14 && b.width == b.height,"full-size round button")
                    expect(!frames.contains(where:{$0.insetBy(dx:4,dy:4).intersects(b)}),"text clear")
                    expect(!(hardware+[slot]).contains(where:{$0.intersects(b)}),"no overlap")
                } else {expect(false,"button missing")}
            }
        }
    }
}
// A particularly narrow end margin still protects the first label.
let tight = CGRect(x:8,y:5,width:48,height:40)
if let b = Panel.buttonBox(tight,nil,side:false,size:CGSize(width:110,height:50),blocked:[]) {
    expect(!tight.insetBy(dx:4,dy:4).intersects(b) && b.width >= 10,"tight first margin")
} else {expect(false,"tight end button")}
