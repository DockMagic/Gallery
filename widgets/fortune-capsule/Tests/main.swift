import Foundation
let start = ISO8601DateFormatter().date(from:"2026-12-31T23:45:00Z")!
var b = try Book.parse(nil)
expect(b.ready(start) && b.found.isEmpty, "fresh")
b.draw(start,extra:false)
expect(!b.ready(start+3599.99) && b.ready(start+3600), "rolling hour across new year")
let pending = b
b.finish()
b.draw(start+2,extra:true)
expectEqual(b,pending)
func roundTrip(_ book:Book) throws -> Book {
    try Book.parse(String(decoding:JSONEncoder().encode(book),as:UTF8.self))
}
let restored = try roundTrip(b)
expectEqual(restored,b)
b.reveal()
b.reveal()
expectEqual(b.found.count,1)
let opened = try roundTrip(b)
expectEqual(opened,b)
b.finish()
b.draw(start+3599,extra:false)
expect(b.ticket == nil,"early")
for i in 1...12 {
    let old = b.previous
    b.draw(start+Double(i),extra:true)
    expect(b.ticket != nil && old != b.previous,"extra")
    b.reveal()
    expectEqual(b.found.count,min(6,i+1))
    b.finish()
}
expectEqual(b.next,start+3600)
b.draw(start+3600,extra:false)
expectEqual(b.next,start+7200)
b.ticket = Ticket(figure:-1,note:12)
expect((try? roundTrip(b)) == nil,"bad ids")
expect((try? Book.parse("{")) == nil,"malformed")
var r = Rotation()
for i in 0...36 {
    let a = Double(i)*Double.pi/18
    r.track(CGPoint(x:60+45*cos(a),y:60+45*sin(a)),center:60,target:2 * .pi)
    if i == 18 { expect(abs(r.value-0.5)<0.001,"half") }
}
expect(r.value>0.999,"angle wrapping")
r.track(.init(x:60,y:60),center:60,target:.pi)
expect(r.last == nil,"dead zone")
let frames = Marble.frames
expect(frames.joined().allSatisfy { (44...236).contains($0.x) && (62...167).contains($0.y) },"bounds")
print("maximum travel",frames.map { frame in zip(frame,frames[0]).map { hypot($0.x-$1.x,$0.y-$1.y) }.max()! }.max()!)
var half = Rotation()
for point in [CGPoint(x:108,y:10),CGPoint(x:206,y:108),CGPoint(x:108,y:206)] {
    half.track(point,center:108,target:.pi)
}
expect(half.value >= 0.999,"twist")
expect(frames[100].contains(where: { abs($0.vy)>0.1 }),"in motion")
