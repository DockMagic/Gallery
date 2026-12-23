import Foundation
var r=Round(started:true)
expect(r.shaded,"Starts safe")
r.heat=0.5
r.advance(0.3,dx:0,dy:0)
expect(abs(r.heat-0.45)<0.0001,"Six second cooling")
r.pos=CGPoint(x:40,y:40)
r.heat=0
expect(!r.shaded,"Corner in sun")
for _ in 0..<29 { r.advance(0.1,dx:0,dy:0) }
expect(!r.ended,"Alive just before deadline")
r.advance(0.1,dx:0,dy:0)
expect(r.ended,"Three seconds ends round")
let last=r.pos
r.advance(0.2,dx:1,dy:0)
expect(r.pos==last,"No movement after loss")
r=Round(started:true)
let speed=r.speed, length=r.length
for i in 1...5 {
    r.fruit=r.pos
    r.advance(0.01,dx:0,dy:0)
    expect(r.score==i && r.best==i,"Pickup and record")
    expect(Round.valid(r.fruit,radius:46) && r.fruit != r.pos,"Reachable fresh fig")
    if i<5 { expect(r.speed==speed,"No early difficulty increase") }
}
expect(r.speed>speed && r.length<length,"Five changes both rules")
expect(r.angle>2.5,"Rotates")
let back=Round.read(r.saved)
expect(back.best==5 && back.pos==r.pos && back.angle==r.angle && back.fruit==r.fruit,"Round trip")
expect(Round.read(nil).best==0 && Round.read("bad").best==0,"Missing and broken")
expect(Round.read("{\"best\":77}").best==77 && Round.read("42").best==42,"Older records")
expect(Round.read("-42").best==0,"Negative record")
r.score=Int.max
r.fruit=r.pos
r.advance(0.01,dx:0,dy:0)
expect(r.score==Int.max && r.length>0 && r.speed.isFinite,"Huge score")
let before=r.pos
r.advance(.nan,dx:1,dy:0)
r.advance(0.2,dx:.infinity,dy:0)
r.advance(86400,dx:1,dy:0)
expect(r.pos==before,"Invalid input and sleep")
let midnight=Date(timeIntervalSince1970:1709251200)
r.advance(midnight.timeIntervalSince(midnight.addingTimeInterval(-0.1)),dx:1,dy:0)
expect(abs(r.pos.x-before.x-18.2)<0.01,"Leap month midnight uses elapsed time")
r.pos=CGPoint(x:50,y:89)
r.advance(0.4,dx:1,dy:0)
expect(r.pos.x<=66,"Pillar blocks")
r.advance(0.5,dx:-1,dy:0)
expect(r.pos.x>=32,"Patio edge blocks")
print("Round checks complete")
