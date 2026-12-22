import SwiftUI
import DockMagicKit

struct Panel:View {
    let c:PopupContext
    @ObservedObject var store = Store.shared
    @State private var selection:UUID?
    @State private var removing = false
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { time in
            let day = Day(time.date)
            let plan = c.isPreview ? Plans.sample(c.previewState,c.previewExample) : store.plan
            let peaks = plan.range(day)
            let active = peaks.first{$0.id == selection} ?? peaks.first
            let ready = c.isPreview ? c.previewState != .loading : store.ready
            VStack(spacing:12) {
                HStack {
                    Text("Summit Countdown").font(.system(size:20,weight:.bold,design:.rounded))
                    Spacer()
                    if ready && plan.editor == nil && !peaks.isEmpty {
                        Button("Add event",systemImage:"plus") { store.plan.editor = Peak(hue:peaks.count%6) }
                            .buttonStyle(.borderedProminent)
                    }
                }.frame(height:30)
                scene(peaks,active,day)
                if !store.error.isEmpty {
                    HStack {
                        Text(store.error)
                        Button("Retry") { if store.ready { store.save() } else { Task { await store.load() } } }
                    }
                }
                if !ready {
                    Spacer()
                    Text(store.error.isEmpty ? "Loading your mountains…":"Your range is unavailable").font(.title3)
                    Spacer()
                } else if let draft = plan.editor {
                    editor(draft,day)
                } else if let peak = active {
                    details(peak,day)
                } else {
                    Spacer()
                    Text("Plan your first climb").font(.system(size:21,weight:.bold,design:.rounded))
                    Text("Choose a date and add a camp for each prep task.")
                    Button("Add event",systemImage:"plus") { store.plan.editor = Peak() }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                    Spacer()
                }
                if ready {
                    Divider()
                    HStack {
                        Toggle("Reminders",isOn:Binding(get:{plan.reminders},set:{store.plan.reminders = $0;store.sync()})).toggleStyle(.switch)
                        Spacer()
                        if !store.warning.isEmpty {
                            Text(store.warning)
                            Button("Retry") { store.sync() }
                        } else {
                            Text(plan.reminders ? "7 days and 1 day before · 9 AM":"Reminders off")
                                .foregroundStyle(cream.opacity(0.8))
                        }
                    }.font(.system(size:12))
                }
            }.padding(16).frame(width:500,height:520).background(ink).foregroundStyle(cream)
        }.tint(Color(0xae4860)).environment(\.locale,Locale(identifier:"en_US"))
        .task { if !c.isPreview { if store.ready { store.sync() } else { await store.load() } } }
    }

    func scene(_ peaks:[Peak],_ active:Peak?,_ day:Day) -> some View {
        ZStack {
            Horizon()
            DMAnimation(c,fps:6) { Clouds(seconds:$0) }
            if peaks.isEmpty {
                HStack(spacing:-42) {
                    ForEach([1,0,2],id:\.self) { i in
                        Mountain(peak:Peak(hue:i),day:day,empty:true).frame(width:184,height:i==0 ? 182:138)
                            .offset(y:i==0 ? 0:22)
                    }
                }
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack(spacing:0) {
                            ForEach(peaks) { p in
                                Button {
                                    selection = p.id
                                    removing = false
                                    withAnimation { proxy.scrollTo(p.id,anchor:.center) }
                                } label:{
                                    VStack(spacing:0) {
                                        Mountain(peak:p,day:day).frame(width:peaks.count==1 ? 258:156,height:142)
                                        VStack(spacing:1) {
                                            Text(p.name).font(.system(size:13,weight:.bold))
                                            Text(p.status(day)).font(.system(size:12,weight:.medium))
                                        }.lineLimit(1).padding(.horizontal,5).frame(maxWidth:.infinity).frame(height:42)
                                            .foregroundStyle(active?.id==p.id ? ink:cream)
                                            .background(active?.id==p.id ? cream:ink.opacity(0.9))
                                    }.frame(width:468/CGFloat(min(3,peaks.count))).contentShape(Rectangle())
                                }.buttonStyle(.plain).id(p.id)
                            }
                        }
                    }.onChange(of:selection) { _,id in if let id { proxy.scrollTo(id,anchor:.center) } }
                }
            }
        }.frame(width:468,height:184).clipShape(RoundedRectangle(cornerRadius:14))
    }
    func editor(_ draft:Peak,_ day:Day) -> some View {
        let editing = store.plan.peaks.contains{$0.id==draft.id}
        return VStack(alignment:.leading,spacing:12) {
            Text(editing ? "Edit event":"New event").font(.headline)
            TextField("Event name",text:Binding(get:{draft.name},set:{store.plan.editor?.name = String($0.prefix(60))}))
                .textFieldStyle(.roundedBorder)
            HStack {
                DatePicker("Event date",selection:Binding(get:{draft.end.at(12)},set:{store.plan.editor?.end = Day($0)}),in:min(day,draft.end).at(0)...,displayedComponents:.date)
                Spacer()
                ForEach(0..<6,id:\.self) { i in
                    Button { store.plan.editor?.hue = i } label:{
                        Circle().fill(Color(shades[i])).frame(width:26,height:26)
                            .overlay { if draft.hue==i { Image(systemName:"checkmark").bold().foregroundStyle(.white) } }
                    }.buttonStyle(.plain).accessibilityLabel(names[i]).help(names[i])
                }
            }
            HStack {
                if editing {
                    Button(removing ? "Confirm delete":"Delete") {
                        if removing {
                            store.plan.peaks.removeAll{$0.id==draft.id}
                            store.plan.editor = nil
                            selection = nil
                            removing = false
                            store.sync()
                        } else { removing = true }
                    }
                }
                Spacer()
                Button("Cancel") { store.plan.editor = nil; removing = false }
                Button(editing ? "Save":"Add event") {
                    var p = draft
                    p.name = clean(p.name)
                    if let i = store.plan.peaks.firstIndex(where:{$0.id==p.id}) {
                        store.plan.peaks[i] = p
                    } else { p.start = day; store.plan.peaks.append(p) }
                    store.plan.editor = nil
                    selection = p.id
                    removing = false
                    store.sync()
                }.buttonStyle(.borderedProminent).disabled(clean(draft.name).isEmpty || (!editing && draft.end < day))
            }
        }.frame(maxHeight:.infinity)
    }
    func details(_ p:Peak,_ day:Day) -> some View {
        func change(_ action:(inout Peak)->Void) {
            if let i = store.plan.peaks.firstIndex(where:{$0.id==p.id}) { action(&store.plan.peaks[i]) }
        }
        return VStack(spacing:8) {
            HStack {
                Text(p.name).font(.headline).lineLimit(1).help(p.name)
                Text(p.end.label).fixedSize()
                Spacer()
                Button("Edit") { store.plan.editor = p }
            }
            HStack {
                Label("Prep camps",systemImage:"tent.fill").bold()
                Spacer()
                Text("\(p.camps.filter{$0.done}.count) of \(p.camps.count) ready")
            }.foregroundStyle(Color(0xffc099))
            if p.camps.isEmpty {
                Text("Add a task below to pitch a tent on the trail.").frame(maxHeight:.infinity)
            } else {
                ScrollView {
                    VStack(spacing:4) {
                        ForEach(p.camps) { camp in
                            HStack {
                                Button {
                                    change { if let i = $0.camps.firstIndex(where:{$0.id==camp.id}) { $0.camps[i].done.toggle() } }
                                } label:{
                                    Label(camp.text,systemImage:camp.done ? "checkmark.circle.fill":"circle")
                                        .strikethrough(camp.done).opacity(camp.done ? 0.72:1)
                                        .frame(maxWidth:.infinity,minHeight:22,alignment:.leading).contentShape(Rectangle())
                                }
                                Button { change { $0.camps.removeAll{$0.id==camp.id} } } label:{
                                    Image(systemName:"xmark").frame(width:24,height:22)
                                }.accessibilityLabel("Remove task")
                            }.buttonStyle(.plain)
                        }
                    }.padding(.trailing,10)
                }
            }
            if p.camps.count<8 {
                HStack {
                    TextField("Packing or prep task",text:Binding(get:{p.draft},set:{s in change{$0.draft = String(s.prefix(90))}}))
                        .textFieldStyle(.roundedBorder).onSubmit { change{$0.addCamp()} }
                    Button("Add camp") { change{$0.addCamp()} }.disabled(clean(p.draft).isEmpty)
                }
            } else { Text("All 8 camps placed") }
        }
    }
}
