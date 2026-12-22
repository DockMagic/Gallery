import SwiftUI
import DockMagicKit

struct SummitPopup: View {
    let c: PopupContext
    @ObservedObject private var store = ClimbStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var confirm = false
    @State private var gust = false

    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let today = Day(tick.date)
            let data = DisplayPlan(c.isPreview,c.previewState,c.previewExample,store,today)
            VStack(spacing:12) {
                header(data)
                if store.unsaved && !c.isPreview {
                    Button("Changes not saved. Retry") { store.save() }.foregroundStyle(Color.vermilion)
                }
                if data.phase != .ready {
                    waiting(data.phase == .failed)
                } else if let draft = data.plan.editor {
                    editor(draft,data.plan,today)
                } else if let goal = data.plan.current {
                    dashboard(goal,today)
                }
            }
            .padding(18)
            .frame(width:c.size.width,height:c.size.height,alignment:.top)
            .background(Color.parchment)
            .foregroundStyle(Color.ink)
            .font(.system(size:14,weight:.medium,design:.rounded))
            .buttonStyle(.plain)
            .environment(\.locale,Locale(identifier:"en_US"))
            .environment(\.colorScheme,.light)
        }
    }

    func header(_ data: DisplayPlan) -> some View {
        HStack(spacing:7) {
            Image(systemName:"mountain.2.fill").font(.system(size:18)).foregroundStyle(Color.vermilion)
            Text("Summit Plan").font(.system(size:18,weight:.bold,design:.rounded))
            Spacer()
            if data.phase == .ready && data.plan.editor == nil {
                ForEach(Array(data.plan.goals.enumerated()),id:\.element.id) { index, goal in
                    let active = goal.id == data.plan.selected
                    Button {
                        store.plan.selected = goal.id
                    } label: {
                        Text("\(index+1)").font(.system(size:13,weight:.bold,design:.rounded))
                            .frame(width:28,height:28).foregroundStyle(active ? Color.white : .plum)
                            .background(active ? Color.ink : Color(paper:0xefe4dc),in:Circle())
                    }.help(goal.name).accessibilityLabel(goal.name)
                }
                if data.plan.goals.count < 3 {
                    Button { store.plan.editor = Editor(kind:.goal) } label: {
                        Label("Goal",systemImage:"plus").font(.system(size:12,weight:.bold))
                            .padding(.horizontal,10).frame(height:28)
                            .background(Color(paper:0xf8dfcf),in:Capsule())
                    }.accessibilityLabel("Add goal")
                }
            } else if !data.plan.goals.isEmpty && data.phase == .ready {
                Button("Cancel") { confirm = false; store.plan.editor = nil }
                    .foregroundStyle(Color.plum)
            }
        }.frame(height:28)
    }

    func waiting(_ failed: Bool) -> some View {
        VStack(spacing:16) {
            Spacer()
            Trail(progress:0,wind:0,camps:[]).frame(height:180)
            Text(failed ? "Couldn’t open your plan" : "Opening your plan").font(.title2.bold())
            if failed {
                Text("Your saved goals haven’t been changed.")
                Button("Try again") { Task { await store.load() } }.buttonStyle(Primary())
            } else {
                Text("Restoring goals, camps and steps").foregroundStyle(Color.plum)
            }
            Spacer()
        }
    }

    func editor(_ e: Editor, _ plan: Plan, _ today: Day) -> some View {
        let first = plan.goals.isEmpty
        let goal = e.kind == .goal
        let noun = goal ? "goal" : e.kind == .camp ? "milestone" : "step"
        let invalidDate = goal && e.id == nil && today.until(e.date) < 0
        let canSave = !cleaned(e.input).isEmpty && !invalidDate
        return VStack(alignment:.leading,spacing:14) {
            Trail(progress:plan.current?.progress ?? 0,wind:0,camps:plan.current?.camps.map { $0.progress == 1 } ?? [])
                .frame(height: first ? 180 : 148)
            Text(first ? "Plan your first climb" : (e.id == nil ? "Add " : "Edit ") + noun)
                .font(.system(size:26,weight:.bold,design:.serif))
            if first {
                Text("Turn milestones into camps. Check off small steps to move your flag toward the summit.")
                    .foregroundStyle(Color.plum).fixedSize(horizontal:false,vertical:true)
            } else if e.kind == .camp {
                Text("Each milestone marks an equal stretch of the trail. Add steps inside the camp to climb it.")
                    .foregroundStyle(Color.plum).fixedSize(horizontal:false,vertical:true)
            }
            VStack(alignment:.leading,spacing:6) {
                Text(goal ? "Goal name" : e.kind == .camp ? "Milestone name" : "Step").font(.headline)
                TextField(goal ? "What do you want to achieve?" : e.kind == .camp ? "Name this camp" : "Describe a small step",
                          text:Binding(get:{ c.isPreview ? e.input : store.plan.editor?.input ?? e.input },set:{ store.plan.editor?.input = $0 }))
                    .textFieldStyle(.plain).padding(12).background(.white,in:RoundedRectangle(cornerRadius:10))
                    .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(Color.plum.opacity(0.2)))
                    .onSubmit { if canSave && !confirm { store.plan.commit(today:today) } }
            }
            if goal {
                HStack {
                    Label("Target date",systemImage:"calendar").font(.headline)
                    Spacer()
                    DatePicker("Target date",selection:Binding(get:{ c.isPreview ? e.date.date() : (store.plan.editor?.date ?? e.date).date() },set:{ store.plan.editor?.date = Day($0) }),displayedComponents:.date)
                        .datePickerStyle(.field).labelsHidden().controlSize(.large)
                }
                if invalidDate { Text("Choose today or a future date.").foregroundStyle(Color.vermilion) }
            }
            Spacer(minLength:0)
            if confirm {
                HStack {
                    Text(goal ? "Delete goal and all camps?" : e.kind == .camp ? "Delete camp and its steps?" : "Delete step?")
                    Spacer()
                    Button("Keep") { confirm = false }
                    Button("Delete") { confirm = false; store.plan.remove() }.foregroundStyle(Color.vermilion).bold()
                }.frame(height:44)
            } else {
                HStack(spacing:14) {
                    if e.id != nil {
                        Button("Delete " + noun) { confirm = true }.foregroundStyle(Color.vermilion)
                    }
                    Button(e.id == nil ? (goal ? "Create goal" : "Add milestone") : "Save changes") {
                        store.plan.commit(today:today)
                    }.buttonStyle(Primary()).disabled(!canSave).opacity(canSave ? 1 : 0.55)
                }
            }
        }
    }

    func dashboard(_ g: Goal, _ today: Day) -> some View {
        let timing = g.schedule(today)
        let motion = !reduce && !c.isPreview
        return VStack(alignment:.leading,spacing:10) {
            Button {
                store.plan.editor = Editor(kind:.goal,id:g.id,input:g.name,date:g.target)
            } label: {
                HStack(spacing:8) {
                    Text(g.name.count > 72 ? String(g.name.prefix(70)) + "…" : g.name)
                        .font(.system(size:g.name.count > 22 ? 17 : 23,weight:.bold,design:.serif))
                        .multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true).help(g.name)
                    Spacer(minLength:0)
                    Text(g.target.label).font(.system(size:12,weight:.semibold)).foregroundStyle(Color.plum).fixedSize()
                    Image(systemName:"pencil").frame(width:23,height:23).background(Color(paper:0xf2e6db),in:Circle())
                }.contentShape(Rectangle())
            }.accessibilityLabel("Edit goal and target date")
            Trail(progress:g.progress,wind:gust ? 1 : CGFloat(g.reached)/CGFloat(max(1,g.camps.count))*0.45,
                  camps:g.camps.map { $0.progress == 1 })
                .frame(height:170)
                .animation(motion ? .easeInOut(duration:0.8) : nil,value:g.progress)
                .animation(motion ? .easeInOut(duration:1.4) : nil,value:gust)
                .onChange(of:g.reached) { before, after in
                    if motion && after > before { gust = true }
                }
                .task(id:gust) {
                    if gust {
                        try? await Task.sleep(for:.seconds(1.7))
                        if !Task.isCancelled { gust = false }
                    }
                }
                .accessibilityLabel("Climbed \(g.percent) percent. \(g.reached) of \(g.camps.count) camps reached.")
            HStack(spacing:10) {
                VStack(alignment:.leading,spacing:0) {
                    Text("\(g.percent)%").font(.system(size:32,weight:.heavy,design:.rounded)).monospacedDigit()
                    Text("Climbed").foregroundStyle(Color.plum)
                }
                Spacer()
                VStack(alignment:.leading,spacing:3) {
                    Text(g.percent == 100 ? "Complete" : timing.days).font(.system(size:16,weight:.bold,design:.rounded))
                    Text("\(g.reached) of \(g.camps.count) camps").foregroundStyle(Color.plum)
                }
                Spacer()
                VStack(alignment:.trailing,spacing:4) {
                    Text(timing.pace).fontWeight(.bold)
                        .foregroundStyle(timing.pace == "Behind pace" ? Color.vermilion : Color(paper:0x286357))
                    Text("Plan by today · \(timing.planned)%").foregroundStyle(Color.plum)
                }.help("Pace follows calendar days from \(g.start.label) to \(g.target.label). Each camp counts equally.")
            }.font(.system(size:12,weight:.medium,design:.rounded))
            HStack {
                Text("Milestones").font(.system(size:17,weight:.bold,design:.rounded))
                Spacer()
                Button {
                    store.plan.editor = Editor(kind:.camp)
                } label: {
                    Label("Add milestone",systemImage:"plus").font(.system(size:13,weight:.bold))
                        .foregroundStyle(Color.vermilion).frame(height:28)
                }
            }.padding(.top,3)
            if g.camps.isEmpty {
                VStack(spacing:8) {
                    Image(systemName:"tent.fill").font(.system(size:28)).foregroundStyle(Color.vermilion)
                    Text("Where’s your first camp?").font(.headline)
                    Text("Add a milestone, then break it into steps.\nEach camp counts equally toward your goal.")
                        .foregroundStyle(Color.plum).multilineTextAlignment(.center)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(Color(paper:0xf8ebde),in:RoundedRectangle(cornerRadius:14))
            } else {
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(spacing:8) {
                            ForEach(Array(g.camps.enumerated()),id:\.element.id) { i,camp in
                                campView(camp,i+1,g.expanded == camp.id).id(camp.id)
                            }
                        }.padding(.trailing,4)
                    }
                    .onAppear { if let id = g.expanded { reader.scrollTo(id,anchor:.top) } }
                    .onChange(of:g.camps.first(where: { $0.id == g.expanded })?.steps.count) { old, new in
                        if let id = g.expanded, let old, let new, new > old, new >= 4 {
                            reader.scrollTo(id,anchor:.bottom)
                        }
                    }
                    .onChange(of:g.expanded) { _, id in
                        if let id { reader.scrollTo(id,anchor:.top) }
                    }
                }
            }
        }.id(g.id)
    }

    func campView(_ camp: Camp, _ number: Int, _ open: Bool) -> some View {
        VStack(spacing:4) {
            HStack(spacing:4) {
                Button {
                    store.plan.changeGoal { $0.expanded = open ? nil : camp.id }
                } label: {
                    HStack(spacing:8) {
                        Text("\(number)").font(.system(size:12,weight:.bold)).frame(minWidth:24,minHeight:24)
                            .background(camp.progress == 1 ? Color(paper:0xc8e4d7) : Color(paper:0xffddbb),in:Circle())
                        Text(camp.name).fontWeight(.bold).multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                        Spacer()
                        Text(camp.steps.isEmpty ? "No steps" : "\(camp.count) of \(camp.steps.count)").font(.caption.bold()).foregroundStyle(Color.plum)
                        Image(systemName:open ? "chevron.up" : "chevron.down").font(.system(size:11,weight:.bold))
                    }.contentShape(Rectangle())
                }
                if open {
                    pencil("Edit milestone") { store.plan.editor = Editor(kind:.camp,id:camp.id,input:camp.name) }
                }
            }.frame(minHeight:28)
            if open {
                ForEach(camp.steps) { step in
                    HStack(spacing:4) {
                        Button {
                            store.plan.changeCamp(camp.id) { item in
                                if let index = item.steps.firstIndex(where: { $0.id == step.id }) {
                                    item.steps[index].done.toggle()
                                }
                            }
                        } label: {
                            HStack(spacing:10) {
                                Image(systemName:step.done ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size:18)).foregroundStyle(step.done ? Color(paper:0x357568) : Color.plum)
                                Text(step.name).multilineTextAlignment(.leading)
                                    .foregroundStyle(step.done ? Color.plum : .ink)
                                Spacer()
                            }.frame(minHeight:26).contentShape(Rectangle())
                        }.accessibilityValue(step.done ? "Done" : "To do")
                        pencil("Edit step") { store.plan.editor = Editor(kind:.step,id:step.id,input:step.name) }
                    }
                }
                HStack {
                    TextField("Add a small step",text:Binding(get:{ c.isPreview ? camp.draft : store.plan.current?.camps.first(where:{ $0.id == camp.id })?.draft ?? "" },set:{ value in
                        store.plan.changeCamp(camp.id) { $0.draft = value }
                    })).textFieldStyle(.plain).onSubmit { store.plan.changeCamp(camp.id) { $0.addStep() } }
                    Button("Add") { store.plan.changeCamp(camp.id) { $0.addStep() } }
                        .foregroundStyle(Color.vermilion).bold().frame(minWidth:36,minHeight:26)
                        .disabled(cleaned(camp.draft).isEmpty)
                }.padding(.horizontal,10).padding(.vertical,3)
                    .background(Color(paper:0xf9f0e8),in:RoundedRectangle(cornerRadius:8))
            }
        }
        .padding(.horizontal,12).padding(.vertical,8)
        .background(Color.white,in:RoundedRectangle(cornerRadius:13))
        .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(Color.plum.opacity(0.14)))
    }

    func pencil(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:"pencil").font(.system(size:14)).foregroundStyle(Color.plum)
                .frame(width:26,height:26).contentShape(Rectangle())
        }.accessibilityLabel(title).help(title)
    }
}

struct Primary: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:15,weight:.bold,design:.rounded))
            .frame(maxWidth:.infinity,minHeight:44).foregroundStyle(.white)
            .background(configuration.isPressed ? Color.ink : Color.vermilion,in:RoundedRectangle(cornerRadius:12))
    }
}
