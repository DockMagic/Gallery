import Foundation

var p = Lunch(guests: 17)
expect(p.count(.main).target == 17, "One main per guest")
expect(p.count(.side).target == 17, "One side per guest")
expect(p.count(.dessert).target == 13, "17 times three quarters is 12.75, so bring 13")
expect(p.count(.starter).target == 9, "Half of 17 rounds up to 9")
expect(p.shortage?.course == .main, "Tied gaps start with mains")
p.guests = 20
expect(p.count(.dessert).target == 15, "20 guests need exactly 15 dessert portions")
p.shares["drinks"] = 125
expect(p.count(.drinks).target == 25, "A drink and a quarter each gives 25 for 20")
expect(p.shortage?.course == .drinks, "Largest absolute shortage wins")
var settings = Targets(p)
settings.guests = "  8 \n"
settings.shares["main"] = "99"
expect(settings.problem != nil,"Mains cannot dip below the guest count")
settings.shares["main"] = " 150 % "
settings.shares["side"] = "0"
expect(settings.problem != nil,"Sides always cover the guests")
settings.shares["side"] = "100"
settings.shares["starter"] = "0"
expect(settings.problem == nil,"Accept spaces and percent signs")
settings.apply(to:&p)
expect(p.guests == 8 && p.count(.main).target == 12 && p.count(.starter).target == 0,"Custom and optional courses")
settings.shares["dessert"] = "501"
expect(settings.problem != nil,"Reject extreme shares")
for bad in ["0","-2","9999999999999999999999999999999999999999","", "   ", "2.5", "12a","10000"] {
    var s = Targets(p)
    s.guests = bad
    expect(s.problem != nil,"Reject bad guest count \(bad)")
    var t = Ticket()
    t.name = "Soup"
    t.who = "A"
    t.portions = bad
    expect(t.dish == nil,"Reject invalid portions \(bad)")
}
var t = Ticket()
expect(t.problem != nil, "Unfinished dish needs a name")
t.name = " Soup  "
t.portions = " 6 "
expect(t.dish == nil, "Require contributor")
t.who = " Street group "
expect(t.dish?.name == "Soup" && t.dish?.portions == 6,"Clean pasted text")
var meal = Dish(name:"Soup",who:"A",course:.main,portions:6)
expect(meal.result(for:"nuts") == .unknown,"Untagged food is always unknown")
meal.allergens = "Peanuts, gluten"
expect(meal.result(for:" NUTS ") == .matched,"Find nuts inside peanuts")
expect(meal.result(for:"Gluten") == .matched,"Find gluten regardless of case")
expect(meal.result(for:"milk") == .other,"An unmatched note is no guarantee")
for (one, many) in [("egg","eggs"), ("peanut","peanuts"), ("walnut","walnuts"),
                    ("sesame seed","sesame seeds"), ("seed","seeds"), ("berry","berries"),
                    ("peach","peaches"), ("milk","dairy"), ("gluten","wheat")] {
    var dish = meal
    dish.allergens = one
    expect(dish.result(for:many) == .matched, "Searching \(many) finds a \(one) tag")
    dish.allergens = many
    expect(dish.result(for:one) == .matched, "Searching \(one) finds a \(many) tag")
}
var mixed = meal
mixed.allergens = "  Egg; PEANUT / Dairy  "
expect(mixed.result(for:"  walnuts, EGGS ") == .matched, "Normalize every query word, including later ones")
expect(mixed.result(for:"peanuts") == .matched, "Match uppercase tags next to punctuation")
expect(mixed.result(for:"milk") == .matched, "Search related tags inside a list")
expect(mixed.result(for:"walnuts") == .other, "A peanut tag alone does not match walnuts")
expect(mixed.tags == "Egg; PEANUT / Dairy", "Search preserves the contributor’s actual notes")
for general in ["nut", "Nuts", "tree nuts"] {
    let pie = Dish(name:"Berry pie",who:"Kit",course:.dessert,portions:16,allergens:"\(general), gluten")
    for name in ["walnut", "almond", "hazelnut", "cashew", "pecan", "pistachio", "macadamia", "brazil", "peanut"] {
        expect(pie.result(for:name) == .matched, "Searching \(name) finds \(general)")
        let plural = name == "brazil" ? "Brazil nuts" : name + "s"
        expect(pie.result(for:plural) == .matched, "Searching \(plural) finds \(general)")
        var specific = Dish(name:"Cake",who:"Jo",course:.dessert,portions:8,allergens:name)
        expect(specific.result(for:general) == .matched, "Searching \(general) finds \(name)")
        specific.allergens = plural
        expect(specific.result(for:general) == .matched, "Searching \(general) finds \(plural)")
    }
    expect(pie.result(for:"milk") == .other, "A general nut tag does not match milk")
}
let untaggedPie = Dish(name:"Pie",who:"Kit",course:.dessert,portions:4)
expect(untaggedPie.result(for:"almonds") == .unknown, "Untagged pie remains unknown for almond searches")
p.place(meal)
expect(p.count(.main).gap == 6,"Six main portions still needed")
meal.portions = 40
p.place(meal)
expect(p.count(.main).gap == 0 && p.dishes.count == 1,"Edit in place and never request negative portions")
meal.course = .side
p.place(meal)
expect(p.count(.main).gap == 12 && p.count(.side).gap == 0,"Moving changes both totals")
expect(p.message.contains("Mains — 12 portions") && !p.message.contains("Sides") && !p.message.contains("Soup"),"Message includes only gaps and no private names")
for course in Course.allCases { p.place(Dish(name:"Item",who:"Helper",course:course,portions:20)) }
expect(p.shortage == nil && p.message.contains("covered"),"All covered")
for n in 0...2 {
    let lunch = Lunch(guests:n)
    expect(lunch.count(.dessert).target == n,"Tiny groups round dessert up")
    for noun in ["portion","dish","guest","day"] {
        let suffix = n == 1 ? "" : (noun == "dish" ? "es" : "s")
        expect(quantity(n,noun) == "\(n) \(noun)\(suffix)","Count \(noun) correctly for \(n)")
    }
}
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
let now = cal.date(from:DateComponents(year:2027,month:1,day:1,hour:0,minute:1)) ?? Date()
p.updated = now
expect(p.age(at:now,calendar:cal) == "Today","Today")
p.updated = now.addingTimeInterval(-120)
expect(p.age(at:now,calendar:cal) == "Yesterday","Two minutes across midnight at New Year")
p.updated = now.addingTimeInterval(86400)
expect(p.age(at:now,calendar:cal) == "Today","Tomorrow from clock skew never produces negative age")
p.updated = cal.date(from:DateComponents(year:2024,month:2,day:28))
let march = cal.date(from:DateComponents(year:2024,month:3,day:1)) ?? Date()
expect(p.age(at:march,calendar:cal) == "2 days ago","Leap day and month end")
var archive = Archive()
let book = Book(lunch:p,ticket:t)
expect((try? archive.encode(book)) == nil,"Do not write before reading")
let empty = try? archive.read(nil)
expect(empty?.lunch.dishes.isEmpty == true && empty?.lunch.guests == 0,"First run is empty")
let saved = try? archive.encode(book)
var reopened = Archive()
let restored = try? reopened.read(saved)
expect(restored == book,"Save and reopen the whole table including draft fields and dates")
let old = try? reopened.read(#"{"guests":5,"shares":{},"dishes":[{"name":"Pie","who":"A","portions":1,"course":"dessert","id":"00000000-0000-0000-0000-000000000001"}]}"#)
expect(old?.lunch.count(.dessert).gap == 3 && old?.lunch.dishes.first?.tags == "","Read an earlier table without tags or timestamp")
let corrupt = try? reopened.read("{")
expect(corrupt == nil && (try? reopened.encode(book)) == nil,"Failed read blocks writes even after success")
let invalid = try? reopened.read(#"{"guests":9223372036854775807,"shares":{},"dishes":[]}"#)
expect(invalid == nil && !reopened.readable,"Unsafe saved counts never reach the calculator")
expect(Drop(time:0,distance:56).lift == 1 && Drop(time:0.6,distance:56).lift == 0,"Drop meets the table after three tenths")
expect(abs(Drop(time:0.8,distance:56).lift*56-6) < 0.01,"Visible six point rebound")
expect(Drop(time:1,distance:56).lift < 0.001,"Plate settles at five tenths")
let nut = Dish(name:"Cake",who:"B",course:.dessert,portions:2,allergens:"Walnut")
expect(nut.result(for:"nuts") == .matched,"Nuts also finds singular walnut tags")
let slots: [Course] = [.starter,.main,.side,.dessert,.drinks,.supplies]
for (i,course) in slots.enumerated() {
    let point = CGPoint(x:70+i*111,y:180)
    expect(TablePopup.destination(point) == course, "Drag to the center of " + course.title)
}
expect(TablePopup.destination(CGPoint(x:684,y:200)) == nil,"Release to right of cloth cancels drag")
expect(TablePopup.destination(CGPoint(x:345,y:301)) == nil,"Release below cloth cancels drag")
var maxPlan = Lunch(guests:9999,shares:["supplies":500])
expect(maxPlan.count(.supplies).target == 49995,"Largest valid target is five times guest count")
var reload = Archive()
let newer = try? reload.read(#"{"version":3,"lunch":{"guests":15,"dishes":[],"shares":{}}}"#)
expect(newer == nil && !reload.readable,"Never overwrite an unknown newer format")
let blank = try? reload.read(nil)
let encodedEmpty = try? reload.encode(Book())
expect(blank == Book() && encodedEmpty != nil,"Read before saving the first empty table")
let mealID = meal.id
p.dishes.removeAll { $0.id == mealID }
expect(!p.dishes.contains(where:{ $0.id == mealID }),"Deleted dish leaves the table")
