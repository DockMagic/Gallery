import Foundation

let epoch = 1735600000.0
var nest = Colony(founded:epoch)
expectEqual(nest.day(epoch-1),1)
expectEqual(nest.workers(epoch),9)
expectEqual(nest.count(epoch),3)
expectEqual(nest.day(epoch+86399),1)
expectEqual(nest.day(epoch+86400),2)
expectEqual(nest.day(epoch+86400*365),366)
expectEqual(nest.diary(epoch).count,1)
expectEqual(nest.diary(epoch).first!.when,epoch)
for n in 4...1400 {
    let at = epoch+Colony.completion(n)
    expectEqual(nest.count(at-0.1),n-1)
    expectEqual(nest.count(at),n)
    expectEqual(nest.progress(at),0)
    expect(nest.progress(at-0.1)>0.99,"almost finished")
}
expectEqual(nest.depth(epoch+21600-1),0)
expectEqual(nest.depth(epoch+21600),1)
expectEqual(nest.depth(epoch+21600*7),2)
expectEqual(nest.count(epoch+21600*7),13)
expectEqual(nest.progress(epoch+90),0.5)
nest.feed(at:epoch-3)
expectEqual(nest.trips.count,0)
nest.feed(at:epoch)
nest.feed(at:epoch+0.1)
expectEqual(nest.trips.count,1)
nest.feed(at:epoch+1.5)
nest.feed(at:epoch+3)
nest.feed(at:epoch+5)
expectEqual(nest.trips.count,3)
expectEqual(nest.settled(at:epoch+10.999).stored,0)
expectEqual(nest.settled(at:epoch+11).stored,1)
expectEqual(nest.settled(at:epoch+13).stored,2)
expectEqual(nest.settled(at:epoch+14).stored,3)
expectEqual(nest.workers(epoch+15),10)
expectEqual(nest.diary(epoch+11).first!.when,epoch+11)
do {
    let saved = try nest.encode()
    let reopened = try Colony.decode(saved)
    expectEqual(reopened,nest)
    let future = epoch+86400*3650
    let aged = reopened.settled(at:future)
    expectEqual(aged.trips.count,0)
    expectEqual(aged.stored,3)
    expectEqual(aged.settled(at:future),aged)
    expectEqual(aged.count(future),14606)
    let history = aged.diary(future)
    expectEqual(history.count,37)
    expectEqual(history.last!.when,epoch)
    expectEqual(history.first!.when,future)
    expectEqual(history.map(\.when),history.map(\.when).sorted(by:>))
    let roundtrip = try Colony.decode(aged.encode())
    expectEqual(roundtrip,aged)
    for bad in ["","garbage","{}","{\"founded\":1,\"stored\":-1,\"trips\":[]}","{\"founded\":1,\"stored\":0,\"trips\":[2,3,4,5]}"] {
        expect((try? Colony.decode(bad)) == nil,"reject malformed saves")
    }
} catch { expect(false,"round trip failed") }
for n in 3...50 {
    let now = epoch+Colony.completion(n)
    let level = nest.depth(now)
    let scene = Nest(nest,now,level)
    expectEqual(scene.rooms.count,level == 0 ? n : (n-7)%6)
    let mid = now+(Colony.completion(n+1)-Colony.completion(n))*0.5
    let dig = Nest(nest,mid,level)
    expect(dig.active != nil,"active digging")
    for (trail,reach) in dig.tunnels {
        expect(trail.length>0 && reach>0 && reach<=1,"valid segment")
        expectEqual(trail.at(-100),trail.points.first!)
        expectEqual(trail.at(trail.length+4),trail.points.last!)
        for d in stride(from:0.0,through:trail.length*reach,by:3.0) {
            let a = trail.at(d), b = trail.at(d+3)
            expect(hypot(b.x-a.x,b.y-a.y)<3.01,"continuous movement")
        }
    }
}
expectEqual(burst(-1),0)
expect(burst(0.4)>0.7,"scatter")
expectEqual(burst(3),0)
print("Founding, growth, dates, travel, storage, diary, paths and scatter checked")
let starting = Colony(founded:epoch)
expectEqual(try! Colony.decode(starting.encode()),starting)
var savedTrips = starting
for batch in 0..<300 {
    let t = epoch+Double(batch)*15
    savedTrips.feed(at:t)
    savedTrips.feed(at:t+2)
    savedTrips.feed(at:t+4)
    savedTrips = try! Colony.decode(savedTrips.encode())
    expectEqual(savedTrips.settled(at:t+15).stored,(batch+1)*3)
}
expect(try! savedTrips.encode().utf8.count<512,"bounded storage")
for layer in 1...80 {
    let chamber = 7+(layer-1)*6
    for index in 0..<6 {
        let moment = epoch+Colony.completion(chamber+index)+30
        let level = Nest(starting,moment,layer)
        let spine = level.tunnels[0]
        for branch in level.tunnels.dropFirst() {
            let origin = branch.0.at(0)
            let connected = zip(spine.0.points,spine.0.distances).contains { point,distance in
                point == origin && distance <= spine.1 * spine.0.length
            }
            expect(connected,"every emerging branch has a path back to the entrance")
        }
    }
}
