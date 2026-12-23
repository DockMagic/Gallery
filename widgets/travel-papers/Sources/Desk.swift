import SwiftUI
import DockMagicKit

struct Seal:View {
    let pass:Bool
    let animate:Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var down=false
    @State private var printed=false
    @State private var finished=false
    var body:some View {
        let moving=animate && pass && !reduced && !finished
        Text(pass ? "PASS":"RENEW").tracking(1.2).font(.system(size:12,weight:.black,design:.monospaced))
            .padding(.horizontal,6).padding(.vertical,3)
            .overlay(RoundedRectangle(cornerRadius:3).stroke(lineWidth:1.6))
            .foregroundStyle(pass ? Color(red:0.02,green:0.39,blue:0.24):wine)
            .modifier(DryInk()).rotationEffect(.degrees(-6))
            .opacity(!moving || printed ? 1:0)
            .overlay {
                if moving {
                    VStack(spacing:-2){
                        Capsule().fill(.linearGradient(colors:[wine,.orange,wine],startPoint:.leading,endPoint:.trailing)).frame(width:22,height:20)
                        Rectangle().fill(.linearGradient(colors:[ink,gold,ink],startPoint:.leading,endPoint:.trailing)).frame(width:12,height:10)
                        RoundedRectangle(cornerRadius:3).fill(.linearGradient(colors:[gold,ink],startPoint:.top,endPoint:.bottom)).frame(width:55,height:10)
                        RoundedRectangle(cornerRadius:2).fill(ink).frame(width:51,height:12)
                    }.rotationEffect(.degrees(-6)).offset(y:down ? -15:-42)
                    .opacity(printed && !down ? 0:1)
                }
            }
            .task {
                guard moving else {return}
                do {
                    try await Task.sleep(for:.milliseconds(75))
                    withAnimation(.easeIn(duration:0.18)){down=true}
                    try await Task.sleep(for:.milliseconds(180))
                    printed=true
                    withAnimation(.easeOut(duration:0.21)){down=false}
                    try await Task.sleep(for:.milliseconds(220))
                } catch {}
                finished=true
            }
    }
}
struct Illustration:View {
    var body:some View {
        Pocket().frame(width:150,height:99)
            .overlay {VStack(spacing:3){Emblem().frame(width:28);Pressed(label:"Travel Papers")}.padding(.top,28)}
            .rotationEffect(.degrees(-6)).padding(10)
    }
}
struct Desk:View {
    let c:PopupContext
    @ObservedObject var w=Wallet.shared
    @State var removing=false
    @State var fresh=Set<Verdict>()
    func finish(deleting:Bool=false) {
        let before=w.book.passes
        if deleting {
            let id=w.book.draft?.id
            w.book.items.removeAll{$0.id==id}
            w.book.draft=nil
        } else {w.book.commit()}
        fresh=w.book.passes.subtracting(before)
        removing=false
        w.save(true)
    }
    var book:Book {
        if !c.isPreview {return w.book}
        if c.previewState == .empty {return Book()}
        var b=Book.sample
        if c.previewExample=="New trip" {b.draft=Paper(rule:0)}
        return b
    }
    var today:String {c.isPreview ? "2027-01-12":w.today}
    func edit(_ p:Paper?) {
        removing=false
        fresh=[]
        w.book.draft=p
        w.save()
    }
    var body:some View {
        VStack(spacing:12) {
            HStack {
                Emblem().frame(width:32)
                Text("Travel Papers").font(.system(size:24,weight:.bold,design:.serif)).shadow(color:.black,radius:0.5,y:1)
                Spacer()
                Image(systemName:"airplane").font(.title2)
            }.foregroundStyle(gold).padding(16).background(Leather())
            if c.isPreview ? c.previewState == .failed : w.failed {
                Spacer()
                Illustration()
                Text("Couldn’t read your wallet. Saved data is untouched.")
                Button("Try again"){Task {await w.load()}}
                Spacer()
            } else if c.isPreview ? c.previewState == .loading : !w.ready {
                Spacer()
                Illustration()
                Label("Opening wallet",systemImage:"clock")
                Spacer()
            } else {
                if !w.warning.isEmpty {
                    HStack {Text(w.warning);Button("Retry"){w.save(true)}}
                }
                if let p=book.draft {editor(p)}
                else {overview}
            }
            Text("Entry rules vary. Always check official government sources for your destination and transit stops.")
                .font(.system(size:12)).foregroundStyle(cream).fixedSize(horizontal:false,vertical:true)
        }.padding(14).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Color(red:0.125,green:0.084,blue:0.077))
        .foregroundStyle(cream).environment(\.colorScheme,.dark).environment(\.locale,Locale(identifier:"en_US"))
        .task {if !c.isPreview {await w.load();if w.today != Dates.iso(Date()){w.tick()}}}
    }
    var overview:some View {
        VStack(spacing:10){
            HStack {
                Button {edit(Paper())} label:{Label("Add document",systemImage:"plus")}
                Button {edit(Paper(rule:0))} label:{Label("Add trip",systemImage:"airplane")}
                Spacer()
                Toggle("Alerts",isOn:Binding(get:{book.alerts==true},set:{w.book.alerts=$0;w.save(true)})).toggleStyle(.switch).controlSize(.small)
            }
            ScrollView {
                VStack(alignment:.leading,spacing:10){
                    if w.alertError {
                        HStack {Text("Alert update failed. Check notification access.");Button("Retry"){w.save(true)}}
                    }
                    if book.items.isEmpty {
                        VStack(spacing:12){
                            Illustration()
                            Text("Your wallet is empty").font(.title3.bold())
                            Text("Add a document and its holder, then a trip to check everyone’s dates.").multilineTextAlignment(.center)
                        }.padding(22).frame(maxWidth:.infinity)
                    }
                    if !book.trips.isEmpty {heading("Trips")}
                    ForEach(book.trips){t in
                        tripCard(t)
                    }
                    if !book.docs.isEmpty {heading("Documents")}
                    ForEach(book.docs){p in
                        documentCard(p)
                    }
                    Text("Reminders start nine months before expiry. Alerts are optional and queue within 30 days while the widget runs. Works offline.").font(.caption)
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,2)
            }
        }
    }
    func heading(_ s:String)->some View {Text(s.uppercased()).tracking(2).font(.caption.bold()).foregroundStyle(gold)}
    func field(_ key:WritableKeyPath<Paper,String>)->Binding<String>{
        Binding(get:{book.draft?[keyPath:key] ?? ""},set:{w.book.draft?[keyPath:key]=$0;w.save()})
    }
    func editor(_ p:Paper)->some View {
        GeometryReader { geo in
          ScrollView {
            VStack(alignment:.leading,spacing:14){
                heading(p.trip ? "Trip":"Document")
                Text(p.trip ? "Trip name":"Document name · Never enter a number")
                TextField(p.trip ? "Destination":"Document type",text:field(\.name))
                if !p.trip {
                    Text("Holder · Use the same name across documents")
                    TextField("Name or nickname",text:field(\.holder))
                }
                dateField(p)
                if Dates.parse(p.date)==nil {
                    HStack {
                        Text("Choose a date or")
                        Button("Use today"){w.book.draft?.date=today;w.save()}
                    }
                }
                if p.trip {
                    Text("Validity rule you checked")
                    Picker("Rule",selection:Binding(get:{p.rule ?? 0},set:{w.book.draft?.rule=$0;w.save()})){
                        Text("Until return").tag(0)
                        Text("+3 months").tag(3)
                        Text("+6 months").tag(6)
                    }.labelsHidden().pickerStyle(.segmented)
                }
                HStack {
                    Button("Cancel"){edit(nil)}
                    if book.items.contains(where:{$0.id==p.id}) {
                        Button(removing ? "Confirm delete":"Delete"){
                            if removing {finish(deleting:true)}
                            else {removing=true}
                        }
                    }
                    Spacer()
                    Button("Save"){finish()}.disabled(!p.valid).keyboardShortcut(.defaultAction)
                }
            }.padding(20).background(Leather()).padding(2).frame(minHeight:geo.size.height)
          }
        }
    }

    func traveller(_ holder:String, trip t:Paper)->some View {
        let papers=book.docs.filter{$0.holder==holder}
        return HStack {
            VStack(alignment:.leading){
                Text(holder).bold()
                ForEach(papers){p in
                    Text(p.name+" · "+Dates.label(p.date)+(p.passes(t) ? "":" · Renew")).font(.caption)
                }
            }
            Spacer()
            let result=Verdict(trip:t.id,holder:holder,cutoff:t.cutoff,expiries:papers.map{$0.date})
            Seal(pass:papers.allSatisfy{$0.passes(t)},animate:fresh.contains(result))
        }
    }

    func tripCard(_ t:Paper)->some View {
        VStack(alignment:.leading,spacing:8){
            HStack {
                Text(t.name).font(.system(size:18,weight:.bold,design:.serif))
                Spacer()
                Button("Edit"){edit(t)}.buttonStyle(.plain)
            }
            Text("Return  ·  "+Dates.label(t.date)+(t.rule==0 ? "  ·  Until return":"  +  \(t.rule ?? 0) months"))
            Text("Valid through  "+Dates.label(t.cutoff)).bold()
            Divider().overlay(ink.opacity(0.3))
            if book.docs.isEmpty {Text("Add documents to check travellers.")}
            ForEach(Array(Set(book.docs.map{$0.holder})).sorted(),id:\.self){holder in
                traveller(holder,trip:t)
            }
        }.foregroundStyle(ink).padding(14).background(cream,in:RoundedRectangle(cornerRadius:8))
    }

    func documentCard(_ p:Paper)->some View {
        VStack(alignment:.leading,spacing:5){
            HStack {
                Pressed(label:p.name).font(.system(size:17))
                Spacer()
                Text(Dates.left(p.date,today)).bold()
                Button("Edit"){edit(p)}
            }
            HStack {
                Text(p.holder)
                Spacer()
                Text(Dates.label(p.date)).font(.system(size:12,weight:.bold,design:.monospaced)).padding(4).overlay(RoundedRectangle(cornerRadius:2).stroke()).rotationEffect(.degrees(-3))
            }
            Text(p.reminder<=today ? "Renewal reminder due · "+Dates.label(p.reminder):"Reminder · "+Dates.label(p.reminder)).foregroundStyle(gold).font(.caption)
        }.padding(14).background(Leather())
    }

    func dateField(_ p:Paper)->some View {
        let selection=Binding<Date>(
            get:{Dates.parse(p.date) ?? Date()},
            set:{w.book.draft?.date=Dates.iso($0);w.save()}
        )
        let first=Dates.parse("1900-01-01") ?? Date.distantPast
        let last=Dates.parse("9998-12-31") ?? Date.distantFuture
        let label:String=p.trip ? "Return date":"Expiry date"
        return DatePicker(label,selection:selection,in:first...last,displayedComponents:.date)
            .datePickerStyle(.compact).environment(\.calendar,Dates.cal)
    }
}
