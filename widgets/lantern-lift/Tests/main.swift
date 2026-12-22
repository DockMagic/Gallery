var f = Flight()
f.start()
f.advance(1,direction:1,target:nil)
expect(f.elapsed == 0 && f.clock == "2:00","ignore sleep")
f.advance(0.2,direction:1,target:nil)
expect(f.x > 195 && f.angle < 0,"steer right and swing")
f.advance(0.25,direction:0,target:0)
expect(f.x < 200,"mouse takes over")
var p = Flight.restore(f.saved)
p.advance(0.1,direction:0,target:nil)
expect(p.phase == .paused && p.elapsed == f.elapsed && p.best == f.best,"restore paused")
expect(Flight.restore("junk").phase == .ready,"invalid data")
p.start()
expect(p.phase == .flying && p.elapsed == f.elapsed,"resume")
for i in 0...2 {
 var h = Flight(phase:.flying,height:28.5+22*Double(i),x:i==1 ? 350 : 40,best:500)
 h.advance(0.03,direction:0,target:nil)
 expect(h.phase == .bumped,"hazard collision")
 h.start()
 expect(h.height == 0 && h.best == 500,"restart")
}
var s = Flight(phase:.flying,height:39,x:182)
s.advance(0.03,direction:0,target:nil)
expect(s.shield > 3.9 && s.collected == 0,"pickup")
var expired = s
expired.x = 60
for _ in 0..<41 { expired.advance(0.1,direction:0,target:nil) }
expect(expired.shield == 0 && expired.phase == .flying,"expiry")
s.height=50.5
s.advance(0.03,direction:0,target:300)
s.x=300
s.advance(0.03,direction:0,target:nil)
expect(s.phase == .flying && s.shield == 0 && s.cleared == 1,"shield absorbs one bump")
for boost in [false,true] {
 var a = Flight()
 a.start()
 for _ in 0..<3700 {
 let i = max(0,Int((a.height-11)/22))
 a.advance(1.0/30,direction:0,target:boost ? a.pocket(i) : a.lane(i)+(a.left(i) ? -30 : 30))
 }
 expect(a.phase == .finished && a.clock == "0:00" && a.elapsed == 120,"time limit")
 expect(boost ? a.best > 1200 : a.best == 1020,"lift and distance")
 expect(Flight.restore(a.saved).best == a.best,"record saved")
}
