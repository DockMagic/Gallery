import SwiftUI
import DockMagicKit

struct Counter:View {
    let c:PopupContext
    @ObservedObject var m=Ledger.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var history=false
    @State var removing=false
    @State var flight:CGPoint?
    @State var landed=false
    @State var torn=false
    @State var receipt=""
    var b:Book {c.isPreview ? example(c.previewState,c.previewExample):m.book}
    func change(_ update:(inout Book)->Void){
        guard !c.isPreview,m.ready else{return}
        update(&m.book)
        m.save()
    }
    func action(_ title:String,_ color:Color=sage,_ run:@escaping ()->Void)->some View {
        Button(action:run){
            Text(title).font(.system(size:12,weight:.bold)).padding(.horizontal,10).frame(minHeight:27)
                .background(color,in:RoundedRectangle(cornerRadius:5))
        }.buttonStyle(.plain)
    }
    func field(_ hint:String,_ value:String,_ write:@escaping (String)->Void)->some View {
        TextField(hint,text:Binding(get:{value},set:{s in if s.utf8.count <= (hint=="Supplier name" ? 256:48) {write(s)}}),prompt:Text(hint).foregroundColor(ink.opacity(0.65)))
        .textFieldStyle(.plain).padding(7).background(.white.opacity(0.62),in:RoundedRectangle(cornerRadius:4))
        .overlay(alignment:.bottom){Rectangle().fill(ink.opacity(0.4)).frame(height:1)}
    }
    var body:some View {
        VStack(spacing:12){
            HStack{
                Text("Vendor Stubs").font(.system(size:27,weight:.bold,design:.serif)).foregroundStyle(cream)
                Spacer()
                if b.draft==nil && (c.isPreview ? c.previewState != .loading && c.previewState != .failed:m.ready) {
                    action("Add supplier",blush){change{$0.checking=nil;$0.draft=Vendor(rows:[Stub()])}}
                        .disabled(b.vendors.count>=150)
                }
            }
            if !c.isPreview && m.unsaved {action("Changes unsaved • Retry",blush){m.save()}}
            if c.isPreview ? c.previewState == .failed:m.failed {
                Spacer()
                Text("Couldn’t open your stubs. Saved data is untouched.").foregroundStyle(cream)
                action("Try again"){m.load()}
                Spacer()
            } else if c.isPreview ? c.previewState == .loading:!m.ready {
                Spacer()
                Text("Gathering your stubs…").foregroundStyle(cream)
                Spacer()
            } else if let v=b.draft {
                editor(v)
            } else {
                summary
                HStack {
                    action("Due  \(b.queue.count)",history ? cream:sage){history=false}
                    action("Suppliers & paid",history ? sage:cream){history=true}
                    Spacer()
                    if b.vendors.count>=150 {Text("150 supplier limit").foregroundStyle(cream)}
                }
                ScrollView {
                    VStack(spacing:9){
                        if b.vendors.isEmpty || (!history && b.queue.isEmpty) {
                            Spike().frame(height:104)
                            Text(b.vendors.isEmpty ? "Your first stub":"All paid").font(.title2.bold())
                            Text(b.vendors.isEmpty ? "Set your budget above, then add a supplier and their payment dates.":"Open Suppliers & paid to review your receipts.")
                                .multilineTextAlignment(.center)
                        } else if history {
                            ForEach(b.vendors){v in
                                VStack(alignment:.leading,spacing:6){
                                    HStack{
                                        Text(v.name).font(.headline)
                                        Spacer()
                                        action("Edit"){change{$0.draft=v;$0.checking=nil}}
                                    }
                                    Text("\(b.money(v.agreed)) agreed • \(b.money(v.balance)) left")
                                    Text("Deposit paid   \(b.money(v.down))")
                                    ForEach(v.rows){r in
                                        Text("\(b.money(r.cents))  •  "+(r.paid.map{"Paid \($0)"} ?? "Due \(r.due)"))
                                    }
                                }.padding(12).paper()
                            }
                        } else {
                            ForEach(b.queue,id:\.stub.id){entry in row(entry.vendor,entry.stub)}
                        }
                    }.frame(maxWidth:.infinity).padding(.bottom,4)
                    .foregroundStyle(b.vendors.isEmpty || (!history && b.queue.isEmpty) ? cream:ink)
                }
            }
            HStack{
                VStack(alignment:.leading,spacing:4){
                    if c.isPreview ? c.previewState != .loading && c.previewState != .failed:m.ready {
                    action(b.muted == true ? "Reminders off • Turn on":"Turn off reminders",cream){change{$0.muted=$0.muted != true};m.sync()}
                    if m.notice.contains("Retry") {action(m.notice,blush){m.sync()}}
                    else if b.muted != true {Text(m.notice).bold().foregroundStyle(cream)}
                    }
                    Text("Works offline • Reminders queue up to 30 days ahead").foregroundStyle(sage)
                }.font(.system(size:12))
                Spacer()
                Spike().frame(width:76,height:76)
            }
        }.padding(16).frame(width:c.size.width,height:c.size.height)
        .background(LinearGradient(colors:[ink,Color(red:0.18,green:0.34,blue:0.28),ink],startPoint:.topLeading,endPoint:.bottomTrailing))
        .foregroundStyle(ink).font(.system(size:14)).environment(\.colorScheme,.light)
        .coordinateSpace(name:"counter")
        .overlay(alignment:.topLeading){
            if let p=flight {
                ZStack(alignment:.topLeading) {
                    Text("PAID").font(.caption.bold()).foregroundStyle(berry)
                        .frame(width:58,height:44).paper(cream)
                        .opacity(landed ? 0:1)
                        .position(x:p.x-111,y:p.y)
                    Text(receipt).bold().foregroundStyle(berry).lineLimit(1).frame(width:165,height:44).paper(blush)
                        .rotationEffect(.degrees(landed ? -6:torn ? 10:0),anchor:.bottomLeading)
                        .scaleEffect(landed ? 0.32:1)
                        .position(landed ? CGPoint(x:c.size.width-54,y:c.size.height-46):CGPoint(x:p.x+(torn ? 28:0),y:p.y))
                }
                .allowsHitTesting(false)
                    .task {
                        withAnimation(.easeOut(duration:0.14)){torn=true}
                        try? await Task.sleep(for:.milliseconds(145))
                        withAnimation(.easeIn(duration:0.34)){landed=true}
                        try? await Task.sleep(for:.milliseconds(365))
                        flight=nil; torn=false; landed=false
                    }
            }
        }
    }
    var summary:some View {
        VStack(spacing:9){
            HStack{
                Text("Budget").bold()
                field("Enter total",b.budget ?? ""){s in change{$0.budget=s}}
                ForEach(["$","£","€","₫"],id:\.self){u in
                    action(u,b.currency==u ? blush:sage){change{$0.unit=u};m.sync()}
                }
            }
            HStack(alignment:.top){
                figure("Agreed",b.agreed)
                figure("Paid",b.paid)
                figure("Still to pay",b.agreed-b.paid)
            }
            if let diff=b.over {
                Text(diff>0 ? "Over budget by \(b.money(diff))":"\(b.money(-diff)) unallocated")
                    .bold().foregroundStyle(diff>0 ? berry:ink)
            } else if !(b.budget ?? "").isEmpty {Text("Enter up to 12 digits and two decimal places.").foregroundStyle(berry)}
        }.padding(12).paper()
    }
    func figure(_ title:String,_ n:Int)->some View {
        VStack(alignment:.leading){
            Text(title).font(.caption.bold())
            Text(b.money(n)).font(.system(size:19,weight:.bold,design:.serif)).minimumScaleFactor(0.65).lineLimit(2)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    func row(_ v:Vendor,_ r:Stub)->some View {
        let days=Terms.days(r.due,from:m.today)
        return VStack(spacing:8){
            HStack(spacing:12){
                VStack(alignment:.leading,spacing:4){
                    Text(v.name).font(.system(size:18,weight:.bold,design:.serif))
                    Text(r.due).font(.caption.monospacedDigit())
                }
                Spacer(minLength:0)
                VStack(alignment:.trailing,spacing:4){
                    Text(b.money(r.cents)).font(.headline)
                    Text((days>0 ? "In ":"")+Terms.label(days)).font(.caption.bold()).foregroundStyle(days<0 ? berry:ink)
                }
                Rectangle().fill(ink.opacity(0.35)).frame(width:1,height:40).mask(VStack(spacing:3){ForEach(0..<8){_ in Rectangle()}})
                action(b.checking==r.id ? "Cancel":"✓ Pay",sage){
                    change{$0.checking=$0.checking==r.id ? nil:r.id;$0.paidDate=Terms.iso(Date())}
                }
            }
            if b.checking==r.id {
                HStack{
                    Text("Paid on")
                    field("YYYY-MM-DD",b.paidDate ?? ""){s in change{$0.paidDate=s}}
                    GeometryReader {geo in
                        action("Mark paid",sage){
                            let point=geo.frame(in:.named("counter"))
                            change{book in
                                if book.tick(r.id,book.paidDate ?? "") {
                                    Task { @MainActor in m.sync() }
                                    if !reduce {
                                        receipt="✓ Paid  "+book.money(r.cents)
                                        flight=CGPoint(x:point.minX-64,y:point.midY)
                                    }
                                }
                            }
                        }.disabled(flight != nil)
                    }.frame(width:90,height:28)
                }
                if Terms.date(b.paidDate ?? "")==nil || (b.paidDate ?? "")>Terms.iso(Date()) {
                    Text("Use YYYY-MM-DD, today or earlier.").foregroundStyle(berry)
                }
            }
        }.padding(12).paper(days<0 ? blush:cream)
        .transition(.identity)
    }
    func editor(_ v:Vendor)->some View {
        VStack {
            HStack{
                Text("Supplier").font(.headline).foregroundStyle(cream)
                Spacer()
                action("Cancel",cream){change{$0.draft=nil};removing=false}
                action("Save supplier",sage){change{_=$0.commit()};m.sync();history=false;removing=false}.disabled(v.problem != nil)
            }
            ScrollView {
                VStack(alignment:.leading,spacing:10){
                    field("Supplier name",v.name){s in change{$0.draft?.name=s}}
                    HStack{
                        VStack(alignment:.leading){
                            Text("Agreed total")
                            field("0.00",v.total){s in change{$0.draft?.total=s}}
                        }
                        VStack(alignment:.leading){
                            Text("Deposit paid")
                            field("0.00",v.deposit){s in change{$0.draft?.deposit=s}}
                        }
                    }
                    Text("Instalments • Amount and due date").bold()
                    ForEach(v.rows){r in
                        HStack{
                            field("Amount",r.amount){s in edit(r.id){$0.amount=s}}
                            field("YYYY-MM-DD",r.due){s in edit(r.id){$0.due=s}}
                            if let paid=r.paid {
                                action("Undo paid",blush){edit(r.id){$0.paid=nil}}.help("Paid \(paid)")
                            } else {
                                action("Remove",blush){change{$0.draft?.rows.removeAll{$0.id==r.id}}}
                            }
                        }
                    }
                    action(v.rows.count<12 ? "Add instalment":"12 instalment limit"){change{$0.draft?.rows.append(Stub())}}.disabled(v.rows.count>=12)
                    Text(v.problem ?? "Balance owed • \(b.money(v.balance))").foregroundStyle(v.problem==nil ? ink:berry)
                    if b.vendors.contains(where:{$0.id==v.id}) {
                        action(removing ? "Confirm deletion of supplier and payments":"Delete supplier",blush){
                            if removing {change{$0.vendors.removeAll{$0.id==v.id};$0.draft=nil};m.sync();removing=false}
                            else {removing=true}
                        }
                    }
                }.padding(14).paper()
            }
        }
    }
    func edit(_ id:UUID,_ update:(inout Stub)->Void){
        change{book in
            if let i=book.draft?.rows.firstIndex(where:{$0.id==id}) {if var r=book.draft?.rows[i] {update(&r);book.draft?.rows[i]=r}}
        }
    }
}
