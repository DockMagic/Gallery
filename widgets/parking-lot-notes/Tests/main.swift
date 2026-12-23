import Foundation

var checks = 0
func check(_ result:Bool,_ label:String) {
    expect(result,label)
    checks += 1
}
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
let start = cal.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59)) ?? Date()
var dataLot = try Lot.read(nil)
check(dataLot.oldest == nil,"empty")
check(dataLot.park(start) == nil,"missing input")
dataLot.topic = "  What\nnext? "
dataLot.speaker = " \t"
check(!dataLot.valid,"blank speaker")
dataLot.speaker = " Host "
let firstID = dataLot.park(start)
check(dataLot.topic.isEmpty && dataLot.speaker.isEmpty,"clear drafts")
if let car = dataLot.oldest {
    check(car.topic == "What next?" && car.speaker == "Host","clean")
    check(car.days(start.addingTimeInterval(120),cal) == 0,"midnight")
    check(car.days(start.addingTimeInterval(86400),cal) == 1,"leap month end")
    check(car.days(start.addingTimeInterval(-90000),cal) == 0,"future")
    check(!car.ticket(start.addingTimeInterval(14*86400),cal),"exactly two weeks")
    check(car.ticket(start.addingTimeInterval(14*86400+1),cal),"ticket")
    dataLot.topic = String(repeating:"9",count:10000)
    dataLot.speaker = "Design"
    check(dataLot.park(start.addingTimeInterval(100)) != nil,"long numeric topic")
    check(dataLot.oldest?.id == firstID,"oldest")
    dataLot.move(car.id,to:.follow,owner:" ")
    check(dataLot.parked.count == 2,"blank assignment")
    dataLot.move(car.id,to:.follow,owner:" Team ")
    check(dataLot.parked.count == 1 && dataLot.report(start).contains("Assigned to Team"),"assign")
    dataLot.move(car.id,to:.resolved)
    check(dataLot.report(start).contains("Resolved · Assigned to Team"),"resolution")
    dataLot.topic = "Draft 🛞"
    let restored = try Lot.read(dataLot.encode())
    check(restored == dataLot,"round trip")
    let legacy = String(decoding:try JSONEncoder().encode(dataLot.cars),as:UTF8.self)
    check(try Lot.read(legacy).cars == dataLot.cars,"old array")
    dataLot.cars.append(car)
    let duplicate = try dataLot.encode()
    check((try? Lot.read(duplicate)) == nil,"duplicate")
} else { preconditionFailure("missing car") }
check((try? Lot.read("{")) == nil,"broken storage")
check(Lot.fits(String(repeating:"x",count:490000)),"limit")
check(!Lot.fits(String(repeating:"🚗",count:122501)),"unicode limit")
let parkedCar = Car(topic:"Review",speaker:"Host",date:start)
let fortnight = start.addingTimeInterval(14*86400)
check(parkedCar.nextChange(after:start,calendar:cal) == start.addingTimeInterval(86400),"wake at first full day")
check(parkedCar.nextChange(after:fortnight,calendar:cal) == fortnight.addingTimeInterval(0.1),"wake beyond ticket boundary")
check(parkedCar.nextChange(after:fortnight.addingTimeInterval(1),calendar:cal) == fortnight.addingTimeInterval(86400),"no ticket polling")
var closed = parkedCar
closed.lane = .resolved
check(closed.nextChange(after:start,calendar:cal) == nil,"no wake for resolved")
check(drivePosition(elapsed:0,leaving:false) == 1 && drivePosition(elapsed:0.42,leaving:false) == 0,"reverse into bay")
check(drivePosition(elapsed:0,leaving:true) == 0 && drivePosition(elapsed:0.44,leaving:true) == 1,"drive out")
var displayLot = Lot()
check(displayLot.spaces(4).isEmpty,"empty bays")
for i in 0..<6 {
    displayLot.topic = "Item \(i)"
    displayLot.speaker = "Host"
    _ = displayLot.park(start.addingTimeInterval(Double(i)))
}
check(Set(displayLot.cars.map(\.paint)).count == 6,"distinct paint")
check(displayLot.spaces(4).map(\.topic) == ["Item 0","Item 3","Item 4","Item 5"],"oldest and latest three")
check(displayLot.spaces(0).isEmpty,"zero capacity")
let savedLot = try Lot.read(displayLot.encode())
check(savedLot.spaces(4) == displayLot.spaces(4),"colours survive restart")
if let oldest = displayLot.oldest {
    displayLot.move(oldest.id,to:.follow)
    check(!displayLot.spaces(4).contains(where:{$0.id == oldest.id}),"no departed cars")
}
var oldLot = Lot(cars:[parkedCar])
let migrated = try Lot.read(oldLot.encode())
check(migrated.oldest?.paintIndex != nil,"legacy colour")
print("\(checks) passed")
