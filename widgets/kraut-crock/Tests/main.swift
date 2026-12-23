import Foundation
var count = 0
func check(_ condition:Bool,_ label:String) {
    expect(condition,label)
    count += 1
}
var r = Recipe(name:"A",weight:"850")
check(r.valid && r.salt == 17 && r.base == "Vegetables","dry default")
let started = Jar(recipe:r)
check(started.press == nil && started.taste == nil,"new jars start with both reminders off")
r.brine = true
r.weight = "500"
r.percent = "3,5"
check(r.base == "Water" && r.salt == 17.5,"brine")
check(grams(17.5) == "17.5 g" && grams(10) == "10 g","format")
for bad in ["","0","-1","NaN","inf","3.1.4","1e300","1000001",String(repeating:"9",count:500)] {
    var other = r
    other.weight = bad
    check(!other.valid,"bad weight")
}
r.temperature = "-101"
check(!r.valid,"temperature")
r.temperature = "20"
r.percent = "101"
check(!r.valid,"percent")
r.percent = "2"
r.name = " "
check(!r.valid,"blank")
r.name = String(repeating:"Long jar ",count:20)
check(r.valid,"long name")
let cal = Calendar(identifier:.gregorian)
if let start = cal.date(from:DateComponents(year:2024,month:1,day:31,hour:23,minute:59)) {
    var j = Jar(recipe:r,start:start,press:start,taste:start,notes:"Fresh")
    check(j.day(start,calendar:cal)==1,"first")
    check(j.day(start.addingTimeInterval(60),calendar:cal)==2,"month end")
    let march = shifted(start,30,calendar:cal)
    check(cal.component(.day,from:march)==1 && j.day(march,calendar:cal)==31,"leap day")
    let book = Book(jars:[Jar(recipe:r,start:march),j],draft:r)
    check(book.active.first?.id == j.id,"oldest")
    let copy = try Book.read(book.encoded())
    check(copy.draft == r && copy.jars.last?.notes == "Fresh" && copy.jars.last?.taste == start,"roundtrip")
    let legacy = try Book.read(String(decoding:JSONEncoder().encode([j]),as:UTF8.self))
    check(legacy.active.count==1,"legacy")
    j.finish(march)
    check(j.day(shifted(march,1),calendar:cal)==31 && j.taste == nil && j.press == nil,"freeze")
    check(Book(jars:[j]).active.isEmpty,"cellar")
    check((try? Book.read(Book(jars:[j,j]).encoded())) == nil,"duplicate")
} else {preconditionFailure("calendar")}
check((try? Book.read("{")) == nil,"broken")
check(Book().active.isEmpty,"empty")
print(count,"checks run")
