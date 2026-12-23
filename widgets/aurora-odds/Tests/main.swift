import Foundation

// Short excerpts from the three NOAA feeds used by SkyModel.load.
// json/planetary_k_index_1m.json
let liveJSON = """
[
    {"time_tag":"2026-12-23T06:31:00","kp_index":0,"estimated_kp":0.00,"kp":"0Z"},
    {"time_tag":"2026-12-23T06:32:00","kp_index":0,"estimated_kp":0.33,"kp":"0P"}
]
"""
// products/noaa-planetary-k-index.json
let historyJSON = """
[
    {"time_tag":"2026-12-16T00:00:00","Kp":1.67,"a_running":6,"station_count":8},
    {"time_tag":"2026-12-16T03:00:00","Kp":2.33,"a_running":9,"station_count":8}
]
"""
// products/noaa-planetary-k-index-forecast.json
let forecastJSON = """
[
    {"time_tag":"2026-12-16T00:00:00","kp":1.67,"observed":"observed","noaa_scale":null},
    {"time_tag":"2026-12-23T21:00:00","kp":2.33,"observed":"estimated","noaa_scale":null},
    {"time_tag":"2026-12-24T00:00:00","kp":4.33,"observed":"predicted","noaa_scale":null}
]
"""
let live = Reading.parse(Data(liveJSON.utf8))
let history = Reading.parse(Data(historyJSON.utf8))
let forecast = Reading.parse(Data(forecastJSON.utf8), forecast: true)
let utc = ISO8601DateFormatter()
expectEqual(live, [
    Reading(date: utc.date(from: "2026-12-23T06:31:00Z")!, kp: 0),
    Reading(date: utc.date(from: "2026-12-23T06:32:00Z")!, kp: 0.33)
])
expectEqual(history, [
    Reading(date: utc.date(from: "2026-12-16T00:00:00Z")!, kp: 1.67),
    Reading(date: utc.date(from: "2026-12-16T03:00:00Z")!, kp: 2.33)
])
expectEqual(forecast, [
    Reading(date: utc.date(from: "2026-12-23T21:00:00Z")!, kp: 2.33),
    Reading(date: utc.date(from: "2026-12-24T00:00:00Z")!, kp: 4.33)
])
let brokenJSON = #"[{"time_tag":"2026-12-23T06:32:00","estimated_kp":"#
expectEqual(Reading.parse(Data(brokenJSON.utf8)), [])
expectEqual(Reading.parse(Data("[]".utf8)), [])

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
let emptySlots = [Reading?](repeating:nil,count:24)
expectEqual(SkyState().bars(date,future:false),emptySlots)
expectEqual(SkyState().bars(date,future:true),emptySlots)
expectEqual(SkyState(forecast:[point]).bars(date,future:true),emptySlots)
expectEqual(SkyState(forecast:[Reading(date:date,kp:1)]).bars(date,future:true).count,1)
expectEqual(CurtainLight(kp:1).strength,0)
expectEqual(CurtainLight(kp:5).strength,1)
expect(CurtainLight(kp:0).opacity < CurtainLight(kp:1).opacity,"Quiet when unavailable")
expect(CurtainLight(kp:5.3).opacity > 4*CurtainLight(kp:1).opacity,"Bright active curtains")
expectEqual(CurtainLight(kp:9).opacity,1)
