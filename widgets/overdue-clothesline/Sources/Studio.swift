import SwiftUI
import DockMagicKit

struct Tag:ButtonStyle {
    var selected=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold)).padding(.horizontal,11).frame(minHeight:30)
            .foregroundStyle(selected ? ink:.white)
            .background(RoundedRectangle(cornerRadius:6).fill(selected ? wheat:Color.white.opacity(0.12))
                .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(.white.opacity(0.25)))
                .shadow(color:.black.opacity(0.22),radius:1,y:2))
            .opacity(configuration.isPressed ? 0.6:1)
    }
}
struct Almanac:View {
    @Binding var day:Int
    @State var month:Int
    init(_ d:Binding<Int>){_day=d;_month=State(initialValue:d.wrappedValue)}
    var body:some View {
        let cal=Day.local
        let date=Day.date(month)
        let start=month-cal.component(.day,from:date)+1
        let offset=cal.component(.weekday,from:Day.date(start))-1
        let count=cal.range(of:.day,in:.month,for:date)?.count ?? 30
        VStack {
            HStack {
                Button("− Year"){move(-12)}
                Button("‹"){move(-1)}
                Text(Day.label(month,"MMMM yyyy")).font(.headline).frame(width:145)
                Button("›"){move(1)}
                Button("+ Year"){move(12)}
                Button("Today"){day=Day.today;month=day}
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7)){
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self){Text($0).foregroundStyle(wheat)}
                ForEach(0..<(offset+count),id:\.self){j in
                    let n=start+j-offset
                    if j<offset {Color.clear.frame(height:30)}
                    else {Button(String(j-offset+1)){day=n}.buttonStyle(Tag(selected:n==day))}
                }
            }
        }.padding(10).background(ink,in:RoundedRectangle(cornerRadius:10))
    }
    func move(_ n:Int){
        if let d=Day.local.date(byAdding:.month,value:n,to:Day.date(month)){
            month=min(1990000,max(-299900,Day.index(d)))
        }
    }
}
struct Stub:View {
    let i:Invoice, now:Int
    let average:String, width:CGFloat, tilt:Double
    @State var hover=false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let wear=min(1,max(0,Double(now-i.due)/75))
        VStack(spacing:1){
            Text(i.client+"  #"+i.number).font(.system(size:15,weight:.bold,design:.serif))
            Text(money(i.remaining==0 ? i.amount:i.remaining)).font(.system(size:19,weight:.heavy,design:.rounded)).minimumScaleFactor(0.6)
            Text(i.status(now)).font(.system(size:11,weight:.bold)).foregroundStyle(now>i.due && i.remaining>0 ? Color(red:0.58,green:0.18,blue:0.09):ink)
            Text(average).font(.system(size:12,weight:.medium))
        }.lineLimit(1).foregroundStyle(ink).padding(.horizontal,10).padding(.bottom,7).frame(width:width,height:89)
        .background(Rag(wear:wear*0.75).fill(paper(wear*0.72)).shadow(color:.black.opacity(0.35),radius:2,y:3))
        .rotationEffect(.degrees(hover ? -tilt*1.1:tilt),anchor:.top)
        .overlay(alignment:.top){Peg(big:true).offset(y:-9)}
        .animation(reduce ? nil:.easeOut(duration:0.27),value:hover)
        .onHover{hover=$0}
        .help(i.client+" #"+i.number+" • "+money(i.remaining))
    }
}
struct Studio:View {
    let c:PopupContext
    @ObservedObject var store=Ledger.shared
    @State var selected:UUID?
    @State var paid=false
    @State var calendar=false
    @State var tone=tones[0]
    @State var note=""
    @State var deletion:UUID?
    @State var demo=Book.sample(Day.today)
    @Environment(\.accessibilityReduceMotion) var reduce
    var now:Int {store.today}
    var book:Book {
        if !c.isPreview {return store.book}
        if c.previewState == .empty {return Book()}
        var b=demo
        if ["Unpin","Flutter"].contains(c.previewExample ?? ""), let first=demo.open().first,
           let index=b.invoices.firstIndex(where:{$0.id==first.id}) {
            b.invoices[index].history=first.events+[Event(day:now,amount:first.remaining)]
        }
        if c.previewExample=="New invoice" || c.previewExample=="Calendar" {b.draft=Draft(Invoice())}
        return b
    }
    var face:String {c.isPreview ? previewFace(c.previewState):store.state}
    func save(_ b:Book){if !c.isPreview {store.update(b)}}
    func draft(_ d:Draft?){var b=book;b.draft=d;save(b)}
    func field<T>(_ path:WritableKeyPath<Draft,T>,_ d:Draft)->Binding<T>{
        Binding(get:{(book.draft ?? d)[keyPath:path]},set:{v in var x=book.draft ?? d;x[keyPath:path]=v;draft(x);note=""})
    }
    var body:some View {
        VStack(spacing:10){
            HStack {
                Text("Overdue Clothesline").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                if face.isEmpty && book.draft==nil {
                    Button(paid ? "Open invoices":"Paid (\(book.open(true).count))"){paid.toggle();reset()}
                    Button("+ Invoice"){reset();draft(Draft(Invoice()))}.buttonStyle(Tag(selected:true))
                }
            }
            if !store.warning.isEmpty && !c.isPreview {
                HStack {Text(store.warning); Button("Retry"){save(book)}}.foregroundStyle(coral)
            }
            if !note.isEmpty {Text(note).foregroundStyle(wheat)}
            ScrollView {
                VStack(alignment:.leading,spacing:7){
                    if !face.isEmpty {empty(face)}
                    else if let d=book.draft {editor(d)}
                    else if let i=book.invoices.first(where:{$0.id==selected || ["Reminder","Unpin","Flutter"].contains(c.previewExample ?? "") && $0.id==demo.open().first?.id}) {detail(i)}
                    else {lines}
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,8)
            }.id(book.draft != nil ? "edit":(selected?.uuidString ?? String(paid)) + (store.release?.invoice.id == selected && selected != nil ? "-release":""))
            if face.isEmpty && book.draft==nil {
                HStack {
                    Button(book.alerts==false ? "Reminders off":store.alertError ? "Alerts failed • Turn off":"Due reminders • 9 AM"){
                        var b=book;b.alerts = !(b.alerts ?? true);save(b)
                    }.buttonStyle(Tag(selected:book.alerts != false))
                    Spacer()
                    Text(store.alertError ? "Check notification access • Alerts may be off":"Local ledger  •  USD").font(.caption)
                }
            }
        }.padding(16).buttonStyle(Tag()).font(.system(size:14)).foregroundStyle(.white).tint(wheat).background(sky)
    }
    func reset(){selected=nil;deletion=nil;note="";tone=tones[0];calendar=false}
    func empty(_ reason:String)->some View {
        VStack(spacing:16){
            LineArt(items:[],now:now,large:true).frame(height:98)
            VStack(spacing:12){
                Text(reason.isEmpty ? (paid ? "No paid invoices yet":"The line is clear"):reason).font(.title2.bold())
                Text(reason=="Read error" ? "Your saved ledger could not be opened. It has been left untouched.":reason=="Loading" ? "Opening your local ledger…":paid ? "Settled invoices and payment averages will appear here.":"Pin an invoice to track its balance and due date.")
                    .multilineTextAlignment(.center)
                if reason=="Read error" {Button("Try again"){store.load()}.buttonStyle(Tag(selected:true))}
                if reason.isEmpty && !paid {Button("Pin an invoice"){draft(Draft(Invoice()))}.buttonStyle(Tag(selected:true))}
            }.foregroundStyle(ink).padding(28).frame(width:395).background(Rag(wear:0.45).fill(wheat.gradient).shadow(radius:4,y:4))
            .overlay(alignment:.top){Peg(big:true).offset(y:-10)}.offset(y:-83)
        }.frame(maxWidth:.infinity,minHeight:560)
    }
    @ViewBuilder var lines:some View {
        let list=book.open(paid)
        if list.isEmpty {empty("")}
        else if paid {
            ForEach(list){i in
                Button {selected=i.id} label:{
                    VStack(alignment:.leading){Text(i.client+"  #"+i.number+"  •  "+money(i.amount)).bold();Text(book.average(i))}
                        .padding(12).frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(ink).background(wheat.gradient,in:RoundedRectangle(cornerRadius:6))
                }.buttonStyle(.plain)
            }
        } else {
            HStack {
                Text(cash(book.total(now))+" overdue").font(.system(size:20,weight:.bold,design:.rounded))
                Spacer()
                if let i=list.first,now>=i.due {Text("Oldest • "+i.status(now)).foregroundStyle(coral)}
            }
            ForEach(0..<4,id:\.self){k in
                let group=list.filter{$0.bucket(now)==k}
                VStack(alignment:.leading,spacing:0){
                    Text(["Not yet due & due today","1–30 days late","31–60 days late","Over 60 days late"][k]+"   ·   "+String(group.count)).font(.system(size:12,weight:.bold)).foregroundStyle(k==0 ? wheat:coral)
                    if group.isEmpty {
                        Cord(sag:4).frame(height:11).overlay(Peg(big:true)).padding(.vertical,8)
                    } else {
                        ScrollView(.horizontal){
                            let width:CGFloat=group.count==1 ? 318:234
                            let span=max(528,CGFloat(group.count)*262)
                            ZStack(alignment:.topLeading){
                                Cord(sag:7).frame(width:span,height:18).offset(y:6)
                                ForEach(group){ i in
                                    let j=group.firstIndex(of:i) ?? 0
                                    let t=group.count==1 ? [0.41,0.58,0.46,0.55][k]:(Double(j)+0.5)/Double(group.count)
                                    let tilt=[-2.6,2.3,-1.6,2.9][(j+k)%4]
                                    Button {reset();selected=i.id} label:{
                                        Stub(i:i,now:now,average:book.average(i),width:width,tilt:tilt)
                                    }.buttonStyle(.plain).position(x:span*t,y:53+28*t*(1-t))
                                }
                            }.frame(width:span,height:117)
                        }.frame(height:117)
                    }
                }
            }
        }
    }
    @ViewBuilder func detail(_ i:Invoice)->some View {
        HStack {
            Button("‹ Back"){reset()}
            Button("Edit invoice"){note="";draft(Draft(i))}
            Spacer()
            removeButton(i.id){var b=book;b.invoices.removeAll{$0.id==i.id};save(b);reset()}
        }
        if c.isPreview, c.previewExample=="Unpin" || c.previewExample=="Flutter", let prior=demo.open().first {
            LineArt(items:[],now:now,detail:true,flight:Flight(invoice:prior,before:[prior],time:c.previewExample=="Unpin" ? 0.12:0.80)).frame(height:InvoiceStage.dropHeight)
        } else if let r=store.release, r.invoice.id==i.id, !reduce, !c.isPreview {
            DMAnimation(c,fps:30){ _ in
                LineArt(items:[],now:now,detail:true,flight:r.frame())
            }.frame(height:InvoiceStage.dropHeight)
        } else if i.remaining>0 {
            LineArt(items:[i],now:now,detail:true).frame(height:InvoiceStage.height)
        }
        VStack(alignment:.leading,spacing:5){
            Text(i.client+"  #"+i.number).font(.title2.bold())
            Text("Issued "+Day.label(i.issued)+"  •  \(i.terms) days  •  Due "+Day.label(i.due))
            Text(money(i.remaining)+" left of "+money(i.amount)+"  •  "+i.status(now)).bold()
            Text(book.average(i))
        }.textSelection(.enabled)
        if i.remaining>0 {
            HStack {
                Button("Record payment"){draft(Draft(i,Event(amount:i.remaining)))}
                Button("Mark paid today"){
                    if i.issued>now {note="The issue date is in the future.";return}
                    var x=i;x.history=i.events+[Event(amount:i.remaining)]
                    commit(x)
                }.buttonStyle(Tag(selected:true))
            }
            HStack {ForEach(tones,id:\.self){t in Button(t){tone=t;note=""}.buttonStyle(Tag(selected:t==tone))}}
            Text(i.message(tone,now)).textSelection(.enabled).foregroundStyle(ink).padding(17).frame(maxWidth:.infinity,alignment:.leading).background(Rag(wear:0.45).fill(wheat.gradient))
            HStack {
                Button("Copy reminder"){Task {do {try await DM.copy(i.message(tone,now));note="Reminder copied"}catch{note="Could not copy. Select the message to copy it manually."}}}
                Button("Log chase"){draft(Draft(i,Event(tone:tone)))}
            }
        }
        Text("Payment & chase history").font(.headline).foregroundStyle(wheat)
        if i.events.isEmpty {Text("No payments or reminders logged.")}
        ForEach(i.events.sorted{$0.day>$1.day}){e in
            HStack {
                Text(Day.label(e.day)+"   "+(e.amount==0 ? e.tone+" chase":money(e.amount)))
                Spacer()
                Button("Edit"){draft(Draft(i,e))}
                removeButton(e.id){var x=i;x.history=i.events.filter{$0.id != e.id};commit(x);deletion=nil}
            }
        }
    }
    @ViewBuilder func removeButton(_ id:UUID,_ action:@escaping ()->Void)->some View {
        if deletion==id {Button("Cancel"){deletion=nil};Button("Confirm delete",action:action).buttonStyle(Tag(selected:true))}
        else {Button("Delete"){deletion=id}}
    }
    func commit(_ i:Invoice){
        var b=book;b.draft=nil;b.invoices.removeAll{$0.id==i.id};b.invoices.append(i)
        if !reduce, !c.isPreview, i.remaining==0, let previous=book.open().first(where:{$0.id==i.id}) {
            store.unpin(previous)
        }
        save(b)
        calendar=false;note="";deletion=nil;paid=i.remaining==0;selected=i.id
    }
    func box(_ title:String,_ v:Binding<String>)->some View {
        VStack(alignment:.leading,spacing:5){
            Text(title).font(.headline).foregroundStyle(wheat)
            TextField("",text:v).textFieldStyle(.plain).padding(9).background(.white.opacity(0.1),in:RoundedRectangle(cornerRadius:6))
        }
    }
    @ViewBuilder func editor(_ d:Draft)->some View {
        let chase=d.event?.amount==0
        let date=Binding<Int>(get:{d.event?.day ?? d.invoice.issued},set:{v in var x=d;if x.event==nil{x.invoice.issued=v}else{x.event?.day=v};draft(x)})
        Text(d.event==nil ? (book.invoices.contains{$0.id==d.invoice.id} ? "Edit invoice":"New invoice"):chase ? "Log chase":"Record payment").font(.title2.bold())
        if d.event==nil {
            box("Client",field(\.invoice.client,d))
            box("Invoice number",field(\.invoice.number,d))
            HStack {box("Amount in USD • 1250.00",field(\.amount,d));box("Terms in days",field(\.terms,d))}
        } else {
            Text(d.invoice.client+"  #"+d.invoice.number)
            if chase {
                HStack {ForEach(tones,id:\.self){t in Button(t){var x=d;x.event?.tone=t;draft(x)}.buttonStyle(Tag(selected:d.event?.tone==t))}}
            } else {box("Payment in USD",field(\.amount,d))}
        }
        HStack {
            Button((d.event==nil ? "Issue date • ":"Date • ")+Day.label(date.wrappedValue)+"  ▾"){calendar.toggle()}
            if d.event==nil,let t=Int(d.terms),(0...36500).contains(t){Text("Due "+Day.label(d.invoice.issued+t))}
        }
        if calendar || c.previewExample=="Calendar" {Almanac(date)}
        HStack {
            Button("Discard draft"){draft(nil);calendar=false;note=""}
            Spacer()
            Button(d.event==nil ? "Save invoice":chase ? "Save chase":"Save payment"){submit(d)}.buttonStyle(Tag(selected:true))
        }
    }
    func submit(_ d:Draft){
        var i=d.invoice
        if var e=d.event {
            guard e.day>=i.issued,e.day<=now else{note="Choose a date from issue through today.";return}
            if e.amount>0 {
                guard let v=cents(d.amount) else{note="Enter a positive amount with up to two decimals.";return}
                e.amount=v
            }
            i.history=i.events.filter{$0.id != e.id}+[e]
        } else {
            i.client=i.client.trimmingCharacters(in:.whitespacesAndNewlines)
            i.number=i.number.trimmingCharacters(in:.whitespacesAndNewlines)
            guard !i.client.isEmpty,!i.number.isEmpty else{note="Enter a client and invoice number.";return}
            guard !book.invoices.contains(where:{$0.id != i.id && $0.key==i.key && $0.number.lowercased()==i.number.lowercased()}) else{note="That client already has this invoice number.";return}
            guard let v=cents(d.amount),let t=Int(d.terms),(0...36500).contains(t) else{note="Use 0–36500 days and a positive amount below $10 trillion, up to two decimals.";return}
            i.amount=v;i.terms=t
        }
        guard i.valid else{note="Check for excess payments or activity before issue.";return}
        commit(i)
    }
}
