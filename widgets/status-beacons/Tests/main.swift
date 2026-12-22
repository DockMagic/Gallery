import Foundation
expectEqual(address(" STATUS.Example.org/ "), "https://status.example.org")
expectEqual(address("https://status.example.org/apps/api/v2/summary.json/"), "https://status.example.org/apps")
for bad in ["","https://localhost","ftp://test.example","https://a:b@host.example","https://test.example/?token=x","192.168.0.1","bad address"] { expect(address(bad) == nil,bad) }
expectEqual(instant("2026-12-20T21:30:00.000-03:00"),instant("2026-12-21T00:30:00Z"))
expect(instant("bad") == nil,"invalid date")
let raw = #"""
{"page":{"updated_at":"2026-12-22T14:00:00Z"},"status":{"indicator":"none"},"incidents":[{"name":"Closed","status":"resolved"},{"name":"Delay","status":"monitoring","incident_updates":[{"body":"Later","created_at":"2026-12-22T13:00:00.543Z"},{"body":"Early","created_at":"2026-12-22T12:00:00Z"}]}]}
"""#
func parse(_ s:String)->Report? { try? JSONDecoder().decode(Summary.self,from:Data(s.utf8)).report() }
let a = parse(raw)!
expectEqual(a.issues,["Delay"])
expectEqual(a.update,"Later")
expect(a.updated != nil && a.state == .incident,"latest date and incident override")
let b = parse(raw.replacingOccurrences(of:"monitoring",with:"resolved"))!
expect(b.state == .clear && b.changed(from:a),"recovered")
expect(!a.changed(from:nil) && !a.changed(from:a),"baseline and unchanged")
expect(parse(raw.replacingOccurrences(of:"none",with:"unknown")) == nil,"unknown")
expect(parse("<html>") == nil,"non JSON")
var chart = Chart(stations:[Station(id:"https://test.example",report:a)],draft:"status")
expect(chart.alarm,"alarm")
chart.offline = true
expect(!chart.alarm,"offline")
let saved = try! JSONDecoder().decode(Chart.self,from:JSONEncoder().encode(chart))
expectEqual(saved.stations.first?.report?.updated,a.updated)
expectEqual(saved.draft,"status")
chart.offline = false
chart.stations[0].error = "Failed"
expect(!chart.alarm,"stale")
expectEqual(sweep(0),1)
expectEqual(sweep(5),-1)
expectEqual(sweep(10),1)
