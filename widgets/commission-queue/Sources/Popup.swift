import SwiftUI

struct CommissionsPopup: View {
    @ObservedObject var model:Studio
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var pages:[Stage:Int] = [:]
    @State private var month = Day.today.first
    @State private var day:Day?
    @State private var confirm:UUID?

    @State private var ticked = false
    var editing: Bool { model.book.draft != nil }
    func edit(_ draft:Draft) {
        confirm = nil
        month = draft.due.first
        model.change { $0.draft = draft }
    }
    func reveal(_ job:Job) {
        let group = model.book.jobs.filter{$0.stage == job.stage}
        pages[job.stage] = (group.firstIndex{$0.id == job.id} ?? 0)/3
        model.selected = job.id
    }

    var header: some View {
        HStack(spacing:14) {
            Text("Commissions").font(.system(size:28,weight:.semibold,design:.serif)).foregroundStyle(Color.linen)
            Spacer()
            if model.phase == .ready {
                VStack(alignment:.trailing,spacing:1) {
                    Text("Total unpaid").caption().foregroundStyle(Color(0xd2dcc8))
                    Text(Amount.text(model.book.unpaid)).font(.system(size:19,weight:.bold,design:.rounded)).monospacedDigit().foregroundStyle(Color.brass)
                }
                if !editing {
                    Button { edit(Draft()) } label: { Label("New job",systemImage:"plus") }
                        .buttonStyle(StudioButton(color:Color.brass,text:Color.ink))
                }
            }
        }.frame(height:48)
    }
    var toolbar:some View {
        HStack(spacing:5) {
            ForEach([false,true],id:\.self) { tab in
                let active = model.monthView == tab
                Button(tab ? "Month" : "Rack") {
                    if tab { month = (model.current?.due ?? model.today).first; day=nil }
                    else if let job=model.current { reveal(job) }
                    model.monthView = tab
                }.buttonStyle(StudioButton(color:active ? Color.linen : Color.pine,text:active ? Color.ink : Color.linen))
            }
            Spacer()
            Text(model.monthView ? "Select a date to see jobs" : "Drag a canvas to change stage")
                .font(.system(size:12,weight:.medium)).foregroundStyle(Color(0xd9e2d2))
        }.frame(height:32)
    }
    var leftSide:some View {
        VStack(spacing:12) {
            toolbar
            if model.monthView {
                VStack(spacing:12) {
                    CalendarPage(month:$month,selected:day,today:model.today,jobs:model.book.jobs) { selected in
                        day=selected
                        if let job = model.book.jobs.first(where:{$0.due == selected}) { reveal(job) }
                    }
                    Divider()
                    HStack {
                        Text(day?.label ?? month.title).font(.system(size:15,weight:.bold,design:.serif))
                        Spacer()
                        if day != nil { Button("All month") { day=nil }.buttonStyle(.plain).foregroundStyle(Color.rust) }
                    }
                    let list = model.book.jobs.filter{ $0.due.first == month && (day == nil || day == $0.due) }.sorted{$0.due < $1.due}
                    if list.isEmpty {
                        Text("No portraits due here.").foregroundStyle(Color.pine)
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVStack {
                                ForEach(list) { job in
                                    Button { reveal(job) } label: {
                                        HStack {
                                            Text(job.due.short).frame(width:52,alignment:.leading)
                                            ClientName(job.client).bold()
                                            Spacer()
                                            Text(job.stage.name)
                                        }.padding(6).background(RoundedRectangle(cornerRadius:4).fill(Color.pine.opacity(model.current?.id == job.id ? 0.14 : 0.05)))
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }.padding(16).frame(width:412,height:468).foregroundStyle(Color.ink).background(Paper())
                    .onChange(of:month) { _,_ in day=nil }
            } else {
                Rack(model:model,pages:$pages)
            }
        }.frame(width:412,height:512)
    }
    var welcome:some View {
        VStack(spacing:16) {
            Spacer()
            Brushes().frame(width:110,height:116)
            Rail().frame(width:164,height:10)
            Text(model.phase == .failed ? "Rack unavailable" : model.phase == .loading ? "Opening the studio" : "Your rack is ready")
                .font(.system(size:20,weight:.semibold,design:.serif))
            Text(model.phase == .failed ? "Your saved jobs couldn’t be read. Editing is paused to protect them." : model.phase == .loading ? "Reading your saved commissions." : "Add a client and a deadline. Drag their portrait between shelves as the work progresses.")
                .multilineTextAlignment(.center).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
            if model.phase == .failed {
                Button("Try again") { Task { await model.load() } }
            } else if model.phase == .ready {
                Button("Add your first job") { edit(Draft()) }
            }
            Spacer()
        }.padding(20).frame(width:252,height:512).foregroundStyle(Color.ink).background(Paper())
    }
    func advance(_ job:Job, _ stage:Stage) {
        var revised=job
        revised.stage=stage
        withAnimation(reduce ? nil : .easeInOut(duration:0.6)) {
            model.change { $0.put(revised) }
            reveal(revised)
        }
    }
    func details(_ job:Job) -> some View {
        VStack(alignment:.leading,spacing:10) {
            HStack(spacing:10) {
                Portrait(variant:job.variant,progress:job.stage.fill).frame(width:48,height:57)
                    .shadow(color:.black.opacity(0.25),radius:2,y:2)
                VStack(alignment:.leading,spacing:3) {
                    Text(job.stage.name).caption().foregroundStyle(Color.rust)
                    ViewThatFits(in:.vertical) {
                        Text(job.client).fixedSize(horizontal:false,vertical:true)
                        ClientName(job.client)
                    }.font(.system(size:21,weight:.semibold,design:.serif)).frame(maxHeight:53)
                }
                Spacer(minLength:0)
            }
            ScrollView {
                VStack(alignment:.leading,spacing:3) {
                    Text(job.details.isEmpty ? "Portrait" : job.details)
                    if !job.size.isEmpty { Text(job.size).bold().foregroundStyle(Color.pine) }
                }.frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
            }.frame(height:46)
            HStack {
                Text(job.due.label)
                Spacer()
                Text(job.stage == .done ? "Done" : job.due.countdown(model.today)).bold()
                    .foregroundStyle(job.stage != .done && job.due.distance(from:model.today) <= 3 ? Color.rust : Color.pine)
            }.font(.system(size:12,weight:.medium))
            Divider()
            VStack(spacing:4) {
                entry("Price",job.price)
                entry("Deposit",job.deposit)
                if let later=job.further, later > 0 { entry("Later paid",later) }
                entry("Balance",job.balance).bold().foregroundStyle(job.balance > 0 ? Color.rust : Color.pine)
            }
            Divider()
            HStack(spacing:5) {
                VStack(alignment:.leading,spacing:2) {
                    Text("Revisions").caption()
                    Text("\(job.used) of \(job.agreed) used").bold()
                }
                Spacer()
                tick(job,-1)
                tick(job,1)
            }
            if job.stage != .done {
                Button {
                    var revised = job
                    revised.remind = job.remind != true
                    model.change { $0.put(revised) }
                } label: {
                    HStack(spacing:7) {
                        Image(systemName:job.remind == true ? "checkmark.square.fill" : "square").font(.system(size:18))
                        VStack(alignment:.leading,spacing:2) {
                            Text("Remind me").bold()
                            Text(model.reminderNote(job)).font(.system(size:11)).fixedSize(horizontal:false,vertical:true)
                        }
                        Spacer()
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            Spacer(minLength:0)
            if confirm == job.id {
                Text("Delete this job and its payments?").bold().foregroundStyle(Color.rust)
                HStack {
                    Button("Keep") { confirm=nil }
                    Spacer()
                    Button("Delete job") {
                        model.change { $0.jobs.removeAll{$0.id == job.id} }
                        confirm=nil
                        if let current=model.current { reveal(current) }
                    }.buttonStyle(StudioButton(color:Color.rust))
                }
            } else {
                if !model.monthView, let next=job.stage.next {
                    Button { advance(job,next) } label: {
                        HStack { Text("Move to \(next.name)"); Spacer(); Image(systemName:"arrow.down") }
                    }
                }
                Button { Task { await model.copy(job) } } label: {
                    HStack {
                        Text(model.copied == job.id ? "Update copied" : model.copyFailed == job.id ? "Copy failed · Retry" : "Copy status update")
                        Spacer()
                        Image(systemName:"doc.on.doc")
                    }
                }.buttonStyle(StudioButton(color:Color(0xe5c99c),text:Color.ink))
                HStack {
                    Button { edit(Draft(job)) } label: { Label("Edit",systemImage:"pencil") }
                    Spacer()
                    Button { confirm=job.id } label: { Label("Delete",systemImage:"trash") }.foregroundStyle(Color.rust)
                }.buttonStyle(.plain).font(.system(size:13,weight:.semibold)).frame(height:24)
            }
        }.padding(17).frame(width:252,height:512).foregroundStyle(Color.ink).background(Paper())
    }
    func entry(_ label:String,_ amount:Int) -> some View {
        HStack { Text(label); Spacer(); Text(Amount.text(amount)).monospacedDigit() }
    }
    func tick(_ job:Job,_ delta:Int) -> some View {
        let blocked = delta < 0 ? job.used == 0 : job.used >= job.agreed
        return Button {
            var revised=job
            revised.tick(delta)
            model.change { $0.put(revised) }
            if delta > 0 && !reduce {
                ticked = true
                Task { @MainActor in
                    try? await Task.sleep(for:.milliseconds(22))
                    withAnimation(.easeOut(duration:0.26)) { ticked = false }
                }
            }
        } label: {
            if delta < 0 {
                Image(systemName:"minus").frame(width:13)
            } else {
                Path { path in
                    path.move(to:CGPoint(x:0.5,y:7))
                    path.addLine(to:CGPoint(x:5,y:11.5))
                    path.addLine(to:CGPoint(x:13,y:1.5))
                }.trim(from:0,to:ticked ? 0 : 1)
                    .stroke(style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round)).frame(width:14,height:14)
            }
        }
            .disabled(blocked).opacity(blocked ? 0.4 : 1)
            .accessibilityLabel(delta < 0 ? "Undo a revision" : "Use a revision")
    }
    var body: some View {
        VStack(spacing:16) {
            header
            if let draft=model.book.draft {
                Editor(model:model,month:$month,draft:Binding(get:{model.book.draft ?? draft},set:{ value in model.change { $0.draft=value } })) { job in
                    reveal(job)
                    model.monthView=false
                }
            } else {
                HStack(spacing:16) {
                    leftSide.disabled(model.phase != .ready)
                    if let job=model.current { details(job) } else { welcome }
                }
            }
        }.frame(width:680,height:576).padding(16).frame(width:712,height:610)
            .background(StudioWall()).font(.system(size:13)).buttonStyle(StudioButton())
            .overlay(alignment:.top) {
                let failed = !model.saveError.isEmpty
                if failed || !model.alertError.isEmpty {
                    HStack {
                        Text(failed ? model.saveError : model.alertError).foregroundStyle(.white)
                        Button("Retry") { if failed { model.retry() } else { model.refresh() } }
                            .buttonStyle(StudioButton())
                    }.padding(6).background(RoundedRectangle(cornerRadius:6).fill(Color.rust)).padding(.top,10)
                }
            }
            .onAppear {
                model.refresh()
                if let job=model.current { reveal(job) }
                month=(model.book.draft?.due ?? model.current?.due ?? model.today).first
            }
            .onChange(of:model.selected) { _,_ in confirm=nil }
    }
}
