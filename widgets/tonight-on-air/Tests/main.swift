import Foundation

// Trimmed TVmaze responses from /search/shows?q=girls and /shows/1/episodes.
let searchJSON = """
[
  {"show":{"id":139,"name":"Girls","genres":["Drama","Romance"],"premiered":"2012-04-15"}},
  {"show":{"id":41734,"name":"GIRLS","genres":["Comedy"]}}
]
"""
let episodesJSON = """
[
  {"id":1,"name":"Pilot","season":1,"number":1,"airdate":"2013-06-24"},
  {"id":2,"name":"The Fire","season":1,"number":2,"airdate":"2013-07-01"}
]
"""
let decoder = JSONDecoder()
let shows = try decoder.decode([Match].self, from: Data(searchJSON.utf8))
expectEqual(shows.map { $0.show.id }, [139, 41734])
expectEqual(shows.first?.show.name, "Girls")
expectEqual(shows.first?.show.premiered, "2012-04-15")
expectEqual(shows.last?.show.genres, ["Comedy"])
let list = try decoder.decode([Episode].self, from: Data(episodesJSON.utf8))
expectEqual(list.map(\.label), ["Season 1 · Episode 1", "Season 1 · Episode 2"])
expectEqual(list.map(\.airdate), ["2013-06-24", "2013-07-01"])

let empty = Data("[]".utf8)
let noMatches = try decoder.decode([Match].self, from: empty)
let noEpisodes = try decoder.decode([Episode].self, from: empty)
expect(noMatches.isEmpty, "Empty search is valid")
expect(noEpisodes.isEmpty, "Empty schedule is valid")
let broken = Data(#"[{"show":"#.utf8)
expect((try? decoder.decode([Match].self, from: broken)) == nil, "Reject truncated search JSON")
let invalidEpisode = Data(#"[{"season":"one","number":1}]"#.utf8)
expect((try? decoder.decode([Episode].self, from: invalidEpisode)) == nil, "Reject nonnumeric season")

expect(Guide.searchURL("A & B+").hasSuffix("A%20%26%20B%2B"),"query escapes punctuation")
func episode(_ day:String?,_ n:Int? = 1) -> Episode { Episode(season:1,number:n,airdate:day) }
let now = Guide.morning("2028-02-28")!
let a = episode("2028-02-29"), b = episode("2028-03-01")
expectEqual(b.days(now),2)
expectEqual(a.days(now),1)
expectEqual(episode("2027-02-29").date(),nil)
expectEqual(episode(nil).date(),nil)
expectEqual(episode("").date(),nil)
let zone = TimeZone(identifier:"America/New_York")!
expectEqual(episode("2026-03-09").days(episode("2026-03-08").date(zone)!,zone:zone),1)
expectEqual(episode("2027-01-01").days(Guide.morning("2026-12-31")!),1)
let upcoming = Channel.upcoming([b,episode(nil),episode("2028-02-29",4),a,episode("2028-02-27")],now)
expectEqual(upcoming.count,2)
expectEqual(upcoming.first?.number,1)
var g = Guide(channels:[Channel(show:Series(id:1,name:"Unknown")),Channel(show:Series(id:2,name:"Later"),episodes:[b]),Channel(show:Series(id:3,name:"First"),episodes:upcoming)])
expectEqual(g.lineup(now).map(\.id),[3,2,1])
expectEqual(g.channels[2].next(Guide.morning("2028-03-01")!)?.airdate,b.airdate)
expectEqual(g.reminders(now).count,2)
expectEqual(g.reminders(now)["2028-03-01"]?.split(separator:"\n").count,2)
expectEqual(g.reminders(Guide.morning("2028-02-29")!).count,1)
expectEqual(g.reminders(Guide.morning("2027-01-01")!).count,0)
g.pending = g.reminders(now)
g.alerts = false
g.query = "Moon"
expect(g.reminders(now).isEmpty,"switch off")
let restored = try JSONDecoder().decode(Guide.self,from:JSONEncoder().encode(g))
expectEqual(restored.query,g.query)
expectEqual(restored.pending,g.pending)
expectEqual(restored.alerts,false)
expectEqual(restored.channels[2].next(now)?.days(now),1)
