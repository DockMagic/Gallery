import Foundation
for v in [-6.0,-1,0.001,0.72,1.35,6] {
    let s = Spin(speed:v,start:100)
    expect(abs(s.sample(100).speed-v)<1e-9,"initial speed")
    expect(abs(s.sample(100+s.coast/2).speed)<abs(v),"coasts")
    let end = s.sample(100+s.duration+1)
    expectEqual(end.speed,0)
    expectEqual(s.sample(1e8).angle,end.angle)
    expect(abs(s.sample(100+s.coast+0.12).angle-end.angle)>0.00001,"wobble")
    let dt = 0.000001
    expect(abs((s.sample(100+dt).angle-s.angle)/(2 * .pi * dt)-v)<0.00001,"turns per second")
}
expectEqual(Spin().duration,0)
func flick(_ x:Double,_ y:Double,_ dx:Double,_ dy:Double)->Double {
    Spin.flick(CGPoint(x:x,y:y),CGSize(width:dx,height:dy),radius:100)
}
expect(abs(flick(0,-80,160 * .pi,0)-1)<1e-9,"clockwise")
expect(abs(flick(0,80,160 * .pi,0)+1)<1e-9,"reverse")
expectEqual(flick(0,0,200,200),0)
expectEqual(flick(80,0,500,0),0)
expectEqual(flick(0,140,500,0),0)
expectEqual(flick(90,0,0,99999),6)
for paper in Paper.allCases {
    let s = Settings(paper:paper,best:4.25)
    expectEqual(Settings.read(s.encoded),s)
}
expectEqual(Settings.read(nil),Settings())
expectEqual(Settings.read("invalid"),Settings())
expectEqual(Settings.read(Settings(best:-1).encoded),Settings())
expectEqual(Settings.read(Settings(best:7).encoded),Settings())
