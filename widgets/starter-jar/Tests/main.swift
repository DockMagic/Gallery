import Foundation

let base=Date(timeIntervalSince1970:1706745600) // Feb 1 2024 midnight UTC
let a=Mix()
let scaled=Mix(starter:"10",flour:"20",water:"20",temp:"26")
expect(a.matches(scaled),"Equivalent ratios at temperature boundary")
expect(a.matches(Mix(flour:"2.2",water:"1.8")),"Ten percent endpoints")
expect(!a.matches(Mix(water:"2.21")),"Too much water")
expect(!a.matches(Mix(temp:"21.99")),"Too cold")
expect(Mix(starter:"0").normalized == nil,"No division by zero")
expect(Mix(flour:"-1").normalized == nil,"Reject negative")
expect(Mix(temp:"NaN").normalized == nil,"Reject nonfinite")
expect(Mix(temp:"").normalized == nil,"Reject blank")
expect(Mix(water:String(repeating:"9",count:500)).normalized == nil,"Huge paste")
expect(Mix.number(" 2,5 ") == 2.5,"Decimal comma")
expect(Book().due == nil,"No synthetic forecast")
let six=Feed(mix:a,start:base.addingTimeInterval(-86400),peak:base.addingTimeInterval(-64800))
let ten=Feed(mix:scaled,start:base.addingTimeInterval(-172800),peak:base.addingTimeInterval(-136800))
let missed=Feed(mix:a,start:base.addingTimeInterval(-9000),fall:base)
expect(Forecast([six,missed],a,before:base).duration==nil,"Fall alone is not a peak")
var b=Book()
b.feeds=[Feed(mix:a,start:base),six,ten,missed]
expect(b.estimate.duration==28800,"Six and ten hours average eight")
expect(b.due==base.addingTimeInterval(28800),"Midnight feed peaks at eight")
expect(b.estimate.plan(base.addingTimeInterval(21600))==base.addingTimeInterval(-7200),"Feb 1 at six needs Jan 31 at 22")
expect(!Feed(mix:a,start:base,peak:base).valid(base),"Zero interval")
expect(!Feed(mix:a,start:base.addingTimeInterval(60)).valid(base),"Future feed")
expect(!Feed(mix:a,start:base,peak:base.addingTimeInterval(30),fall:base.addingTimeInterval(20)).valid(base.addingTimeInterval(60)),"Fall before peak")
expect(age(16200)=="4.5h","Four and a half hours")
expect(age(86400)=="1d","Day rollover")
var archive=Archive()
expect((try? archive.save(b))==nil,"No writes before read")
expect((try? archive.read(nil))==Book(),"New storage")
b.feeds.sort{$0.start>$1.start}
b.alert=true
b.bake=base
let stored=try? archive.save(b)
var fresh=Archive()
let restored=try? fresh.read(stored)
expect(stored != nil && restored==b,"Complete save and reload")
expect((try? fresh.read("{\"feeds\":[]}"))?.feeds.isEmpty==true,"Older log without preferences")
expect((try? fresh.read("bad"))==nil,"Corruption detected")
expect((try? fresh.save(b))==nil,"Writes blocked after corruption")
var finished=b.feeds[0]
finished.peak=base.addingTimeInterval(3600)
expect(b.put(finished,now:base.addingTimeInterval(4000)) && b.active==nil,"Finished feeding leaves tile")

var jar=Book()
jar.alert=true
expect(jar.alertLine(at:base,scheduled:nil).contains("Log a new"),"Alert needs a feed")
let batch=Feed(mix:a,start:base)
jar.feeds=[batch]
expect(jar.alertLine(at:base,scheduled:nil).contains("2 more"),"Explain missing samples")
jar.feeds += [six,ten]
let due=base.addingTimeInterval(28800)
expect(jar.alertLine(at:base,scheduled:due).contains(stamp(due)),"Confirmed reminder includes time")
expect(jar.alertLine(at:base,scheduled:nil).contains("not yet"),"No false confirmation")
expect(!jar.foaming(at:due.addingTimeInterval(-1)) && jar.foaming(at:due),"Foam begins exactly at forecast")
expect(jar.alertLine(at:due,scheduled:due).contains("passed"),"Expired alert explained")
expect(jar.level(at:base.addingTimeInterval(14400))==0.5,"Halfway to predicted peak")
jar.feeds[0].peak=base.addingTimeInterval(3600)
expect(jar.foaming(at:base.addingTimeInterval(3600)) && jar.level(at:due)==1,"Observed early peak fills jar")
expect(jar.due==nil && jar.feeds.first?.id==batch.id,"Peak ends prediction while retaining jar")
jar.feeds[0].fall=due
expect(!jar.foaming(at:due) && jar.level(at:due)>0 && jar.level(at:due)<0.25,"Fallen retains low dough without foam")
expect(jar.put(Feed(mix:a,start:due),now:due) && jar.level(at:due)==0,"Next feed starts at band")
var utc=Calendar(identifier:.gregorian)
utc.timeZone=TimeZone(secondsFromGMT:0) ?? .current
jar.bake=base.addingTimeInterval(-86400+8*3600)
expect(jar.nextBake(at:base,calendar:utc)==due,"Jan 31 at eight rolls into Feb 1 at eight")
expect(jar.nextBake(at:due,calendar:utc)==due.addingTimeInterval(86400),"Passed morning rolls to tomorrow")
jar.bake=due
expect(jar.nextBake(at:base,calendar:utc)==due,"Future choice preserved")
