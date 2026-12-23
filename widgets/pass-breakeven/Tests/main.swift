import Foundation
expect(Rates.parse("0")==nil,"zero")
expect(Rates.parse("-1")==nil,"negative")
expect(Rates.parse("1.2345")==nil,"precision")
expect(Rates.parse(String(repeating:"9",count:400))==nil,"overflow")
expect(Rates.parse("1.500,50",locale:Locale(identifier:"vi_VN"))==150050,"grouping")
expect(money(150)=="1.50" && money(200)=="2","money")
var b=Book()
let leap=Day.key(Date(timeIntervalSince1970:1709208000))
expect(Day.key(Day.date(leap))==leap,"date round trip")
let feb=Day.month(Day.key(Date(timeIntervalSince1970:1708000000)))
expect(Day.month(feb,1)-feb==29,"leap month")
let m=Day.monday(feb)
b.anchor=m
expect(b.total(m).cost==0,"empty")
b.draft=["2.75","65","5","9","0"]
expect(!b.apply(m),"invalid length")
b.draft=["2.75","65","5","9","3"]
expect(b.apply(m),"valid rates")
expect(b.rate(m)?.target==24,"ceil")
expect(b.start(m-1)==m-3 && b.start(m+3)==m+3,"boundary")
b.rides[m]=2
expect(b.total(m).cost==500,"daily")
b.rides[m+1]=3
expect(b.total(m).cost==900,"weekly")
b.rides[m+3]=1
expect(b.total(m+3).cost==0,"carry")
b.plans=[m+6,m+7]
expect(b.total(m+6,planning:true).cost==1000,"weekly reset")
let restored=try Book.read(b.encoded())
expect(restored.rides==b.rides && restored.plans==b.plans && restored.prices==b.prices,"persistence")
b.version=nil
let legacy=try Book.read(b.encoded())
expect(legacy.length==3,"legacy")
b.length=0
let invalid=try b.encoded()
expect((try? Book.read(invalid))==nil,"bad saved length")
expect((try? Book.read("{}"))==nil,"incomplete")

// Entry limits and rejected edits
expect(Rates.parse("  ") == nil, "blank fare")
expect(Rates.parse("train") == nil, "non-numeric fare")
expect(Rates.parse("0.01") == 1, "minimum fare")
expect(Rates.parse("99999999.99") == 9999999999, "maximum price")
expect(Rates.parse("100000000") == nil, "above maximum price")
var ticket = Book()
ticket.anchor = m
ticket.draft = ["2", "10", "", "", "1"]
expect(ticket.apply(m), "one-day pass with no caps")
expect(ticket.rate(m)?.target == 5, "exact division needs no extra ride")
ticket.rides[m] = 5
expect(ticket.total(m).verdict(1000) == "Same cost", "exact break-even")
ticket.rides[m] = 6
expect(ticket.total(m).verdict(1000) == "Pass saves 2", "pass wins")
ticket.rides[m] = 4
expect(ticket.total(m).verdict(1000) == "Singles save 2", "singles win")
ticket.draft = ["3", "12", "wrong", "", "30"]
expect(!ticket.apply(m), "invalid optional cap")
expect(ticket.total(m).cost == 800 && ticket.length == 1, "rejected edit preserves applied prices and period")
ticket.draft = ["3", "12", "", "", "3661"]
expect(!ticket.apply(m), "period above limit")
ticket.draft = ["3", "12", "", "", "3660"]
expect(ticket.apply(m), "maximum period")

// Construct local midnight so the boundary is independent of the Mac's time zone.
if let march = Day.cal.date(from: DateComponents(year: 2024, month: 3, day: 1)) {
    let before = Day.key(march.addingTimeInterval(-1))
    let after = Day.key(march)
    expect(after == before + 1, "midnight advances one calendar day")
    expect(Day.label(before) == "Feb 29, 2024", "last second of leap day")
    expect(Day.month(before, 1) == after, "February rolls into March")
    expect(Day.month(after, -1) == before - 28, "back to February 1")
    var rollover = Book()
    rollover.anchor = before - 28
    rollover.draft = ["3", "45", "", "", "29"]
    expect(rollover.apply(before), "February pass")
    rollover.rides[before] = 2
    expect(rollover.total(before).cost == 600, "last day included")
    expect(rollover.start(after) == after && rollover.total(after).rides == 0, "fresh period at midnight")
    rollover.draft = ["4", "50", "", "", "29"]
    expect(rollover.apply(after), "new period fare")
    rollover.rides[after] = 1
    expect(rollover.total(before).cost == 600 && rollover.total(after).cost == 400, "old period retains original fare")
} else {
    expect(false, "construct local March 1")
}

