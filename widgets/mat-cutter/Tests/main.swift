import Foundation
var job = Job()
expect(!job.cut.valid,"Empty draft has no window")
job.fields = ["16","20","11","14","1/4","0","0","0","1/2"]
expect(job.cut.window == [10.5,13.5],"Quarter inch under each edge of 11 by 14")
expect(job.cut.back == [2.75,2.75,3.25,3.25],"Centred in 16 by 20")
job.weighted = true
expect(job.cut.back == [2.75,2.75,2.75,3.75],"Half inch lift adds an inch of difference")
job.linked = false
job.fields[5] = "1/2"
expect(job.cut.back == [3,2.75,2.5,3.5],"Back left uses front right overlap")
expect(job.cut.window == [10.25,14],"Unequal overlaps")
expect(job.show(1.97) == "2","Carry into whole inch")
expect(job.show(3.61) == "3 5/8","Nearest sixteenth reduced")
expect(job.show(0.03125) == "1/16","Round half up")
expect(Job.number("8 3/16") == 8.1875,"Mixed fraction")
expect(Job.number("1/0") == nil,"No zero denominator")
expect(Job.number("-4") == nil,"No negative overlap")
expect(Job.number(String(repeating:"9",count:500)) == nil,"Huge dimension")
expect(Job.number("2,5") == 2.5,"Decimal comma")
job.fields[8] = "4"
expect(!job.cut.valid,"Lift exceeds space above print")
job.fields[0] = "9"
job.weighted = false
expect(!job.cut.valid,"Oversized artwork")
job = Job(mm:true,fields:["300","400","200","300","6","6","6","6","0"])
expect(job.cut.window == [188,288] && job.cut.back == [56,56,56,56],"Metric worked example")
expect(job.show(100) == "100","Preserve trailing integer zeros")
job.fields[2] = "300"
expect(job.cut.issue.contains("Thin"),"Six millimetre side border warns")
job.fields[4] = "150"
expect(!job.cut.valid,"No zero window")
job.fields[4] = "6"
var book = Book(draft:job)
book.save()
book.draft.name = "Study"
book.save()
expect(book.saved.count == 1 && book.saved.first?.name == "Study","Edit in place")
let encoded = try book.encode()
let decoded = try Book.read(encoded)
expect(decoded == book,"Storage round trip")
expect((try? Book.read("[]"))?.saved.isEmpty == true,"Earlier array format")
expect((try? Book.read("{")) == nil,"Corrupt data rejected")
book.delete(job.id)
expect(book.saved.isEmpty && !book.draft.cut.valid,"Remove active job")
var cal = Calendar(identifier:.gregorian)
let end = cal.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59))
expect(end.map{cal.component(.day,from:$0.addingTimeInterval(60)) == 1 && decoded.draft.cut == job.cut} == true,"Saved measurements stay independent of midnight on leap day")
expect(jShort("10 1/2") == "10½","Compact fractions cannot run into the whole number")
var imperial = Job(fields:["10","12","8","10","1/4","0","0","0","0"])
imperial.switchUnits()
expect(imperial.fields[0] == "254" && imperial.fields[4] == "6.35","Convert populated inches exactly")
imperial.switchUnits()
expect(imperial.cut.window == [7.5,9.5],"Round trip units")
var overlapJob = Job(fields:["16","20","11","14","1/2","1/4","1/4","1/4","0"])
let beforeSplit = overlapJob.cut
overlapJob.useSeparateOverlaps()
expect(overlapJob.fields[4...7].allSatisfy{$0 == "1/2"}, "All sides inherit the edited shared amount")
expect(!overlapJob.linked && overlapJob.cut == beforeSplit, "Splitting leaves window and marks unchanged")
overlapJob.fields[5] = "3/4"
overlapJob.useSeparateOverlaps()
expect(overlapJob.fields[5] == "3/4", "Pressing Per side twice preserves separate values")
var metricBook = Book(draft:Job.blank(mm:true),saved:[overlapJob])
expect(!metricBook.needsDiscardConfirmation && metricBook.draft.fields[4] == "6","Fresh metric job can switch directly to saved print")
metricBook.draft.fields[0] = "300"
expect(metricBook.needsDiscardConfirmation,"Protect partial metric entry")
metricBook.draft = Job.blank(mm:false)
expect(!metricBook.needsDiscardConfirmation,"Fresh inch job switches directly")
metricBook.draft = overlapJob
expect(!metricBook.needsDiscardConfirmation,"Unchanged saved job switches directly")
metricBook.draft.name = "New title"
expect(metricBook.needsDiscardConfirmation,"Protect edits to saved print")
let measured = Plan(cut:overlapJob.cut,space:CGSize(width:160,height:200))
expect(measured.opening == CGRect(x:32.5,y:35,width:97.5,height:130),"Back view at ten points per inch starts from the mirrored mark")
let widePlan = Plan(cut:Book.sample(true).draft.cut,space:CGSize(width:120,height:180))
expect(widePlan.board == CGSize(width:120,height:60),"Wide board stays inside its reserved drawing area")
