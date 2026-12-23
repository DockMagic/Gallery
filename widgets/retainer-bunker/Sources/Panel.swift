import SwiftUI
import DockMagicKit

struct Plate:ButtonStyle {
    var active = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold))
            .padding(.horizontal,11).frame(minHeight:30)
            .foregroundStyle(active ? iron:cream)
            .background {
                RoundedRectangle(cornerRadius:7).fill(LinearGradient(colors:active ? [cream,brass]:[teal,iron],startPoint:.top,endPoint:.bottom))
                    .shadow(color:.black.opacity(0.45),radius:1,y:2)
                    .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(active ? brass:mint.opacity(0.48)))
            }.brightness(configuration.isPressed ? -0.18:0)
    }
}
extension View {
    func insetMetal()->some View {
        padding(9).background(iron.opacity(0.88),in:RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(teal))
    }
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var e:Engine
    @State var selected:UUID?
    @State var archive:UUID?
    @State var confirm = false
    @State var error = ""
    @State var copied = ""
    @State var picking = false
    init(c:PopupContext){self.c = c; e = model(c.isPreview,c.previewState,c.previewExample)}
    var client:Client? {
        let target = e.book.draft?.client ?? selected
        return e.book.clients.first{$0.id==target} ?? e.book.clients.first
    }
    var draft:Draft {e.book.draft ?? Draft()}
    func mutate(_ edit:(inout Book)->Void) {
        var b = e.book
        edit(&b)
        e.change(b)
        copied = ""
    }
    func changeClient(_ edit:(inout Client)->Void) {
        guard let i = e.book.clients.firstIndex(where:{$0.id==client?.id}) else {return}
        mutate {edit(&$0.clients[i])}
    }
    func open(_ d:Draft?) {
        error = ""; picking = false; confirm = false
        mutate {$0.draft = d}
    }
    func field<T>(_ key:WritableKeyPath<Draft,T>)->Binding<T> {
        Binding(get:{draft[keyPath:key]},set:{v in mutate {$0.draft?[keyPath:key] = v}})
    }
    var body:some View {
        VStack(spacing:9) {
            HStack {
                Text("Retainer Bunker").font(.system(size:23,weight:.bold,design:.serif)).foregroundStyle(brass)
                Spacer()
                if e.status.isEmpty && e.book.draft==nil && client != nil {
                    Button("Add client"){open(Draft())}
                }
            }
            if e.unsaved {
                HStack {Text("Changes aren’t saved. Keep this app open.").foregroundStyle(ember)
                    Button("Retry"){e.change(e.book)}}
            }
            if e.book.draft != nil {editor}
            else if let a = client {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack {
                        ForEach(e.book.clients){item in
                            Button {
                                selected = item.id; archive = nil; copied = ""
                            } label:{
                                HStack {
                                    CoalScene(p:item.live(e.now),running:item.run != nil,change:e.motion(for:item)).frame(width:38,height:23)
                                    Text(item.name+(item.run == nil ? "":" • Running")).lineLimit(1).frame(maxWidth:170)
                                }
                            }.buttonStyle(Plate(active:item.id==a.id))
                        }
                    }.padding(.vertical,2)
                }.fixedSize(horizontal:false,vertical:true)
                dashboard(a)
            } else {empty}
        }
        .padding(18).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        .foregroundStyle(cream).font(.system(size:14)).buttonStyle(Plate())
        .textFieldStyle(.plain).tint(brass).environment(\.locale,english).preferredColorScheme(.dark)
        .background {
            LinearGradient(colors:[teal.opacity(0.55),iron,.black],startPoint:.topLeading,endPoint:.bottomTrailing).background(iron)
                .overlay(RoundedRectangle(cornerRadius:15).inset(by:5).stroke(brass.opacity(0.55)))
        }.task {if !c.isPreview {await e.load(); if selected==nil {selected = e.book.tight(e.now)?.id}}}
    }
    var empty:some View {
        VStack(spacing:16) {
            Spacer()
            CoalScene(p:nil).frame(width:345,height:196)
            Text(e.status.isEmpty ? "Your first retainer" : e.status=="Loading" ? "Opening your ledger" : "Couldn’t read your ledger")
                .font(.system(size:22,weight:.bold,design:.serif))
            Text(e.status.isEmpty ? "Set a monthly allowance, then log your work.\nEach client gets a coal bunker." : e.status=="Loading" ? "Reading saved clients on this Mac." : "Your saved data is untouched. Try opening it again.")
                .multilineTextAlignment(.center).foregroundStyle(mint)
            if e.status.isEmpty {Button("Add your first client"){open(Draft())}.buttonStyle(Plate(active:true))}
            else if e.status != "Loading" {Button("Try again"){Task {await e.load()}}}
            Spacer()
        }.frame(maxWidth:.infinity)
    }
    func dashboard(_ a:Client)->some View {
        let p = a.history.first{$0.id==archive} ?? a.live(e.now)
        let live = p.id == a.current.id
        return VStack(spacing:8) {
            HStack(spacing:6) {
                Button(live ? "Edit client":"Current period"){
                    if live {
                        let t = p.terms
                        open(Draft(client:a.id,name:a.name,base:number(t.base),day:String(t.day),rate:number(t.rate),cap:number(t.cap)))
                    } else {archive = nil;copied = ""}
                }
                Spacer(minLength:0)
                if a.history.isEmpty {
                    Text(p.dates).font(.system(size:13,weight:.semibold)).foregroundStyle(brass)
                } else {
                    Menu {
                        Button("Current period"){archive = nil; copied = ""}
                        ForEach(a.history.reversed()){old in
                            Button(old.dates){archive = old.id;copied = ""}
                        }
                    } label:{
                        Label(p.dates,systemImage:"archivebox").font(.system(size:12,weight:.semibold)).foregroundStyle(brass)
                    }.menuStyle(.borderlessButton).help("Current period and archives")
                }
                Spacer(minLength:0)
                Button(copied.isEmpty ? "Copy summary":copied) {
                    Task {
                        do {try await DM.copy(p.summary(a.name));copied = "Copied"}
                        catch {copied = "Retry copy"}
                    }
                }
            }
            ScrollView {
                VStack(alignment:.leading,spacing:8) {
                    HStack(spacing:16) {
                        CoalScene(p:p,running:live && a.run != nil,change:e.motion(for:a),
                                  previewHeat:c.isPreview && c.previewExample=="Firebox" ? 1:0)
                            .frame(width:198,height:115)
                        VStack(alignment:.leading,spacing:3) {
                            Text(a.name).font(.system(size:14,weight:.bold)).foregroundStyle(brass)
                            Text(p.balance).font(.system(size:28,weight:.bold,design:.rounded)).foregroundStyle(p.left<0 ? ember:cream).minimumScaleFactor(0.65).lineLimit(1)
                            Text("\(hours(p.used)) of \(hours(p.allowance)) used")
                            Text("\(hours(p.terms.base)) + \(hours(p.carry)) carried in").font(.system(size:12)).foregroundStyle(mint)
                            Text(live ? p.pace(e.now) : "Archived").fontWeight(.bold).foregroundStyle(brass)
                            Text("\(number(p.used/p.allowance*100))% used · \(number(p.elapsed(e.now)*100))% elapsed").font(.system(size:12))
                        }
                    }
                    if p.left<0 {Text("Overage   "+p.charge).foregroundStyle(ember).fontWeight(.bold)}
                    else {Text("\(hours(p.rollover)) eligible to roll over   •   \(money(p.terms.rate))/h overage").foregroundStyle(mint)}
                    Divider().overlay(copper)
                    if live {
                        TextField("Timer note",text:Binding(get:{a.run?.note ?? a.timerNote ?? ""},set:{v in
                            changeClient {if $0.run != nil {$0.run?.note = v} else {$0.timerNote = v}}
                        })).insetMetal()
                    }
                    HStack {
                        if live {
                            Button(a.run == nil ? "Start timer":"Stop timer"){
                                let stopping = a.run != nil
                                e.update()
                                changeClient { x in
                                    if stopping {
                                        guard x.run != nil else {return}
                                        let before = x.current
                                        x.advance(e.now,stop:true)
                                        e.record(x.id,before:before,after:x.current,flare:true)
                                    }
                                    else if e.now>=x.current.start {
                                        x.run = Run(start:e.now,checkpoint:e.now,note:x.timerNote ?? "")
                                        x.timerNote = nil
                                    }
                                }
                            }.buttonStyle(Plate(active:true))
                            if let r = a.run {
                                Group {
                                    if c.isPreview {Text("0:42:00")}
                                    else {Text(r.start,style:.timer)}
                                }.monospacedDigit().foregroundStyle(brass)
                            }
                        }
                        Spacer()
                        Button("Log hours"){open(Draft(client:a.id,period:p.id,date:min(Date(),p.end.addingTimeInterval(-1))))}
                    }
                    let logs = live ? a.current.logs:p.logs
                    Text("Work log  ·  \(logs.count)").font(.system(size:16,weight:.bold,design:.serif)).foregroundStyle(brass)
                    if logs.isEmpty {Text("No saved work in this period.").foregroundStyle(mint)}
                    ForEach(logs.sorted{$0.date>$1.date}) {w in
                        HStack {
                            VStack(alignment:.leading) {
                                Text(w.note.isEmpty ? "Work session":w.note)
                                Text(stamp(w.date)).foregroundStyle(mint).font(.system(size:12))
                            }
                            Spacer()
                            Text(hours(w.amount)).fontWeight(.bold)
                            Button("Edit"){open(Draft(client:a.id,period:p.id,entry:w.id,amount:w.amount<0.005 ? "":number(w.amount),note:w.note,date:w.date))}
                        }.insetMetal()
                    }
                }.padding(.bottom,5).frame(maxWidth:.infinity,alignment:.leading)
            }.id(p.id)
        }
    }
    func input(_ label:String,_ key:WritableKeyPath<Draft,String>,_ hint:String)->some View {
        VStack(alignment:.leading,spacing:5) {
            Text(label).foregroundStyle(brass).fontWeight(.medium)
            TextField(hint,text:field(key)).insetMetal()
        }
    }
    var target:Period? {
        guard let a = client else {return nil}
        return (a.history+[a.current]).first{$0.id==draft.period}
    }
    var editor:some View {
        let log = draft.period != nil
        let editing = log ? draft.entry != nil:draft.client != nil
        return VStack(spacing:12) {
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    HStack {
                        CoalScene(p:target ?? (editing ? client?.current:nil)).frame(width:124,height:70)
                        Text(log ? (editing ? "Edit work":"Log hours") : (editing ? "Edit client":"New client")).font(.system(size:22,weight:.bold,design:.serif))
                    }
                    if let p = target {
                        Text((client?.name ?? "")+"  ·  "+p.dates).foregroundStyle(mint)
                        input("Hours",\.amount,"Decimal hours, such as 1.5")
                        if let prior = p.logs.first(where:{$0.id==draft.entry}),prior.amount<0.005 {
                            Text("Leave blank to keep the recorded duration under 0.01h.").foregroundStyle(mint)
                        }
                        input("Work note",\.note,"What did you work on?")
                        Button("Work date   ·   "+stamp(draft.date)){picking.toggle()}
                        if picking {
                            DatePicker("Work date",selection:field(\.date),in:p.start...max(p.start,min(Date(),p.end.addingTimeInterval(-1))),displayedComponents:.date)
                                .datePickerStyle(.graphical).labelsHidden().insetMetal()
                        }
                    } else {
                        input("Client name",\.name,"Client or project")
                        HStack {input("Monthly hours",\.base,"Hours");input("Billing start day",\.day,"1 to 31")}
                        HStack {input("Overage per hour (USD)",\.rate,"0.00");input("Rollover limit (hours)",\.cap,"0")}
                        Text("Short months use their last day. Changes apply to this period. A new billing day keeps existing work and archived dates intact.").foregroundStyle(mint)
                        Text("Use a decimal point and up to two decimal places.").font(.system(size:12))
                    }
                }.padding(2)
            }
            if !error.isEmpty {Text(error).foregroundStyle(ember)}
            if confirm {
                Text(log ? "Delete this work entry and recalculate balances?" : "Delete this client, all work, timers and archives?").foregroundStyle(ember)
                HStack {Button("Keep"){confirm = false};Button("Delete permanently"){commit(true)}}
            } else {
                HStack {
                    if editing {Button("Delete"){confirm = true}.foregroundStyle(ember)}
                    Spacer()
                    Button("Cancel"){open(nil)}
                    Button("Save"){commit(false)}.buttonStyle(Plate(active:true))
                }
            }
        }
    }
    func commit(_ deleting:Bool) {
        e.update()
        let d = draft
        var updated = e.book
        let index = updated.clients.firstIndex{$0.id==d.client}
        if d.client != nil && index == nil {error = "Client unavailable. Cancel and reopen.";return}
        if let pid = d.period {
            guard var p = target else {error = "Reopen the work log.";return}
            let original = p.logs.first{$0.id==d.entry}
            p.logs.removeAll{$0.id==d.entry}
            if !deleting {
                let amount = original.flatMap{number($0.amount)==d.amount || ($0.amount<0.005 && d.amount.isEmpty) ? $0.amount:nil} ?? parse(d.amount,max:100000)
                guard let amount,amount>0 else {error = "Enter positive hours up to 100000 with at most two decimals.";return}
                let date = calendar.startOfDay(for:d.date)
                guard date>=p.start,date<p.end,date<=e.now else {error = "Choose a date in this period through today.";return}
                p.logs.append(Work(id:d.entry ?? UUID(),date:date,amount:amount,note:d.note))
            }
            selected = d.client
            archive = client?.current.id == pid ? nil : pid
            if let index {
                var a = updated.clients[index]
                let before = a.history.first{$0.id==pid} ?? a.live(e.now)
                if let i = a.history.firstIndex(where:{$0.id==pid}) {a.history[i] = p}
                else {a.current = p}
                a.recalculate()
                let after = a.history.first{$0.id==pid} ?? a.live(e.now)
                if original?.amount != after.logs.first(where:{$0.id==d.entry})?.amount || d.entry == nil {
                    e.record(a.id,before:before,after:after,flare:!deleting)
                }
                updated.clients[index] = a
            }
        } else if deleting {
            updated.clients.removeAll{$0.id==d.client}
            selected = nil;archive = nil
        } else {
            let name = d.name.trimmingCharacters(in:.whitespacesAndNewlines)
            guard !name.isEmpty, !e.book.clients.contains(where:{$0.id != d.client && $0.name.lowercased()==name.lowercased()}) else {error = "Enter a unique client name.";return}
            guard let terms = d.terms else {error = "Use positive monthly hours, day 1–31, hours up to 100000 and a rate from 0 to 1000000.";return}
            if let id = d.client {
                if client?.run != nil && terms.day != client?.current.terms.day {error = "Stop the timer before changing the billing day.";return}
                if let index {updated.clients[index].name = name; updated.clients[index].apply(terms,now:e.now)}
                selected = id
            } else {
                let a = Client(name,terms,e.now)
                updated.clients.append(a)
                selected = a.id
            }
            archive = nil
        }
        updated.draft = nil
        e.change(updated)
        error = ""; copied = ""; picking = false; confirm = false
    }
}
