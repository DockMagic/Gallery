import Foundation

let decoder = JSONDecoder()
let response = try! decoder.decode(Forecast.self,from:sample("river.json"))
let values = try! response.values()
let towns = try! decoder.decode(Places.self,from:sample("town.json")).results!
expectEqual(towns.first?.name,"Basel")
expectEqual(values.count,29)
let date = ISO8601DateFormatter().date(from:response.daily.time[14]+"T23:59:59Z")!
var rec = Record(query:"New town",site:towns[0],line:"804.38",readings:values,fetched:date)
let window = Window(rec,date)
expectEqual(window.keys,response.daily.time)
expectEqual(window.today,804.38)
expectEqual(window.peak,21)
expectEqual(window.arrow,"arrow.up")
expect(window.warning,"inclusive alert")
expectEqual(window.top,1038.92)
expectEqual(Window(rec,date.addingTimeInterval(1)).arrow,"arrow.down")
expectEqual(stamp(window.keys[24]),"01 Jan")
let leap = ISO8601DateFormatter().date(from:"2024-03-01T00:00:00Z")!
expectEqual(Window(rec,leap).keys[13],"2024-02-29")
let copy = Record.restore(rec.encoded)
expectEqual(copy.site?.id,rec.site?.id)
expectEqual(copy.query,rec.query)
expectEqual(copy.readings,rec.readings)
expectEqual(copy.fetched,date)
expectEqual(copy.threshold,804.38)
expect(Record.restore("bad").site == nil,"bad save")
for bad in ["-2","0","nan","inf","1e20","1,000","100000000","5.678",""] {
    rec.line = bad
    expect(rec.threshold == nil,"reject "+bad)
}
rec.line = "1200.50"
expect(!Window(rec,date).warning,"below limit")
expectEqual(Window(rec,date).top,1200.5)
rec.select(towns[1])
expect(rec.readings.isEmpty && rec.line.isEmpty && rec.fetched == nil,"switch resets")
expect(Window(rec,date).peak == nil,"no forecast")
rec.readings = [window.keys[13]:0,window.keys[14]:0,window.keys[16]:3,window.keys[28]:3]
expectEqual(Window(rec,date).peak,16)
expectEqual(Window(rec,date).arrow,"arrow.right")
expectEqual(number(500),"500")
expectEqual(number(0),"0")
expectEqual(number(0.001),"<0.01")
let partial = Forecast(daily:.init(time:["a","b","c"],river_discharge:[nil,-2,0]),daily_units:response.daily_units)
expectEqual(try! partial.values(),["c":0])
expect((try? Forecast(daily:response.daily,daily_units:[:]).values()) == nil,"bad units")
expect((try? Forecast(daily:.init(time:[],river_discharge:[1]),daily_units:response.daily_units).values()) == nil,"length mismatch")

let low = WaterLevel(target:0.2,moving:true)
let high = WaterLevel(target:0.8,moving:true)
let rise = WaterSettle.change(from:low,to:high,current:nil,at:10)!
expectEqual(rise.height(at:10),low.target)
expect(rise.height(at:10.125) > 0.2 && rise.height(at:10.125) < 0.4,"gentle first frame")
expect(rise.height(at:10.75) > 0.8 && rise.height(at:10.75) < 0.83,"slight overshoot")
expect(abs(rise.height(at:11.5)-0.8) < 0.002,"damped return")
expectEqual(rise.height(at:12),high.target)
let fall = WaterSettle.change(from:high,to:low,current:rise,at:13)!
expect(fall.height(at:13.75) < 0.2 && fall.height(at:13.75) > 0.17,"fall settles below target")
expectEqual(fall.height(at:15),low.target)
let reversed = WaterSettle.change(from:high,to:low,current:rise,at:10.375)!
expectEqual(reversed.height(at:10.375),rise.height(at:10.375))
let still = WaterLevel(target:0.5,moving:false)
expect(WaterSettle.change(from:high,to:still,current:rise,at:10.25) == nil,"reduce motion cancels transition")
expect(WaterSettle.change(from:still,to:low,current:nil,at:15) == nil,"no replay on resume")
expect(WaterSettle.change(from:high,to:high,current:nil,at:15) == nil,"steady reading")
