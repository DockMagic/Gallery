import DockMagicKit
import SwiftUI
import Combine

struct Ticket:Shape {
    func path(in r:CGRect) -> Path {
        var p = Path()
        let cut = min(14,r.width*0.105,r.height*0.28)
        p.addLines([CGPoint(x:cut,y:0),CGPoint(x:r.width-cut,y:0),CGPoint(x:r.width,y:cut),CGPoint(x:r.width,y:r.height),CGPoint(x:0,y:r.height),CGPoint(x:0,y:cut)])
        p.closeSubpath()
        return p
    }
}
struct Shop:View {
    let c:PopupContext
    @ObservedObject var model = Bench.shared
    @State private var today = day(Date())
    @State private var shelf = false
    @State private var memoryID:UUID?
    @State private var confirm = false
    @State private var message = ""
    var memory:Bool { shelf || c.previewExample == "Memory shelf" }
    @State private var sample = Rack.example(day(Date()))
    var rack:Rack { c.isPreview ? (c.previewState == .empty ? Rack() : sample) : model.rack }
    var draft:Draft { rack.draft ?? Draft() }
    var list:[Pair] { rack.pairs.filter{$0.retired == memory} }
    var selected:Pair? { memory ? list.first{$0.id == memoryID} ?? list.first : rack.selected }
    var adding:Bool { !memory && (draft.adding == true || list.isEmpty) }
    var unit:Units { rack.unit }
    func change(_ edit:(inout Rack,inout Draft)->Void) {
        var r = rack, d = draft
        edit(&r,&d)
        r.draft = d
        model.save(r)
        message = ""
        confirm = false
    }
    func field(_ path:WritableKeyPath<Draft,String>) -> Binding<String> {
        Binding(get:{draft[keyPath:path]},set:{ value in change { _,d in d[keyPath:path] = value } })
    }
    func date(_ path:WritableKeyPath<Draft,Int?>) -> Binding<Date> {
        Binding(get:{dateOf(draft[keyPath:path] ?? today)},set:{ value in change { _,d in d[keyPath:path] = day(value) } })
    }
    func action(_ title:String, primary:Bool = false, perform:@escaping ()->Void) -> some View {
        Button(action:perform) {
            Text(title).font(.system(size:13,weight:.bold)).padding(.horizontal,12).frame(height:31)
                .foregroundStyle(primary ? Color.white : ink)
                .background(primary ? teal : brass,in:RoundedRectangle(cornerRadius:6))
        }.buttonStyle(.plain)
    }
    func choose(_ p:Pair) {
        if memory { memoryID = p.id }
        else { change { r,d in r.current = p.id; d.adding = false } }
    }
    func toggle(_ p:Pair) {
        change { r,d in
            guard let i = r.pairs.firstIndex(where:{$0.id == p.id}) else { return }
            r.pairs[i].retired.toggle()
            r.current = p.retired ? p.id : r.active.first?.id
            d.adding = false
        }
        shelf = false
    }
    func switchUnit() {
        let next:Units = unit == .km ? .mi : .km
        if [draft.distance,draft.target].contains(where:{ !$0.isEmpty }) {
            shelf = false
            let hasTarget = !draft.target.isEmpty
            change { _,d in d.adding = hasTarget }
            message = "Finish or clear the distance fields before switching units."
            return
        }
        change { r,_ in r.unit = next }
    }
    var body:some View {
        VStack(spacing:10) {
            HStack {
                Text("Shoe Miles").font(.system(size:26,weight:.bold,design:.serif)).foregroundStyle(paper)
                Spacer()
                if c.isPreview ? (c.previewState != .loading && c.previewState != .failed) : model.ready {
                    action(unit == .km ? "Use miles" : "Use km") { switchUnit() }
                }
            }
            if c.isPreview ? c.previewState == .failed : model.failed {
                Spacer()
                Text("Couldn’t read your rack. Saved data is untouched.")
                action("Try again") { Task { await model.load() } }
                Spacer()
            } else if c.isPreview ? c.previewState == .loading : !model.ready {
                Spacer()
                Sole(wear:0).frame(width:112)
                Text("Opening the rack…")
                Spacer()
            } else {
                HStack(spacing:16) {
                    ForEach([false,true],id:\.self) { flag in
                        Button {
                            shelf = flag
                            confirm = false
                            message = ""
                        } label:{
                            Text(flag ? "Memory shelf" : "Shoe rack").bold().frame(height:28)
                                .foregroundStyle(flag == memory ? brass : paper)
                                .overlay(alignment:.bottom) { if flag == memory { Capsule().fill(brass).frame(height:2) } }
                        }.buttonStyle(.plain)
                    }
                    Spacer()
                    if !memory && !adding { action("+ Add pair") { change { _,d in d.adding = true } } }
                }.frame(height:32)
                tags
                if !c.isPreview && model.unsaved {
                    HStack { Text("Changes aren’t saved").bold(); action("Retry"){ model.save(rack) } }
                }
                if !message.isEmpty { Text(message).bold().foregroundStyle(paper) }
                ScrollView {
                    VStack(alignment:.leading,spacing:10) {
                        if adding { form }
                        else if let p = selected { detail(p) }
                        else { Text("Retire a pair from your shoe rack to keep its story here.").font(.headline) }

                    }.frame(maxWidth:.infinity,alignment:.leading).padding(15)
                }.foregroundStyle(ink).background(paper,in:RoundedRectangle(cornerRadius:7)).environment(\.colorScheme,.light)
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(paper).background(Wood())
        .environment(\.locale,Locale(identifier:"en_US"))
        .task { if !c.isPreview { await model.load() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in today = day(Date()) }
        .onAppear { today = day(Date()) }
    }
    var tags:some View {
        VStack(spacing:0) {
            if list.isEmpty {
                HStack(spacing:16) {
                    Sole(wear:memory ? 1 : 0).frame(width:118)
                    Text(memory ? "No retired pairs" : "Your first pair").font(.system(size:21,weight:.bold,design:.serif))
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollViewReader { reader in
                    ScrollView(.horizontal,showsIndicators:true) {
                        HStack(spacing:12) {
                            ForEach(list) { p in
                                let chosen = p.id == selected?.id && !adding
                                Button { choose(p) } label:{
                                    VStack(spacing:4) {
                                        Color.clear.frame(height:10)
                                        Sole(wear:p.wear).frame(width:96)
                                        Text(p.name).lineLimit(1).font(.system(size:15,weight:.bold,design:.serif))
                                        Rolling(km:p.total,unit:unit).bold().monospacedDigit().lineLimit(1).minimumScaleFactor(0.75)
                                    }.foregroundStyle(ink).padding(7).frame(width:124,height:118)
                                    .background(chosen ? paper : Color(red:0.85,green:0.66,blue:0.43),in:Ticket())
                                    .overlay(alignment:.bottom){ Rectangle().fill(chosen ? teal : rust).frame(height:5) }
                                    .overlay(alignment:.top){ if chosen { Image(systemName:"checkmark.circle.fill").foregroundStyle(teal).offset(x:38,y:7) } }
                                    .shadow(color:.black.opacity(0.45),radius:3,y:3)
                                    .modifier(Hanging(amount:p.total,radius:6,length:22))
                                }.buttonStyle(.plain).id(p.id)
                            }
                        }.padding(.horizontal,5).padding(.vertical,4)
                    }.onAppear { if let id = selected?.id { reader.scrollTo(id) } }
                    .onChange(of:selected?.id) { _,id in if let id { reader.scrollTo(id) } }
                }
            }
            Rectangle().fill(LinearGradient(colors:[brass,Color.brown,ink],startPoint:.top,endPoint:.bottom)).frame(height:10)
        }.frame(height:161).background(.black.opacity(0.19),in:RoundedRectangle(cornerRadius:6))
    }
    var form:some View {
        Group {
            HStack {
                Text("New pair").font(.title2.bold())
                Spacer()
                if !list.isEmpty { action("Cancel"){ change { _,d in d.adding = false; d.name = ""; d.target = ""; d.start = nil } } }
            }
            HStack { Text("Nickname"); TextField("Morning walkers",text:field(\.name)).ruled() }
            HStack { Text("Start date"); LedgerDate(title:"Start date",selection:date(\.start),today:today) }
            HStack { Text("Retire at"); TextField(unit.number(600),text:field(\.target)).ruled(); Text(unit.rawValue) }
            action("Hang on rack",primary:true) {
                guard let target = draft.target.isEmpty ? 600 : unit.parse(draft.target) else { message = "Enter a positive distance up to 100,000 km or its equivalent."; return }
                var next = rack
                guard next.add(draft.name,start:draft.start ?? today,limit:target,today:today) else { message = "Use a nickname of 1–80 characters and a start date through today."; return }
                change { r,d in r = next; d.name = ""; d.start = nil; d.target = ""; d.adding = false }
            }
        }
    }
    func detail(_ p:Pair) -> some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text(p.name).font(.system(size:20,weight:.bold,design:.serif)).textSelection(.enabled)
                Spacer()
                if !confirm { action(memory ? "Restore" : "Retire") { if memory { toggle(p) } else { confirm = true } } }
            }
            Text("Started " + dateOf(p.start).formatted(.dateTime.locale(Locale(identifier:"en_US")).month().day().year()))
            Text(unit.label(p.total)+" of "+unit.label(p.limit)).font(.headline).monospacedDigit()
            if !memory {
                Text(p.estimate(today)).bold().foregroundStyle(p.wear >= 1 ? rust : teal)
                Text("Last 4 weeks · "+unit.label(p.weekly(today))+" per week")
                if confirm {
                    HStack {
                        action("Move to memory shelf",primary:true){ toggle(p) }
                        action("Cancel"){ confirm = false }
                    }
                } else {
                    HStack {
                        TextField("Distance",text:field(\.distance)).ruled().frame(width:90)
                        Text(unit.rawValue)
                        LedgerDate(title:"Run date",selection:date(\.runDay),today:today)
                        Spacer()
                        action("Log run",primary:true) {
                            today = day(Date())
                            var pair = p
                            guard let km = unit.parse(draft.distance),pair.log(km,on:draft.runDay ?? today,today:today) else {
                                message = "Use a positive distance up to 100,000 km and a date since the pair started. Total limit is 1 million km."
                                return
                            }
                            change { r,d in
                                if let i = r.pairs.firstIndex(where:{$0.id == p.id}) { r.pairs[i] = pair }
                                d.distance = ""; d.runDay = nil
                            }
                        }
                    }
                }
            }
            VStack(alignment:.leading,spacing:4) {
                Text("Recent runs").font(.system(size:15,weight:.bold,design:.serif)).foregroundStyle(rust)
                if p.recent.isEmpty { Text("No runs logged yet.") }
                ForEach(Array(p.recent.enumerated()),id:\.offset) { _,entry in
                    HStack {
                        Text(dateOf(entry.date).formatted(.dateTime.locale(Locale(identifier:"en_US")).month().day().year()))
                        if entry.daily { Text("Daily total").foregroundStyle(rust) }
                        Spacer()
                        Text(unit.label(entry.km)).bold().monospacedDigit()
                    }.padding(.bottom,2).overlay(alignment:.bottom){ Rectangle().fill(rust.opacity(0.24)).frame(height:1) }
                }
            }.padding(.top,4)
        }
    }
}
