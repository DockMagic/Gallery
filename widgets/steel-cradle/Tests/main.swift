import Foundation
let defaults = Settings()
expect(!defaults.sound,"Silent at launch")
expectEqual(Settings.read(nil),defaults)
expectEqual(Settings.read("[]"),defaults)
expectEqual(Settings.read("broken"),defaults)
expectEqual(Settings.read(#"{"length":22}"#).length,22)
expectEqual(Settings.read(#"{"finish":"retired"}"#).finish,.mirror)
expect(!Settings.read(#"{"sound":1}"#).sound,"Require actual opt-in")
let odd = Settings.read(#"{"length":1e200,"loss":-999}"#)
expectEqual(odd.length,40)
expectEqual(odd.loss,10)
let custom = Settings(length:23,loss:55,finish:.bronze,sound:true)
expectEqual(Settings.read(custom.saved),custom)
let rig = Rig(size:CGSize(width:368,height:190),length:30)
expectEqual(rig.pull(0,.nan).angle,0)
expectEqual(rig.pull(rig.x(0),20).angle,0)
let midnight = Date(timeIntervalSince1970:1735689600)
for sign in [-1.0,1.0] {
    for n in 1...3 {
        let p = rig.pull(rig.x(sign<0 ? n-1 : 5-n),sign*1e200)
        expectEqual(p.count,n)
        let s = Swing(initial:p,settings:defaults,start:0)
        let q = s.quarter(p.angle)
        expect(abs(s.pose(q).angle)<0.0001,"Contact at bottom")
        let out = s.pose(q+s.quarter(-2*asin(sin(p.angle/2)*sqrt(0.8))))
        expectEqual((0..<5).filter{out.moves($0)}.count,n)
        expect(out.angle*sign<0,"Opposite end")
        expect(abs((1-cos(out.angle))/(1-cos(p.angle))-0.8)<0.00001,"Energy after impact")
        expect(s.pose(2.2*q+q).angle*sign>0,"Return")
        expect(s.pose(midnight.addingTimeInterval(120).timeIntervalSince(midnight.addingTimeInterval(-1))).done,"Long pause across year end")
        expect(!s.pose(-1).done,"Negative elapsed time")
        expect(Swing(initial:p,settings:custom,start:0).quarter(p.angle)<q,"Shorter wire swings faster")
    }
}
for size in [CGSize(width:35,height:23),CGSize(width:81,height:67),CGSize(width:223,height:120),rig.size] {
    for length in [20.0,40] {
        let r = Rig(size:size,length:length)
        expect(r.x(0)-r.reach-r.d/2>0.46*r.d,"Side clearance")
        expect(r.top+r.wire+r.d/2<size.height-0.7*r.d,"Base clearance")
    }
}
let slow = Swing(initial:Pose(angle:0.88),settings:Settings(length:40,loss:10),start:0)
expect(!slow.pose(25).done,"Low loss keeps swinging")
expect(slow.pose(65).done,"Even longest swing stops")
expectEqual(slow.pose(65).angle,0)
let smooth = Settings(length:27.45,loss:22.7,finish:.satin)
expectEqual(Settings.read(smooth.saved),smooth)
