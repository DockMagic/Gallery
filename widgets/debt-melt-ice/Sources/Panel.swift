import DockMagicKit
import SwiftUI

extension View {
    func pane() -> some View {
        self.padding(12).background(Frosted())
    }
}
struct Panel: View {
    let c: PopupContext
    @ObservedObject var store = Store.shared
    @State var adding = false
    @State var removing: UUID?
    @State var error = ""
    var b: Ledger { c.isPreview ? demo(c.previewState,c.previewExample) : store.book }
    func field(_ hint:String,_ key:WritableKeyPath<Ledger,String>) -> some View {
        TextField(hint,text:Binding(get:{b[keyPath:key]},set:{
            store.book[keyPath:key] = String($0.prefix(64)); error = ""
        })).textFieldStyle(.plain).padding(8).background(ocean.opacity(0.72),in:RoundedRectangle(cornerRadius:8))
        .accessibilityLabel(hint)
    }
    func action(_ label:String,_ run:@escaping ()->Void) -> some View {
        Button(action:run) { Text(label).fontWeight(.bold).padding(.horizontal,12).frame(height:31)
            .background(frost,in:Capsule()).foregroundStyle(ocean) }.buttonStyle(.plain)
    }
    var body: some View {
        let failed = c.isPreview ? c.previewState == .failed : store.failed
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Image(systemName:"snowflake").foregroundStyle(frost)
                Text("Debt Melter").font(.system(size:18,weight:.bold,design:.rounded))
                Spacer()
                if store.unsaved { Button("Save failed · Retry"){store.save()} }
                else { Text("USD").foregroundStyle(frost).fontWeight(.semibold) }
            }.frame(height:26)
            if failed || loading {
                Spacer()
                Ice(fill:1,time:0).frame(height:110)
                Text(failed ? "Couldn’t read saved debts" : "Loading your debts").font(.title3.bold()).frame(maxWidth:.infinity)
                if failed { action("Retry"){Task { await store.load() }}.frame(maxWidth:.infinity) }
                Spacer()
            } else if adding || b.debts.isEmpty || !b.name.isEmpty || !b.balance.isEmpty || !b.minimum.isEmpty || !b.rate.isEmpty {
                editor
            } else if let debt = b.debts.first(where:{$0.id == b.selected}) {
                payment(debt)
            } else {
                HStack {
                    VStack(alignment:.leading,spacing:1) {
                        Text(b.total == 0 ? "Debt free" : "Total left").foregroundStyle(frost)
                        Text(dollars(b.total)).font(.system(size:29,weight:.bold,design:.rounded)).minimumScaleFactor(0.7).lineLimit(1)
                    }
                    Spacer()
                    Text("\(b.melted)% melted").fontWeight(.semibold).foregroundStyle(frost)
                    action("Add debt"){adding = true}
                }
                ScrollViewReader { reader in
                    ScrollView {
                    LazyVStack(spacing:7) {
                        ForEach(Array(b.debts.enumerated()),id:\.element.id) { i,d in row(d,i).id(d.id) }
                    }.padding(.trailing,6)
                    }
                    .onAppear {
                        if let id = store.melt?.id { reader.scrollTo(id,anchor:.center) }
                    }
                }
                if b.total > 0 {
                    TimelineView(.periodic(from:.now,by:60)) { context in comparison(context.date) }
                } else {
                    VStack(spacing:6) {
                        Image(systemName:"sparkles").font(.system(size:26)).foregroundStyle(frost)
                        Text("You’re debt free!").font(.system(size:28,weight:.bold,design:.rounded))
                        Text("Every last block has melted.").foregroundStyle(frost)
                        Pool().frame(height:64)
                    }.frame(maxWidth:.infinity).pane()
                }
            }
        }.font(.system(size:13)).foregroundStyle(.white).monospacedDigit()
        .padding(18).frame(maxWidth:.infinity,maxHeight:.infinity).background(Frosted(radius:0,base:true))
        .task { if !c.isPreview { await store.load() } }
    }
    func row(_ d:Debt,_ i:Int) -> some View {
        HStack(spacing:10) {
            if removing == d.id {
                Text("Remove \(d.name) and its progress?").lineLimit(2)
                Spacer()
                Button("Cancel"){removing = nil}
                Button("Remove"){store.book.debts.removeAll{$0.id == d.id}; removing = nil}
            } else {
                let event = !c.isPreview && store.melt?.id == d.id ? store.melt : nil
                DMAnimation(c,fps:event == nil ? 10 : 24){ time in
                    Ice(fill:d.fraction,time:time+Double(i)*1.43,event:event)
                }.frame(width:64,height:64)
                VStack(alignment:.leading,spacing:5) {
                    HStack {
                        Text(d.name).fontWeight(.semibold).lineLimit(1).help(d.name)
                        Spacer()
                        Text(dollars(d.left)).font(.system(size:16,weight:.bold)).fixedSize()
                    }
                    Text(String(format:"%.2f%% APR",Double(d.rate)/100)+"  ·  "+dollars(d.minimum)+" minimum")
                        .font(.system(size:12)).foregroundStyle(frost)
                }
                if d.left > 0 { Button("Log payment"){store.book.selected = d.id} }
                else { Text("Paid off").foregroundStyle(frost) }
                Menu {
                    if let n = d.lastPrincipal { Button("Undo last reduction (\(dollars(n)))"){store.book.undo(d.id)} }
                    Button("Remove debt"){removing = d.id}
                } label: { Image(systemName:"ellipsis.circle") }.menuStyle(.borderlessButton).frame(width:32)
            }
        }.padding(.horizontal,10).frame(height:68).background(Frosted(radius:12))
    }
    func comparison(_ now:Date) -> some View {
        let low = b.estimate(high:false), high = b.estimate(high:true)
        return VStack(alignment:.leading,spacing:8) {
            HStack {
                Text("Payoff estimates").font(.headline)
                Spacer()
                Text("Extra per month")
                field("$0",\.extra).frame(width:104)
            }
            if let budget = b.budget {
                HStack(spacing:10) {
                    plan("Smallest first",low,high,now)
                    plan("Highest interest first",high,low,now)
                }
                Text("\(dollars(budget))/month starting next month. Fixed minimums roll over. Interest accrues monthly. Savings are versus the other plan.")
                    .font(.system(size:12)).foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal:false,vertical:true)
            } else { Text("Use a positive extra amount or leave it blank.") }
        }.pane()
    }
    func plan(_ title:String,_ p:Plan?,_ other:Plan?,_ now:Date) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(title).fontWeight(.semibold)
            if let p {
                Text(p.date(now)).font(.system(size:19,weight:.bold,design:.rounded)).foregroundStyle(frost)
                Text(dollars(p.cost)+" interest")
                if let other { Text(dollars(max(0,other.cost-p.cost))+" saved").foregroundStyle(frost) }
                else { Text("Savings unavailable") }
            } else { Text("No payoff within 100 years. Try more per month.") }
        }.frame(maxWidth:.infinity,alignment:.leading).padding(9).background(Frosted(radius:9))
    }
    var editor: some View {
        VStack(spacing:13) {
            Spacer()
            DMAnimation(c,fps:10){ t in Ice(fill:1,time:t) }.frame(height:102)
            Text(b.debts.isEmpty ? "Add your first debt" : "Add a debt").font(.title2.bold())
            Text("Each payment melts the ice as your balance falls.").foregroundStyle(frost)
            VStack(alignment:.leading,spacing:9) {
                field("Debt name",\.name)
                field("Current balance ($)",\.balance)
                HStack { field("Annual rate (%)",\.rate); field("Monthly minimum ($)",\.minimum) }
                Text(error.isEmpty ? "Use up to two decimal places. Enter 0 for an interest-free debt." : error).font(.system(size:12))
            }.pane()
            HStack {
                if !b.debts.isEmpty {
                    Button("Cancel"){store.book.name = ""; store.book.balance = ""; store.book.rate = ""; store.book.minimum = ""; adding = false; error = ""}
                }
                action("Add debt"){
                    if store.book.add() { adding = false; error = "" }
                    else { error = b.debts.count >= 100 ? "Limit of 100 debts reached." : "Use a name (1–28 characters), positive amounts and a rate of 0–100%." }
                }
            }
            Spacer()
        }
    }
    func payment(_ d:Debt) -> some View {
        let reduction = (cents(b.amount) ?? 0) - (cents(b.interest) ?? 0)
        let valid = reduction > 0 && reduction <= d.left && (b.interest.isEmpty || cents(b.interest) != nil)
        let remaining = valid ? d.left - reduction : d.left
        return VStack(spacing:14) {
            Spacer()
            DMAnimation(c,fps:10){t in Ice(fill:Double(remaining)/Double(d.original),time:t)}.frame(height:106)
            Text(d.name).font(.headline)
            Text(dollars(remaining)+(valid ? " after payment" : " left")).font(.title.bold())
            VStack(alignment:.leading,spacing:9) {
                Text("Payment amount ($)")
                field("Total paid",\.amount)
                Text("Interest included ($) · optional")
                field("0",\.interest)
                Text(error.isEmpty ? "Only the principal reduces your balance." : error).foregroundStyle(frost)
            }.pane()
            HStack {
                Button("Cancel"){store.book.closePayment(); error = ""}
                action("Record payment"){
                    if !store.recordPayment() { error = "Principal must be above zero and within the balance." }
                }
            }
            Spacer()
        }
    }
}
