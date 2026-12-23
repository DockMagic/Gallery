import Foundation
func check(_ condition:Bool, _ message:String) {
    expect(condition,message)
}
func close(_ a:Double,_ b:Double)->Bool { abs(a-b)<0.000001 }
if let p = Lens.portrait.limits {
    check(close(p.h,29.81190476),"full frame")
    check(close(p.near,7500/(2500+0.084*2950)),"near")
    check(close(p.far,7500/(2500-0.084*2950)),"far")
    check(p.range == "2.73 m – 3.33 m","rounding")
} else { preconditionFailure("portrait") }
check(Lens.landscape.limits?.far == .infinity,"beyond H")
check(Lens.landscape.limits?.h == 576/0.22/1000+0.024,"APS-C")
let h = Limits(30,4,Sensor.micro.circle,2).h
check(close(h,15.03),"micro")
check(Limits(30,4,0.015,h).far.isInfinite,"at H")
check(Limits(30,4,0.015,h-0.001).far.isFinite,"below H")
check(close(Limits(30,4,0.015,h).near,h/2),"half H")
check(Lens().limits == nil,"empty")
for bad in ["NaN","-1","0","1e999","2..3",String(repeating:"9",count:10000),"0.05","100001"] {
    var lens = Lens.portrait
    lens.distance = bad
    check(lens.limits == nil,"invalid focus")
}
check(Lens.number(" 2,8 ") == 2.8,"decimal comma")
check(Lens(focal:"2001",stop:"4",distance:"10").limits == nil,"focal")
check(Lens(focal:"50",stop:"0",distance:"10").limits == nil,"stop")
for d in [0.01,0.1,3,10,1000,100000] {
    check(close(Scale.distance(Scale.position(d)),d),"scale")
}
let book = Book(draft:.portrait,saved:[.landscape,.portrait])
let raw = try book.encode()
check(try Book.read(raw) == book,"round trip")
check(try Book.read(Book().encode()).saved.isEmpty,"empty library")
check(try Book.read(#"{"sensor":"Full frame","focal":"50","stop":"2.8","distance":"3"}"#).draft == .portrait,"legacy")
check((try? Book.read("{")) == nil,"broken data")
let calendar = Calendar(identifier:.gregorian)
if let date = calendar.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59)),
   let next = calendar.date(byAdding:.minute,value:1,to:date) {
    check(calendar.component(.day,from:next)==1 && calendar.component(.month,from:next)==3,"midnight")
    check(try Book.read(raw).saved == book.saved,"no date expiration")
}
print("Optics, scale, input and storage passed")
