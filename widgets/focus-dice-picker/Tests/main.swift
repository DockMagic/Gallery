var r = Round()
let date = Date(timeIntervalSince1970: 86398.5)
r.start(date)
expect(r.end == nil && r.available.isEmpty, "Check r.end == nil && r.available.isEmpty")
r.edit(0,"  \n ")
r.edit(5,"  Read  ")
expect(r.available == [5], "Check r.available == [5]")
r.pick = r.available.randomElement()
expect(r.title == "Read", "Check r.title == Read")
r.start(date)
r.edit(5,"")
expect(r.pick == nil && r.session == "Read", "Check r.pick == nil && r.session == Read")
for (t,label) in [(0.0,"15:00"),(0.9,"15:00"),(1,"14:59"),(840,"1:00"),(899.5,"0:01"),(900,"Done"),(10000,"Done")] {
 expect(r.clock(date.addingTimeInterval(t)) == label, "Check r.clock(date.addingTimeInterval(t)) == label")
}
for i in 0..<6 { r.edit(i,"Task \(i)") }
expect(r.available == Array(0..<6), "Check r.available == Array(0..<6)")
r.pick = 4
r.start(date.addingTimeInterval(60))
expect(r.end == date.addingTimeInterval(900), "Check r.end == date.addingTimeInterval(900)")
let copy = try! Round.decode(r.encode())
expect(copy == r, "Check copy == r")
for bad in ["bad","{\"tasks\":[]}","{\"tasks\":[\"\",\"\",\"\",\"\",\"\",\"\"],\"pick\":8}"] {
 expect((try? Round.decode(bad)) == nil, "Check (try? Round.decode(bad)) == nil")
}
print("Round tests passed")
let frames = (0...720).map { Pose(Double($0)/720) }
expect(frames.allSatisfy { p in
    let extent = p.scale * (abs(sin(p.pitch)*sin(p.yaw)) + abs(cos(p.pitch)) + abs(sin(p.pitch)*cos(p.yaw)))
    return extent + p.lift*0.16 < 46.0/72 && extent + p.lift*0.10 < 0.58
}, "Die stays inside the available space")
expect(frames.filter { $0.lift > 0.99 }.count > 0, "First throw")
expect(Pose(0.64).lift > Pose(0.9).lift, "Bounces decay")
expect(abs(Pose(1).lift) < 0.0001 && Pose(1).offset == 0, "Lands in center")
expect(cos(Pose(1).pitch)*cos(Pose(1).yaw) > 0.88, "Winning face points forward")

let app = WidgetsApp()
expect(app.widgets.map { $0.id } == ["task-dice"], "App exposes Task Dice under its installed ID")
expect(app.permissions.isEmpty, "No permissions required")
expect(DiceModel.preview.ready && DiceModel.preview.round == Round(), "Preview starts without live storage")
let emptySave = try! Round().encode()
expect((try? Round.decode(emptySave)) == Round(), "First launch state round trip")
for face in 0..<6 {
    var single = Round()
    single.edit(face, "Write")
    single.pick = single.available.randomElement()
    let restored = try! Round.decode(single.encode())
    expect(restored.pick == face && restored.title == "Write", "Restore each possible die face")
    single.edit(face, " ")
    expect(single.pick == nil, "Removing the only task clears selection")
}
for field in ["\"pick\":-1", "\"pick\":0", "\"end\":1", "\"session\":\"Write\""] {
    let raw = "{\"tasks\":[\"\",\"\",\"\",\"\",\"\",\"\"]," + field + "}"
    expect((try? Round.decode(raw)) == nil, "Reject invalid selection or partial timer")
}
