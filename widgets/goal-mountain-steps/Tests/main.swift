import Foundation

let date = Day(Date(timeIntervalSince1970:1709121600)) // Feb 28, 2024, local noon or evening
let start = date.adding(0)
expectEqual(start.adding(10).until(start),-10)
expectEqual(start.until(start.adding(10)),10)
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/Los_Angeles")!
let leap = Day(Date(timeIntervalSince1970:1709121600),calendar:cal)
expectEqual(leap.adding(1,calendar:cal).day,29)
expectEqual(leap.adding(2,calendar:cal).month,3)
expectEqual(leap.adding(10,calendar:cal).until(leap.adding(12,calendar:cal),calendar:cal),2)
expectEqual(leap.adding(248,calendar:cal).until(leap.adding(251,calendar:cal),calendar:cal),3)
expectEqual(cleaned("  Learn   to\n  swim 🏊 "),"Learn to swim 🏊")
expectEqual(cleaned("\n \t"),"")
var plan = try Plan.decode(nil)
expect(plan.goals.isEmpty,"fresh storage")
plan.editor = Editor(kind:.goal,input:"  ",date:start)
plan.commit(today:start)
expect(plan.current == nil,"blank goal")
plan.editor = Editor(kind:.goal,input:"Sketch",date:start.adding(-1))
plan.commit(today:start)
expect(plan.current == nil,"past date on creation")
plan.editor?.date = start.adding(10)
plan.commit(today:start)
expectEqual(plan.current!.progress,0)
expectEqual(plan.current!.schedule(start).days,"10 days left")
for title in ["Prepare","Draw"] {
    plan.editor = Editor(kind:.camp,input:title)
    plan.commit(today:start)
}
let first = plan.current!.camps[0].id
let second = plan.current!.camps[1].id
plan.changeCamp(first) { camp in
    camp.draft = " \t"
    camp.addStep()
    expect(camp.steps.isEmpty,"empty step")
    camp.draft = "  Buy   paper"
    camp.addStep()
    camp.steps[0].done = true
}
expectEqual(plan.current!.percent,50)
expectEqual(plan.current!.reached,1)
expectEqual(plan.current!.schedule(start.adding(5)).pace,"On pace")
expectEqual(plan.current!.schedule(start.adding(4)).pace,"Ahead of pace")
expectEqual(plan.current!.schedule(start.adding(6)).pace,"Behind pace")
expectEqual(plan.current!.schedule(start.adding(9)).days,"1 day left")
expectEqual(plan.current!.schedule(start.adding(10)).days,"Due today")
expectEqual(plan.current!.schedule(start.adding(11)).days,"1 day late")
expectEqual(plan.current!.schedule(start.adding(12)).days,"2 days late")
plan.changeCamp(second) { c in
    c.steps = [Step(name:"One",done:true),Step(name:"Two")]
    c.draft = "Three"
}
expectEqual(plan.current!.percent,75)
let id = plan.current!.camps[1].steps[1].id
plan.editor = Editor(kind:.step,id:id,input:"Another step")
let raw = try plan.encoded()
let restored = try Plan.decode(raw)
expectEqual(restored,plan)
expectEqual(restored.current!.camps[1].draft,"Three")
expectEqual(restored.current!.camps[0].steps[0].name,"Buy paper")
plan.commit(today:start)
expectEqual(plan.current!.camps[1].steps[1].name,"Another step")
plan.changeCamp(second) { $0.steps[1].done = true }
expectEqual(plan.current!.percent,100)
expectEqual(plan.current!.schedule(start.adding(11)).pace,"Summit reached")
plan.editor = Editor(kind:.step,id:id)
plan.remove()
expectEqual(plan.current!.camps[1].steps.count,1)
plan.editor = Editor(kind:.camp,id:second)
plan.remove()
expectEqual(plan.current!.expanded,first)
plan.changeCamp(first) { $0.steps[0].done = false }
expectEqual(plan.current!.percent,0)
for n in 2...4 {
    plan.editor = Editor(kind:.goal,input:"Goal \(n)",date:start)
    plan.commit(today:start)
}
expectEqual(plan.goals.count,3)
expectEqual(plan.current!.name,"Goal 3")
expectEqual(plan.current!.schedule(start).planned,100)
expectEqual(plan.current!.schedule(start).days,"Due today")
while let current = plan.current {
    plan.editor = Editor(kind:.goal,id:current.id)
    plan.remove()
}
expect(plan.goals.isEmpty && plan.editor?.kind == .goal,"last deletion returns to first run")
expect((try? Plan.decode("not JSON")) == nil,"reject malformed data")
let invalid = raw.replacingOccurrences(of:"\"month\":2",with:"\"month\":99")
if invalid != raw { expect((try? Plan.decode(invalid)) == nil,"reject invalid dates") }
let route = Footpath(progress:0,wind:0,camps:[])
expectEqual(route.routeFraction(0),0)
expectEqual(route.routeFraction(1),1)
for i in 0..<1000 {
    expect(route.routeFraction(Double(i)/1000) < route.routeFraction(Double(i+1)/1000),"route moves forward")
}
print("Checked calendar days, pace, editing, storage, caps, trail geometry and empty states.")

let long = Plan.sample(start,example:"Long trail")
expectEqual(long.current!.schedule(start).compact,"999 days")
expectEqual(long.current!.schedule(start).pace,"Behind pace")
expectEqual(long.current!.schedule(start.adding(1000)).compact,"Overdue")
var tricky = Goal(name:"Almost",start:start,target:start.adding(365))
tricky.camps = [Camp(name:"Last leg", steps:(0...299).map { Step(name:"Step \($0)",done:$0<299) })]
expectEqual(tricky.percent,99)
expectEqual(tricky.schedule(start.adding(365)).pace,"Behind pace")
var draft = Plan()
draft.editor = Editor(kind:.goal,input:"First",date:start)
draft.commit(today:start)
let selected = draft.selected!
draft.editor = Editor(kind:.goal,id:selected,input:"Revised",date:start.adding(16))
draft.commit(today:start)
expectEqual(draft.current!.start,start)
expectEqual(draft.current!.target,start.adding(16))
expectEqual(draft.current!.name,"Revised")
draft.editor = Editor(kind:.camp,input:"Unused draft")
let copy = try Plan.decode(draft.encoded())
expectEqual(copy,draft)
