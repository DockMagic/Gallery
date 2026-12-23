import Foundation
let time = ISO8601DateFormatter()
func instant(_ s:String)->Date { time.date(from:s)! }
let now = instant("2026-12-22T17:51:00Z")
// First intervals from /regional/intensity/2026-12-22T17:51Z/fw48h/regionid/{id}
let britain = """
{"data":{"regionid":18,"dnoregion":"GB","shortname":"GB","data":[
  {"from":"2026-12-22T17:30Z","to":"2026-12-22T18:00Z",
   "intensity":{"forecast":203,"index":"high"},
   "generationmix":[
     {"fuel":"biomass","perc":7.5},{"fuel":"coal","perc":0},{"fuel":"imports","perc":6.3},
     {"fuel":"gas","perc":42.2},{"fuel":"nuclear","perc":11.8},{"fuel":"other","perc":6.8},
     {"fuel":"hydro","perc":5.8},{"fuel":"solar","perc":0},{"fuel":"wind","perc":19.5}]},
  {"from":"2026-12-22T18:00Z","to":"2026-12-22T18:30Z",
   "intensity":{"forecast":203,"index":"high"},
   "generationmix":[
     {"fuel":"biomass","perc":7.7},{"fuel":"coal","perc":0},{"fuel":"imports","perc":6.6},
     {"fuel":"gas","perc":43},{"fuel":"nuclear","perc":12},{"fuel":"other","perc":4.9},
     {"fuel":"hydro","perc":5.7},{"fuel":"solar","perc":0},{"fuel":"wind","perc":20}]}
]}}
"""
let northWest = """
{"data":{"regionid":3,"dnoregion":"Electricity North West","shortname":"North West England","data":[
  {"from":"2026-12-22T17:30Z","to":"2026-12-22T18:00Z",
   "intensity":{"forecast":55,"index":"low"},
   "generationmix":[
     {"fuel":"biomass","perc":0.7},{"fuel":"coal","perc":0},{"fuel":"imports","perc":7.4},
     {"fuel":"gas","perc":13.7},{"fuel":"nuclear","perc":37.5},{"fuel":"other","perc":0},
     {"fuel":"hydro","perc":0},{"fuel":"solar","perc":0},{"fuel":"wind","perc":40.7}]}
]}}
"""
let bytes = Data(britain.utf8)
let grid = try Grid.parse(bytes,region:18,now:now)
expectEqual(grid.current(now)?.value,203)
expectEqual(grid.current(now)?.band,"High")
expectEqual(grid.current(now)?.mix.count,9)
expectEqual(grid.day(now).count,2)
expectEqual(grid.current(now)?.mix.last?.perc,19.5)
expectEqual(grid.current(instant("2026-12-22T18:00:00Z"))?.mix.last?.perc,20)
expect(grid.best(now) == nil,"partial forecast cannot recommend a wash")
let regional = try Grid.parse(Data(northWest.utf8),region:3,now:now)
expectEqual(regional.current(now)?.value,55)
expectEqual(regional.current(now)?.band,"Low")
expectEqual(regional.current(now)?.mix.last?.fuel,"wind")
expectEqual(regional.current(now)?.mix.last?.perc,40.7)
expect((try? Grid.parse(bytes,region:3,now:now)) == nil,"wrong region")
let broken = #"{"data":{"regionid":18,"data":["#
let empty = #"{"data":{"regionid":18,"data":[]}}"#
expect((try? Grid.parse(Data(broken.utf8),region:18,now:now)) == nil,"truncated JSON")
expect((try? Grid.parse(Data(empty.utf8),region:18,now:now)) == nil,"no intervals")
expect((try? Grid.parse(Data(),region:18,now:now)) == nil,"empty body")
expect((try? Grid.parse(bytes,region:18,now:now+500000)) == nil,"expired")
let t = Grid.demo.fetched
expectEqual(Grid.demo.best(t)?.start,t+14*1800)
expectEqual(Grid.demo.best(t)?.mean,250.0/6)
func series(_ values:[Int])->Grid {
    Grid(region:18,fetched:t,slots:values.enumerated().map { Slot(start:t+Double($0.offset)*1800,value:$0.element,band:"High",mix:[]) })
}
let flat = Array(repeating:100,count:49)
expectEqual(series(flat).day(t+60).count,49)
expectEqual(series(flat).best(t+60)?.start,t+60)
expectEqual(series(flat).best(t+60)?.mean,100)
expectEqual(series([0]+flat).best(t+900)?.start,t+900)
expectEqual(series([0]+flat).best(t+900)?.mean,100-100.0/12)
expectEqual(series(Array(flat.prefix(48))+[0]).best(t+900)?.start,t+76500)
expect(series([]).best(t) == nil,"empty")
expect(Grid(region:18,fetched:t,slots:series(flat).slots.filter{$0.start != t+1800}).best(t) == nil,"gap")
expectEqual(stamp(instant("2026-03-29T01:00:00Z")),"02:00")
expectEqual(stamp(instant("2026-10-25T01:00:00Z")),"01:00")
expectEqual(Window(start:instant("2026-12-31T23:30:00Z"),mean:1).label,"Thu 23:30 – Fri 02:30")
let saved = Saved(region:18,grid:grid,alarm:now+300,alarmRegion:13)
let copy = Saved.read(saved.encoded!)
expectEqual(copy.alarm,now+300)
expectEqual(copy.alarmRegion,13)
expectEqual(copy.grid?.current(now)?.value,203)
expectEqual(Saved.read(Saved(region:4).encoded!).region,4)
expectEqual(Saved.read("broken").region,18)
expectEqual(Saved.read(Saved(region:99).encoded!).region,18)

expectEqual(bands.map(word),["Lowest","Low","Mid","High","Peak"])
expectEqual(bands.map(fillLevel),[1,0.69,0.5,0.32,0.17])
expectEqual(fillLevel("Unknown"),0)
let wind = Branch(share:38.2,largest:38.2)
let gas = Branch(share:19.6,largest:38.2)
let coal = Branch(share:0,largest:38.2)
expect(wind.reach > 1.75*gas.reach,"wind branch is visibly longer")
expect(wind.leaf > 1.65*gas.leaf,"wind leaf is visibly larger")
expect(coal.leaf == 0 && coal.reach > 0,"bare bud")
expectEqual(Branch(share:0,largest:0).leaf,0)
