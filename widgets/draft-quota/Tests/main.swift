let mon = 19723 // Jan 1 2024
expect(stamp(mon)=="Jan 1, 2024","Gregorian epoch")
expect(weekday(mon)==0 && weekday(mon+6)==6,"week begins Monday")
expect(stamp(mon+59)=="Feb 29, 2024" && stamp(mon+60)=="Mar 1, 2024","leap month")
expect(stamp(mon+366)=="Jan 1, 2025","midnight after leap year")
var novel = Book(start:mon,due:mon+6,goal:3500,initial:500,weights:[2,1,0,2,1,0,0])
expect(novel.units(mon,mon+13)==12,"two weeks each contain three full days")
expect(novel.needed(mon)==1000,"3000 divided across three equivalent days")
novel.logs[mon]=1100
expect(novel.delta(mon)==600 && novel.needed(mon)==400,"starting words excluded")
expect(novel.needed(mon+1)==600,"2400 times one quarter")
novel.logs[mon+1]=900
expect(novel.delta(mon+1) == -200 && novel.needed(mon+1)==800,"cut increases shortfall")
expect(novel.status(mon+2)=="Rest","off weekday")
expect(novel.needed(mon+3)==1734,"2600 times two thirds rounded upward")
expect(novel.needed(mon+4)==2600,"last half day takes all")
expect(novel.status(mon+5)=="Reset" && novel.status(mon+7)=="Late","no days and overdue")
novel.logs[mon+4]=4000
expect(novel.status(mon+4)=="Done" && novel.needed(mon+4)==0,"overshoot")
novel.logs=[mon:1000,mon+14:2400]
expect(novel.projected(mon+14)==mon+25,"1400 over 14 days, 1100 left")
novel.logs[mon+14]=900
expect(novel.projected(mon+14)==nil,"negative trend")
expect(words("-1")==nil && words("12.56")==nil && words("")==nil,"wrong input")
expect(words(String(repeating:"9",count:100))==nil && words("1000000000")==nil && words("999999999")==limit,"overflow and boundary")
expect(words(fmt(123456))==123456,"local grouping")
novel.chapters=[Chapter(name:"Part One",target:2300)]
let saved=FileState(book:novel,fields:["chapter":"In progress"]).encode() ?? ""
let restored=FileState.read(saved)
expect(restored?.book?.logs==novel.logs && restored?.book?.chapters?.first?.target==2300 && restored?.fields?["chapter"]=="In progress","saved entries and drafts round trip")
expect(FileState.read(#"{"book":{"start":19723,"due":19730,"goal":100,"weights":[2,2,2,2,2,0,0],"logs":{}}}"#)?.book?.total(mon)==0,"earlier file without optional fields")
expect(FileState.read("broken")==nil && FileState.read(#"{"version":99}"#)==nil,"protect corrupt and future files")
novel.weights=[]
expect(!novel.valid,"bad weekdays")
novel.weights=Array(repeating:0,count:7)
expect(!novel.valid,"no writing days")
let large=Book(start:mon,due:mon,goal:limit,weights:[2,2,2,2,2,2,2])
expect(large.needed(mon)==999999999,"single-day maximum")
expect(large.total(mon)==0 && large.projected(mon)==nil,"empty journal")
expect(FileState.read(FileState().encode() ?? "")?.book==nil,"empty plan round trip")
expect(journalDate(mon+358,relativeTo:mon+365)=="Tue, Dec 24","same-year dates include the weekday")
expect(journalDate(mon+358,relativeTo:mon+366)=="Tue, Dec 24, 2024","prior-year entries include all four digits")
expect(journalDate(mon+1088,relativeTo:mon+1088)=="Thu, Dec 24","December 24 in 2026")
var trial=Book(start:mon,due:mon+2,goal:2600,weights:[2,0,2,0,0,0,0])
func message(_ day:Int)->PaceLabel { PaceLabel.make(trial,day:day,face:"") }
expect(message(mon-1).title=="Starts Jan 1","future plan shows its start")
trial.logs[mon]=1300
expect(message(mon).title=="Done today" && message(mon).detail=="+"+fmt(1300)+" words","quota cleared with signed progress")
expect(message(mon+1).title=="Rest day" && message(mon+1).detail==fmt(1300)+" words","rest day gives running total")
trial.due=mon+1
expect(message(mon+1).title=="No days left" && message(mon+1).detail==fmt(1300)+" short","deadline on a rest day")
expect(message(mon+2).title=="Deadline passed","past deadline")
trial.logs[mon+2]=2600
expect(message(mon+2).title=="Book done","finished overrides overdue")
expect(PaceLabel.make(trial,day:mon,face:"Loading").title=="Loading","loading hides totals")
expect(PaceLabel.make(trial,day:mon,face:"Read error").title=="Can’t load","read failure hides totals")
