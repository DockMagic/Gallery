import Foundation

func check(_ ok:Bool, _ message:String) {
    expect(ok,message)
}
do {
    var r = try Run.read(nil)
    check(r.next == nil && r.groups.isEmpty,"Empty team")
    r.finish(at:Date())
    check(r.finished == nil,"No empty finish")
    let a = Drink(kind:"Flat white",milk:"Oat")
    r.draft = Draft(name:"  ",drink:a)
    r.apply()
    check(r.people.isEmpty,"Blank name")
    r.draft = Draft(name:"Jo",drink:a)
    r.apply()
    r.draft = Draft(name:"jo",drink:a)
    r.apply()
    check(r.people.count == 1,"Duplicate")
    r.draft = Draft(name:"May",drink:Drink(kind:" flat  WHITE ",milk:"oat"))
    r.apply()
    for person in r.people { r.toggle(person.id) }
    check(r.groups.count == 1 && r.order.contains("2 ×"),"Group case and spaces")
    check(r.total == nil,"Missing price")
    r.price(a.key,money(325))
    check(r.total == 650,"Per cup total")
    guard let jo = r.next else { throw Run.Problem.invalid }
    r.draft = Draft(editing:jo.id,once:true,name:"Jo",drink:Drink(kind:"Tea",sugar:2))
    let restored = try Run.read(r.encoded())
    check(restored.draft?.drink.kind == "Tea" && restored.total == 650,"Draft and prices survive")
    r.apply()
    check(r.groups.count == 2 && r.next?.usual == a,"One run edit")
    let formatter = ISO8601DateFormatter()
    guard let end = formatter.date(from:"2024-02-29T23:59:59Z") else { throw Run.Problem.invalid }
    r.finish(at:end)
    check(r.next?.name == "May" && r.groups.isEmpty,"Rotation and cleanup")
    r.toggle(jo.id)
    check(r.groups.first?.drink == a,"Restore usual")
    r.finish(at:end.addingTimeInterval(2))
    let saved = try Run.read(r.encoded())
    check(saved.finished == end.addingTimeInterval(2) && saved.next?.name == "Jo","Midnight month rollover and tie")
    let old = try Run.read(String(decoding:JSONEncoder().encode(saved.people),as:UTF8.self))
    check(old.next?.turns == 1,"Earlier array format")
    check((try? Run.read("broken")) == nil,"Corrupt storage")
    check((try? Run.read("{\"people\":[],\"version\":4}")) == nil,"Unknown version")
    check(!Drink(kind:"Tea",sugar:Int.max).valid,"Sugar limit")
    let us = Locale(identifier:"en_US")
    check(cents("1.500,25",locale:Locale(identifier:"vi_VN")) == 150025,"Grouped decimal")
    check(cents("999,999,999.99",locale:us) == 99999999999,"Maximum price")
    for bad in ["-2","3.456","1,00","NaN","1e7",String(repeating:"9",count:1000)] {
        check(cents(bad,locale:us) == nil,"Invalid price")
    }
} catch { expect(false,"Unexpected error \(error)") }

var team = Run()
for name in ["Sarah","Anna","Priya","James","Emma","Oliver","Daniel","Alexandra Montgomery",String(repeating:"W",count:40)] {
    team.draft = Draft(name:name,drink:Drink(kind:"Latte"))
    team.apply()
    expect(team.people.last?.name == name && team.draft == nil,"Save " + name)
}
expect(team.issue(Draft(name:String(repeating:"A",count:41),drink:Drink(kind:"Tea"))) != nil,"40 character limit")
for p in team.people.prefix(3) { team.toggle(p.id) }
expect(team.shares.count == 3 && team.shares.allSatisfy{$0.amount == nil},"Pending shares")
team.price(Drink(kind:"Latte").key,money(450))
expect(team.shares.map{$0.name} == ["Sarah","Anna","Priya"],"Every person listed")
expect(team.shares.compactMap{$0.amount} == [450,450,450] && team.total == 1350,"Separate amounts")
expect(money(450).hasSuffix("50") && money(1350).hasSuffix("50") && money(0).hasSuffix("00"),"Two decimal places")
expect((try? Run.read(team.encoded()))?.people == team.people,"Full names saved")
