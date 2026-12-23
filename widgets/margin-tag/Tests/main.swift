import Foundation
var count = 0
func check(_ ok:Bool,_ label:String) {
    count += 1
    expect(ok,label)
}
func runChecks() throws {
    for pair in [["Cost":"12","Price":"24"],["Cost":"12","Margin":"50"],["Cost":"12","Markup":"100"],["Price":"24","Margin":"50"],["Price":"24","Markup":"100"]] {
        let q = try Tag(fields:pair).solve()
        check(q.price==24 && q.cost==12 && q.margin==50 && q.markup==100,"pair \(pair)")
    }
    for bad in [["Markup":"20","Margin":"10"],["Cost":"5","Margin":"100"],["Price":"6","Markup":"-100"],["Cost":"0","Price":"2"],["Cost":"1","Price":"1","Tax":"101"],["Cost":"1","Price":"1","Fixed":"-1"],["Cost":"1","Price":"1","Market":"NaN"],["Price":"1","Cost":"1e9"],["Cost":"999999999","Markup":"100"],["Price":"4","Cost":"0.001"],["Cost":"1","Margin":"2","Price":"3"],[:]] {
        check((try? Tag(fields:bad).solve()) == nil,"reject \(bad)")
    }
    var t = Tag(name:"Pot",fields:["Price":"13","Cost":"12","Market":"8","Fixed":"0,30","Tax":"5"])
    let q = try t.solve()
    check(q.profit == -0.34 && q.margin>0,"fee loss")
    check(q.tax==0.65 && money(q.price+q.tax)=="$13.65","tax")
    check(percent(q.margin)=="7.69%","round")
    t.slide(9,cost:12)
    let low = try t.solve()
    check(low.markup == -25 && percent(low.margin)=="-33.33%","slider")
    var b = try Book.read(nil)
    check(b.tags.isEmpty,"empty")
    b.draft = t
    let jan = Date(timeIntervalSince1970:1706745599)
    b.save(at:jan)
    b.draft = Tag(name:"Bowl",fields:["Cost":"4","Margin":"50"])
    b.save(at:jan.addingTimeInterval(1))
    b.draft.fields["Cost"]="1."
    let restored = try Book.read(b.encoded())
    check(restored.tags==b.tags && restored.draft==b.draft,"round trip")
    check(restored.tags.first?.name=="Bowl" && restored.tags.last?.date==jan,"midnight month rollover")
    let old = try JSONEncoder().encode(b.tags)
    let migrated = try Book.read(String(decoding:old,as:UTF8.self))
    check(migrated.tags==b.tags,"legacy")
    check((try? Book.read("broken")) == nil,"corruption")
    b.open(t)
    b.save()
    check(b.tags.count==2 && b.tags.first?.id==t.id,"update")
    print(count,"checks completed")
}
do { try runChecks() } catch { expect(false,error.localizedDescription) }
