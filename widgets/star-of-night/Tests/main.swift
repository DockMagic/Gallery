let zone = TimeZone(secondsFromGMT:0)!
var cal = Calendar(identifier:.gregorian)
cal.timeZone = zone
let begin = cal.date(from:DateComponents(year:2024,month:1,day:1,hour:12))!
var names = Set<String>()
var repeats = 0
var hours = [Double]()
for i in 0..<1461 {
    let date = begin.addingTimeInterval(Double(i)*86400)
    let n = Night(date,zone:zone)
    names.insert(n.star.name)
    hours.append(n.hour)
    expectEqual(n.star.name,Night(date.addingTimeInterval(86399),zone:zone).star.name)
    if Night(date.addingTimeInterval(-1),zone:zone).star.name == n.star.name { repeats += 1 }
}
print(hours.min()!, hours.max()!)
expectEqual(repeats,0)
expectEqual(names.count,Beacon.all.count)
expectEqual(Night(begin.addingTimeInterval(-1),zone:zone).year,2023)
expectEqual(Night(begin,zone:TimeZone(secondsFromGMT:-3600)!).year,2023)
for s in Beacon.all {
    expect(s.chart.points.indices.contains(s.focus),"focus")
    expect(s.chart.strokes.flatMap{$0}.allSatisfy{s.chart.points.indices.contains($0)},"chart")
}
let n = Night(begin,zone:zone,sample:7)
expect(n.history.contains("2015"),"light travel")
expect(n.guide(south:true).contains("north") && n.guide(south:false).contains("south"),"direction")
let key = "test.sky"
final class Memory { var value = "bad||Rigel|Rigel" }
let memory = Memory()
@MainActor func fresh(_ key:String, _ store:Memory) -> Journal {
    let model = Journal(key)
    model.read = { _ in store.value }
    model.write = { _,value in store.value = value }
    return model
}
let j = fresh(key,memory)
await j.load()
expectEqual(j.seen.count,1)
j.toggle(n.star)
j.select(true)
await j.pending?.value
let copy = fresh(key,memory)
await copy.load()
expect(copy.south && copy.seen.contains("Sirius"),"saved")
copy.toggle(n.star)
await copy.pending?.value
let last = fresh(key,memory)
await last.load()
expectEqual(last.seen,Set(["Rigel"]))
expect(hours.min()! > 17.8 && hours.max()! < 26.2,"evening window")
let rigel = Night(begin,zone:zone,sample:4)
expect(rigel.guide(south:false).contains("42°"),"latitude and declination")
let empty = Journal("empty")
empty.read = { _ in nil }
await empty.load()
expect(empty.ready && empty.seen.isEmpty && !empty.south,"first launch")
empty.write = { _,_ in throw CocoaError(.fileWriteUnknown) }
empty.toggle(n.star)
await empty.pending?.value
expect(empty.failed,"save failure")
for i in 0..<366 {
    let sky = Night(begin.addingTimeInterval(Double(i)*86400),zone:zone)
    for south in [true,false] {
        expect(!sky.guide(south:south).contains("about -"),"above horizon")
    }
}
