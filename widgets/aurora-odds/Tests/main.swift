import Foundation
let live = Reading.parse(sample("now.json"))
let history = Reading.parse(sample("noaa-planetary-k-index.json"))
let forecast = Reading.parse(sample("noaa-planetary-k-index-forecast.json"),forecast:true)
print(live.count,history.count,forecast.count,live.last as Any,forecast.first as Any)
expect(!live.isEmpty && history.count >= 24 && !forecast.isEmpty,"real feeds")
let testData = Data("""
[{"time_tag":"2024-02-29 23:59:00","Kp":"4.33"},{"time_tag":"2024-02-29T23:59:00Z","Kp":5},{"time_tag":"bad","kp":4},{"time_tag":"2024-02-29T21:00:00","kp":10},{"time_tag":"2024-02-29T18:00:00","kp":-1}]
""".utf8)
let date = ISO8601DateFormatter().date(from:"2024-03-01T00:00:00Z")!
let before = date.addingTimeInterval(-60)
let point = Reading(date:before,kp:5)
expectEqual(Reading.parse(testData),[point])
expectEqual(Reading.parse(Data()),[])
expectEqual(SkyState.slot(before),date.addingTimeInterval(-10800))
expectEqual(stamp(before),"Feb 29, 23:59")
expectEqual(point.edge,56)
expectEqual(point.verdict(51),"Unlikely")
expectEqual(point.verdict(-52),"Possible")
expectEqual(point.verdict(56),"Go outside")
expectEqual(point.verdict(90),"Possible")
expectEqual(Reading(date:date,kp:0).edge,66)
expectEqual(Reading(date:date,kp:9).edge,48)
var state = SkyState()
expect(!state.accept(Reading(date:before.addingTimeInterval(-60),kp:4),at:date),"baseline")
expect(state.accept(point,at:date),"crossing")
expect(!state.accept(point,at:date),"duplicate")
expect(!state.accept(Reading(date:date,kp:6),at:date),"stays high")
expect(!state.accept(point,at:date),"out of order")
expect(!point.fresh(date.addingTimeInterval(1800)),"stale")
expect(!point.fresh(before.addingTimeInterval(-1)),"future")
state.latitude = 67
state.threshold = 7
state.alerts = false
expect(!state.accept(Reading(date:date.addingTimeInterval(60),kp:8),at:date.addingTimeInterval(60)),"muted")
state.history = history
state.forecast = forecast
expectEqual(SkyState.restore(state.encoded),state)
expectEqual(SkyState.restore("broken"),SkyState())
let demo = SkyState.demo(date)
expectEqual(demo.bars(date,future:false).compactMap{$0}.count,24)
expectEqual(demo.bars(date,future:true).first!,demo.forecast.first)
expectEqual(demo.bars(date.addingTimeInterval(10800),future:false).last!,nil)
if let now = live.last?.date {
    print("Available bars",state.bars(now,future:false).compactMap{$0}.count,state.bars(now,future:true).compactMap{$0}.count)
}
