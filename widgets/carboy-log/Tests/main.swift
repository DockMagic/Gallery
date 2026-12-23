import Foundation
let start=Reading(day:100,gravity:1080,temp:20)
var brew=Batch(name:"Perry",original:start,readings:[Reading(day:104,gravity:1020,temp:17)])
expect(brew.abv=="7.9%","0.060 × 131.25 = 7.875 percent")
expect(brew.attenuation=="75.0%","60 points out of 80")
expect(!brew.stable,"rapid drop")
expect(abs(brew.period-3.6)<0.001,"fast bubble travel")
brew.readings.append(Reading(day:105,gravity:1019,temp:17))
expect(!brew.stable,"one day too short")
brew.readings[1].day=106
expect(brew.stable,"two days and one point")
expect(brew.period==12,"slow bubble travel")
brew.readings.append(Reading(day:105,gravity:1025,temp:18))
expect(!brew.stable,"intervening spike breaks stable run")
expect(brew.last.gravity==1019,"backdated reading sorted")
expect(brew.age(108)=="Day 9","start is day one")
let feb=Day.cal.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59)) ?? Date()
expect(Day.index(feb.addingTimeInterval(60))==Day.index(feb)+1,"midnight on leap day")
expect(Day.label(Day.index(feb)+1)=="Mar 1, 2024","month rollover")
expect(decimal(" 1,055 ")==1.055,"decimal comma")
expect(decimal("nan")==nil && decimal("1e999")==nil,"finite numbers only")
var draft=Draft()
draft.name="Pear"
draft.temp="18"
draft.gravity="1.000"
expect(draft.issue(nil) != nil,"zero denominator")
draft.gravity="1.300"
expect(draft.issue(nil)==nil,"upper gravity boundary")
draft.gravity="1.301"
expect(draft.issue(nil) != nil,"above limit")
draft.gravity="1.0501"
expect(draft.points==nil,"too precise")
draft.gravity=String(repeating:"9",count:5000)
expect(draft.points==nil,"huge input")
draft.gravity="1.060"
draft.temp="-41"
expect(draft.issue(nil) != nil,"temperature bound")
draft.temp="20"
draft.day=Day.today+1
expect(draft.issue(nil) != nil,"future reading")
draft.day=Day.today
draft.note="Fresh"
var logbook=Book(draft:draft)
expect(logbook.active==nil,"empty log")
let id=logbook.commit()
expect(id != nil && logbook.active?.id==id,"new batch on dock")
let bytes=try JSONEncoder().encode(logbook)
let back=try Book.decode(bytes)
expect(back.active?.original.note=="Fresh","saved tasting note")
let old=try JSONEncoder().encode([brew])
let migrated=try Book.decode(old)
expect(migrated.active?.name=="Perry","read legacy array")
expect((try? Book.decode(Data("oops".utf8)))==nil,"reject corrupt log")
logbook.batches[0].finished=Day.today
expect(logbook.active==nil,"finished leaves dock")
var editBook=Book(batches:[brew])
var correction=Draft(brew,brew.last)
correction.gravity="1.018"
correction.note="Dry"
editBook.draft=correction
let restoredDraft=try Book.decode(JSONEncoder().encode(editBook))
expect(restoredDraft.draft?.note=="Dry","unfinished note restored")
let edited=editBook.commit()
expect(edited==brew.id && editBook.active?.last.gravity==1018 && editBook.active?.readings.count==3,"edit in place")
var early=Draft(brew)
early.day=99
early.gravity="1.025"
early.temp="20"
expect(early.issue(brew) != nil,"reading before start rejected")
var finalBatch=brew
finalBatch.finished=108
expect(finalBatch.age(200)=="Day 9","past batch age stays fixed")
expect(Book(batches:[finalBatch,brew]).active?.finished==nil,"skip finished batches")
MainActor.assumeIsolated {
let calendarModel = Cellar()
let leapBatch = Batch(name:"February", original:Reading(day:Day.index(feb),gravity:1050,temp:19),readings:[])
calendarModel.refreshDay(at:feb)
expect(leapBatch.age(calendarModel.today)=="Day 1","shared day before midnight")
calendarModel.refreshDay(at:feb.addingTimeInterval(60))
expect(leapBatch.age(calendarModel.today)=="Day 2","shared day after leap day midnight")
calendarModel.refreshDay(at:feb)
expect(leapBatch.age(calendarModel.today)=="Day 1","clock moving back restores the earlier day")
}

let cider = Batch(name:"Cider",original:Reading(day:100,gravity:1056,temp:18),readings:[Reading(day:102,gravity:1010,temp:18)])
var typo = Draft(cider)
typo.gravity = "1.100"
typo.temp = "18"
var checkedBook = Book(batches:[cider],draft:typo)
expect(typo.issue(cider)?.contains("1.056")==true,"reading error identifies original gravity")
let refused = checkedBook.commit()
expect(refused==nil && checkedBook.active?.last.gravity==1010 && checkedBook.draft != nil,"refuse high reading and retain draft")
var lower = Draft(cider,cider.original)
lower.gravity="1.009"
checkedBook.draft=lower
let refusedEdit = checkedBook.commit()
expect(refusedEdit==nil && checkedBook.active?.original.gravity==1056,"cannot lower original below later gravity")
lower.gravity="1.010"
expect(lower.issue(cider)==nil,"original can equal highest reading")
var revision = Draft(cider,cider.last)
revision.gravity="1.057"
expect(revision.issue(cider) != nil,"editing an existing reading also checks original")
revision.gravity="1.056"
expect(revision.issue(cider)==nil,"unchanged gravity is allowed")
var previous = cider
previous.readings[0].gravity=1100
let olderFile = try JSONEncoder().encode([previous])
let reopened = try Book.decode(olderFile)
expect(reopened.active?.abv=="—" && reopened.active?.attenuation=="—","older inconsistent batches open without negative estimates")

let shortAxis = GravityAxis(days:[0,1,3],viewport:390,labelSpacing:48)
let xs = shortAxis.positions
expect(xs.count == 3 && xs[1] > xs[0] && xs[2]-xs[1] == 2*(xs[1]-xs[0]),"days 0, 1 and 3 show a two-day gap twice the one-day gap")
expect(shortAxis.width == 390,"short history fits viewport")
let longAxis = GravityAxis(days:[50,51,52,53,80],viewport:360,labelSpacing:48)
expect(longAxis.width > 360 && longAxis.positions.last == 744,"long history scrolls at 24 points per elapsed day")
expect(longAxis.labels.map(\.day) == [50,52,80],"skip colliding dates and keep latest date")
let duplicates = GravityAxis(days:[5,6,6,8],viewport:390,labelSpacing:48)
let pair = duplicates.positions
expect(pair.count == 4 && pair[2]-pair[1] == 12 && (pair[1]+pair[2])/2 == xs[1],"same-day dots straddle their true day")
expect(duplicates.labels.map(\.day) == [5,6,8],"one label per distinct date")
let solo = GravityAxis(days:[42],viewport:360,labelSpacing:72)
expect(solo.positions == [36] && solo.labels.first?.day == 42,"original reading alone has a date and a dot")
