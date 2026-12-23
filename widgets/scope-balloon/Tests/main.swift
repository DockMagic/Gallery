import Foundation

func checkLedger(_ condition: Bool, _ message: String = "", line: Int = #line) {
    expect(condition, "Ledger rule on line \(line) \(message)")
}
func verifyLedger() throws {
    let us = Locale(identifier:"en_US")
    let de = Locale(identifier:"de_DE")
    checkLedger(number("1.500,75",locale:de) == 1500.75)
    checkLedger(number("1,500.75",locale:us) == 1500.75)
    for bad in ["","-1","0","1e20","NaN","Inf","1.234","1,23","1000000000",String(repeating:"9",count:900)] {
        checkLedger(number(bad,locale:us) == nil)
    }
    checkLedger(number("999999999",locale:us) == 999999999)
    checkLedger(digits(10) == "10" && digits(0.50) == "0.5")
    var l = Ledger()
    checkLedger(l.worst == nil)
    l.draft = Draft(project:true,name:"  ",amount:"200",hours:"8")
    checkLedger(!l.commit())
    l.draft?.name = "Landing"
    checkLedger(l.commit())
    l.draft = Draft(project:false,name:"Search",hours:"2")
    checkLedger(l.commit())
    guard let p = l.current, let e = p.extras.first else { throw LedgerError.invalid }
    checkLedger(p.planned == 25 && p.effective == 20 && p.percent == "25%")
    checkLedger(p.request([]) == nil)
    checkLedger(p.request([e.id])?.contains("USD 50.00") == true)
    l.draft = Draft(project:false,editing:e.id,name:e.name,hours:"2",charge:.billed)
    checkLedger(l.commit() && l.current?.free == 0)
    l.draft = Draft(project:false,editing:e.id,name:e.name,hours:"2",charge:.declined)
    checkLedger(l.commit() && l.current?.effective == 25)
    l.update(p)
    l.update(Project(name:"Shop",price:100,estimate:2))
    checkLedger(l.worst?.id == p.id)
    l.draft = Draft(project:false,name:"Draft")
    let saved = try l.encoded()
    let restored = try Ledger.read(saved)
    checkLedger(restored.current?.name == "Shop" && restored.worst?.free == 2 && restored.draft?.name == "Draft")
    let old = try Ledger.read(#"{"projects":[]}"#)
    checkLedger(old.projects.isEmpty)
    checkLedger((try? Ledger.read("bad")) == nil)
    checkLedger((try? Ledger.read(#"{"version":99,"projects":[]}"#)) == nil)
    let calendar = Calendar(identifier:.gregorian)
    let end = calendar.date(from:DateComponents(year:2028,month:2,day:29,hour:23,minute:59))
    guard let end else { throw LedgerError.invalid }
    for date in [end,end.addingTimeInterval(60)] {
        let reopened = try Ledger.read(saved)
        checkLedger(reopened.worst?.percent == "25%", "Ledger must persist across \(date)")
    }
    l.draft?.name = String(repeating:"a",count:500001)
    checkLedger((try? l.encoded()) == nil)
    var edits = Ledger.example("Edit extra")
    guard let original = edits.current, let target = edits.draft?.editing else { throw LedgerError.invalid }
    let selection = Set(original.extras.map(\.id))
    edits.deleteEditedItem()
    checkLedger(edits.current?.free == 7 && edits.draft == nil)
    checkLedger(edits.retainedSelection(selection,from:original.id) == selection.subtracting([target]))
    edits.draft = Draft(project:true,name:"Fresh",amount:"900",hours:"12")
    checkLedger(edits.commit())
    checkLedger(edits.retainedSelection(selection,from:original.id).isEmpty)
    let fresh = edits.current?.id
    edits.selected = original.id
    checkLedger(edits.retainedSelection(selection,from:fresh).isEmpty)
    edits.draft = Draft(project:true,editing:fresh)
    edits.deleteEditedItem()
    checkLedger(edits.projects.count == 2)
    edits.draft = Draft(project:true,editing:original.id)
    edits.deleteEditedItem()
    let remaining = try Ledger.read(edits.encoded())
    checkLedger(remaining.current?.id == fresh && remaining.worst?.percent == "0%")
    edits.draft = Draft(project:true,editing:fresh)
    edits.deleteEditedItem()
    checkLedger(edits.current == nil && edits.worst == nil && edits.selected == nil && edits.draft == nil)
    let light = BalloonPose(load:0.3,height:187)
    let heavier = BalloonPose(load:0.4,height:187)
    checkLedger((heavier.scale - light.scale)*187 > 13)
    checkLedger((heavier.center - light.center)*187 > 8)
    for height: CGFloat in [14,30,52,118,187] {
        for load in [0.0,0.3,0.4,1.0,1e12] {
            let pose = BalloonPose(load:load,height:height)
            checkLedger(pose.center >= pose.scale/2 && pose.center + pose.scale/2 <= 1)
        }
    }
    print("Ledger checks passed")
}
try verifyLedger()