// Persistence, planning and corrupt input
expect(restored.total(m).cost == 900 && restored.total(m).rides == 5, "restored capped totals")
expect(restored.total(m+6, planning:true).rides == 4, "two rides per planned day")
expect(restored.total(m+6).rides == 0, "plans do not create rides")
var edited = restored
edited.draft = ["3.50", "", "", "", "30"]
edited.proposed = m + 10
edited.rides[m] = 100000
let reopened = try Book.read(edited.encoded())
expect(reopened.draft == edited.draft && reopened.proposed == m + 10, "unfinished settings survive reload")
expect(reopened.rides[m] == 100000, "maximum saved ride count")
edited.rides[m] = 100001
let tooMany = try edited.encoded()
expect((try? Book.read(tooMany)) == nil, "excess ride count rejected")
edited = restored
edited.version = 99
let future = try edited.encoded()
expect((try? Book.read(future)) == nil, "unsupported saved version rejected")

// The same target drives holes and proportional strips.
let halfway = PunchCard(rides:12,target:24)
expect(halfway.fraction == 0.5 && halfway.punched == 12, "half a ticket")
expect(halfway.explanation == "12 more rides to break even (fare only)", "fare-only explanation")
let big = PunchLayout(card:halfway,size:CGSize(width:310,height:18),large:false)
expect(big.dots && big.columns == 24, "wide tile has all 24 holes")
let small = PunchLayout(card:halfway,size:CGSize(width:70,height:11),large:false)
expect(!small.dots && small.origin.x == 35, "side strip at halfway")
let popup = PunchLayout(card:halfway,size:CGSize(width:416,height:72),large:true)
expect(popup.dots && popup.rows == 2 && popup.columns == 12, "popup has two rows of twelve")
expect(popup.center(12).y > popup.center(11).y, "thirteenth punch starts second row")
let bonusCard = PunchCard(rides:26,target:24)
expect(bonusCard.punched == 24 && bonusCard.bonus == 2 && bonusCard.fraction == 1, "bonus punches keep target fixed")
let hugeCard = PunchCard(rides:2,target:9999999999)
expect(!PunchLayout(card:hugeCard,size:popup.size,large:true).dots, "huge targets use a bar")
expect(Total(rides:12,cost:3000).runningComparison(6500) == "So far: singles cheaper by 35", "provisional savings")
expect(Total(rides:30,cost:7000).runningComparison(6500) == "So far: pass cheaper by 5", "provisional pass advantage")
expect(Total(rides:24,cost:6500).runningComparison(6500) == "So far: same cost", "provisional tie")

let normalGrid = PunchLayout(card:halfway,size:CGSize(width:130,height:20),large:false)
let sideGrid = PunchLayout(card:halfway,size:CGSize(width:67,height:24),large:false)
let longer = PunchCard(rides:13,target:45)
let bottom45 = PunchLayout(card:longer,size:CGSize(width:130,height:24),large:false)
let side45 = PunchLayout(card:longer,size:CGSize(width:73,height:26),large:false)
expect(normalGrid.dots && normalGrid.rows == 2 && normalGrid.columns == 12,"24 holes on normal bottom tile")
expect(sideGrid.dots && sideGrid.rows == 3 && sideGrid.columns == 8,"24 holes on side tile")
expect(bottom45.dots && bottom45.rows == 3 && bottom45.columns == 15,"45 holes across three rows")
expect(side45.dots && side45.rows == 4,"dense side tile retains punches")
expect([normalGrid,sideGrid,bottom45].allSatisfy{(6...9).contains($0.diameter)},"normal hole diameters")
expect(!PunchLayout(card:halfway,size:normalGrid.size,large:false,compact:true).dots,"compact tier keeps proportional strip")
for grid in [normalGrid,sideGrid,bottom45,side45] {
    expect(grid.origin == grid.center(grid.card.punched-1),"disc starts in newest punch")
    let bounds = CGRect(origin:.zero,size:grid.size).insetBy(dx:grid.diameter/2+0.4,dy:grid.diameter/2+0.4)
    expect((0..<grid.card.target).allSatisfy{bounds.contains(grid.center($0))},"all hole rims fit within strip")
}
