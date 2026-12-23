import SwiftUI
import DockMagicKit
struct StampButton:ButtonStyle {
    var solid=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:12,weight:.semibold,design:.serif))
            .padding(.horizontal,10).frame(height:27)
            .foregroundStyle(solid ? paper:ink)
            .background{RoundedRectangle(cornerRadius:4).fill(solid ? ink:paper).shadow(color:ink.opacity(0.25),radius:1,y:1)}
            .overlay{RoundedRectangle(cornerRadius:4).strokeBorder(blue.opacity(0.65))}
            .opacity(configuration.isPressed ? 0.65:1)
    }
}
struct Page:View {
    @ObservedObject var b:Bank
    let preview:Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var save=50.0
    @State private var confirm=false
    var draft:Draft {b.draft ?? Draft(child:true)}
    func field<T>(_ key:WritableKeyPath<Draft,T>)->Binding<T>{
        Binding(get:{draft[keyPath:key]},set:{b.draft?[keyPath:key]=$0})
    }
    func start(_ d:Draft?) {b.warning="";confirm=false;b.draft=d}
    func update(_ shelf:Shelf) {
        Task {
            await b.commit(shelf)
            if b.warning.isEmpty {start(nil)}
        }
    }
    var body:some View {
        VStack(spacing:12){
            HStack {
                BankEngraving().frame(width:40,height:32)
                Text("Allowance Passbook").font(.custom("Georgia-Bold",size:23))
                Spacer()
                if b.ready && b.draft==nil && !b.shelf.books.isEmpty {
                    Button("Add child"){start(Draft(child:true))}
                }
            }.padding(.bottom,9).overlay(alignment:.bottom){VStack(spacing:2){Rectangle().frame(height:2);Rectangle().frame(height:1)}.foregroundStyle(blue)}
            if !b.warning.isEmpty {Text(b.warning).foregroundStyle(rust).font(.system(size:13,weight:.bold))}
            if !b.ready {blank(b.failure ? "Passbook unavailable":"Opening your passbook…",b.failure ? "Your saved pages are untouched.":"Reading the pages on this Mac.")}
            else if b.draft != nil {editor}
            else if let book=b.shelf.active {account(book)}
            else {blank("Your first passbook","Choose a child’s name, payday and monthly rate.")}
        }.padding(.leading,34).padding(.trailing,20).padding(.vertical,19)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(ink).font(.system(size:14,design:.serif)).buttonStyle(StampButton())
        .background(BindingPaper(spine:16))
        .environment(\.colorScheme,.light).tint(blue)
        .disabled(b.busy).allowsHitTesting(!preview)
        .task{if !preview {await b.refresh()}}
    }
    func blank(_ title:String,_ caption:String)->some View {
        VStack(spacing:0) {
            header
            ZStack {
                Canvas { context,size in
                    var rules=Path()
                    for x:CGFloat in [91,232,358] {
                        rules.move(to:CGPoint(x:x,y:0))
                        rules.addLine(to:CGPoint(x:x,y:size.height))
                    }
                    for i in 1..<12 {
                        let y=size.height*CGFloat(i)/12
                        rules.move(to:CGPoint(x:0,y:y))
                        rules.addLine(to:CGPoint(x:size.width,y:y))
                    }
                    context.stroke(rules,with:.color(blue.opacity(0.36)),lineWidth:1)
                }
                VStack(spacing:13) {
                    Text(title).font(.custom("Georgia-Bold",size:21))
                    Text(caption)
                    if b.failure {Button("Try again"){Task{await b.load()}}}
                    else if b.ready {Button("Add child"){start(Draft(child:true))}.buttonStyle(StampButton(solid:true))}
                }.padding(20).frame(width:388).background(paper)
                 .overlay(Rectangle().strokeBorder(blue.opacity(0.6)))
            }
        }.overlay(Rectangle().strokeBorder(blue.opacity(0.65)))
    }
    var header:some View {
        columns(["DATE","PARTICULARS","CHANGE","BALANCE"],negative:false,header:true)
            .frame(height:24).background(blue.opacity(0.12))
    }
    func account(_ book:Book)->some View {
        let p=book.policy(b.day+1)
        let due=book.due(b.day)
        return VStack(spacing:10){
            HStack {
                ScrollView(.horizontal,showsIndicators:false){
                    HStack{
                        ForEach(b.shelf.books){child in
                            Button(String(child.name.prefix(24))){var s=b.shelf;s.selected=child.id;update(s)}.buttonStyle(StampButton(solid:child.id==book.id))
                        }
                    }.padding(2)
                }
                Button("Settings"){start(Draft(child:true,editing:true,label:book.name,value:amount(p.weekly),rate:amount(p.rate),week:p.weekdayIndex))}
                Button("+ Deposit"){start(Draft(child:false))}
                Button("− Spend"){start(Draft(child:false,spending:true))}
            }
            HStack {
                VStack(alignment:.leading,spacing:1){
                    Text("BALANCE  ·  "+book.name).lineLimit(1).tracking(1.6).font(.system(size:10,weight:.bold))
                    Text(money(b.balance)).font(.custom("Georgia-Bold",size:26)).lineLimit(1).minimumScaleFactor(0.52)
                }
                Spacer()
                VStack(alignment:.trailing,spacing:3){
                    Text("\(days[p.weekdayIndex]) · Pay in \(due) \(due==1 ? "day":"days")").bold()
                    Text(money(p.weekly)+" weekly  /  "+amount(p.rate)+"% monthly").font(.system(size:12,design:.serif))
                }.fixedSize()
            }
            VStack(spacing:0){
                header
                ledger(book).id(book.id)
            }.frame(maxHeight:.infinity).overlay(Rectangle().strokeBorder(blue.opacity(0.65)))
            HStack {
                Text("Save \(Int(save))% of each payday").bold()
                Spacer()
                Text("In one year").foregroundStyle(blue)
                Text((try? book.projection(b.day,Int(save))).map(money) ?? "Over limit").bold().lineLimit(1).minimumScaleFactor(0.75)
            }
            GeometryReader{g in
                let width=max(1,g.size.width-18)
                ZStack(alignment:.leading){
                    Capsule().fill(blue.opacity(0.25)).frame(height:5)
                    Capsule().fill(blue).frame(width:9+width*save/100,height:5)
                    Circle().fill(LinearGradient(colors:[paper,gold],startPoint:.top,endPoint:.bottom)).overlay(Circle().strokeBorder(ink,lineWidth:2)).frame(width:18,height:18).offset(x:width*save/100)
                }.frame(height:22).contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged{v in save=min(100,max(0,((v.location.x-9)*100/width).rounded()))})
            }.frame(height:22).accessibilityLabel("Share saved").accessibilityValue("\(Int(save)) percent").accessibilityAdjustableAction{direction in save=min(100,max(0,save+(direction == .increment ? 1:-1)))}
            Text("Keep today’s balance and spend the rest of each payment on payday.").font(.system(size:12,design:.serif)).foregroundStyle(blue)
        }
    }
    func ledger(_ book:Book)->some View {
        let pending=preview ? nil:book.pending(in:b.rows).first
        let count=pending==nil || reduced ? b.rows.count:min(b.rows.count,max(0,book.seen ?? 0)+1)
        return GeometryReader{g in
            let slots=max(1,Int(g.size.height/30))
            let height=g.size.height/CGFloat(slots)
            ScrollViewReader{proxy in
                ScrollView {
                    LazyVStack(spacing:0){
                        ForEach(b.rows.prefix(count).reversed()){r in
                            Button {
                                if let id=r.manual {start(Draft(child:false,editing:true,spending:r.delta<0,entry:id,label:r.note,value:amount(abs(r.delta))))}
                            } label:{
                                let fields=[stamp(r.day),r.note+(r.manual==nil ? "":"  ✎"),(r.delta<0 ? "−":"+")+money(abs(r.delta)),money(r.balance)]
                                if r.id==pending?.id && !reduced {
                                    PrintingRow(fields:fields,negative:r.delta<0,bank:b,child:book.id,line:r.id)
                                } else {
                                    columns(fields,negative:r.delta<0,header:false)
                                }
                            }.buttonStyle(.plain).allowsHitTesting(r.manual != nil)
                             .frame(height:height).id(r.id)
                        }
                    }.scrollTargetLayout()
                }.scrollTargetBehavior(.viewAligned)
                 .onChange(of:pending?.id,initial:true){_,id in if let id {proxy.scrollTo(id,anchor:.top)}}
                 .task(id:reduced && !b.busy ? pending?.id:nil) {
                     if reduced && !b.busy,let pending {b.markShown(child:book.id,line:pending.id,all:true)}
                 }
                 .overlay{if b.rows.isEmpty {Text("No lines yet. Add a deposit or wait for payday.")}}
            }
        }
    }
    func columns(_ strings:[String],negative:Bool,header:Bool)->some View {
        LedgerCells(fields:strings,negative:negative,header:header,progress:1)
    }
    func input(_ label:String,_ key:WritableKeyPath<Draft,String>)->some View {
        HStack{
            Text(label).frame(width:148,alignment:.leading)
            TextField(label,text:field(key)).textFieldStyle(.plain).padding(8).background(paper.opacity(0.8)).overlay(alignment:.bottom){Rectangle().fill(blue).frame(height:1)}
        }
    }
    var editor:some View {
        VStack(alignment:.leading,spacing:16){
            Text((draft.editing ? "Edit ":"New ")+(draft.child ? "passbook":draft.spending ? "spending":"deposit")).font(.custom("Georgia-Bold",size:21))
            input(draft.child ? "Child’s name":"Note",\.label)
            input(draft.child ? "Weekly amount ($)":"Amount ($)",\.value)
            if draft.child {
                input("Monthly interest (%)",\.rate)
                Text("Payday").bold()
                HStack(spacing:5){ForEach(0..<7,id:\.self){i in
                    Button(String(days[i].prefix(3))){b.draft?.week=i}.buttonStyle(StampButton(solid:draft.week==i))
                }}
                Text("Interest posts on the first, based on the previous month’s lowest balance. "+(draft.editing ? "Changes start tomorrow.":"Payments start today if it’s payday."))
            } else {
                Text("Use "+(Locale.current.decimalSeparator ?? ".")+" for decimals. Spending cannot take the balance below zero.")
            }
            Spacer()
            if confirm {Text(draft.child ? "Delete this child and every line permanently?":"Delete this line and recalculate all balances?").foregroundStyle(rust).bold()}
            HStack{
                if draft.editing {Button(confirm ? "Confirm deletion":"Delete"){if confirm {submit(true)} else {confirm=true}}}
                Spacer()
                Button("Cancel"){start(nil)}
                if !confirm {Button("Save"){submit(false)}.buttonStyle(StampButton(solid:true))}
            }
        }.padding(.vertical,12)
    }
    func submit(_ delete:Bool){
        var s=b.shelf
        let d=draft, label=d.label.trimmingCharacters(in:.whitespacesAndNewlines)
        let day=max(today(),b.day)
        let selected=s.active?.id
        let index=s.books.firstIndex{$0.id==selected}
        if delete {
            guard let i=index else {return}
            if d.child {s.books.remove(at:i);s.selected=s.books.first?.id}
            else {if let id=d.entry {s.books[i].removeEntry(id,in:b.rows)}}
        } else {
            guard !label.isEmpty else {b.warning=d.child ? "Enter a name.":"Enter a note.";return}
            guard let value=cents(d.value),value>0 else {b.warning="Enter a positive amount with up to two decimal places.";return}
            if d.child {
                guard let rate=cents(d.rate),rate<=10000 else {b.warning="Enter a monthly rate from 0 to 100%.";return}
                let policy=Policy(day:day+(d.editing ? 1:0),weekly:value,weekdayIndex:d.week,rate:rate)
                if d.editing,let i=index {
                    s.books[i].name=label
                    s.books[i].policies.removeAll{$0.day==policy.day}
                    s.books[i].policies.append(policy)
                } else {
                    let book=Book(name:label,policies:[policy],seen:0)
                    s.books.append(book);s.selected=book.id
                }
            } else if let i=index {
                let delta=d.spending ? -value:value
                if let j=s.books[i].entries.firstIndex(where:{$0.id==d.entry}) {
                    s.books[i].entries[j].note=label;s.books[i].entries[j].delta=delta
                } else {s.books[i].entries.append(Entry(day:day,delta:delta,note:label))}
            }
        }
        update(s)
    }
}

struct BankEngraving:View {
    var body:some View {
        Canvas { context, size in
            context.scaleBy(x:size.width/40,y:size.height/32)
            func bar(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color) {
                context.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
            }
            var roof=Path()
            roof.move(to:CGPoint(x:1,y:10))
            roof.addLine(to:CGPoint(x:20,y:1))
            roof.addLine(to:CGPoint(x:39,y:10))
            roof.closeSubpath()
            context.fill(roof,with:.color(ink))
            context.fill(Path(ellipseIn:CGRect(x:18,y:5,width:4,height:4)),with:.color(gold))
            bar(3,11,34,2,blue)
            for x:CGFloat in [6,14,22,30] {
                bar(x-1,14,6,2,ink)
                bar(x,16,4,9,blue)
                bar(x+1,16,1,9,paper)
                bar(x-1,25,6,2,ink)
            }
            bar(3,28,34,1,blue)
            bar(1,30,38,2,ink)
        }
    }
}

struct PrintingRow:View {
    let fields:[String],negative:Bool
    @ObservedObject var bank:Bank
    let child:UUID,line:String
    @State private var progress:CGFloat=0
    var body:some View {
        LedgerCells(fields:fields,negative:negative,header:false,progress:progress)
            .task(id:bank.busy) {
                guard !bank.busy else {return}
                progress=0
                do {
                    try await Task.sleep(for:.milliseconds(30))
                    withAnimation(.linear(duration:0.6)){progress=1}
                    try await Task.sleep(for:.milliseconds(650))
                    if !Task.isCancelled {bank.markShown(child:child,line:line,all:false)}
                } catch {return}
            }
    }
}
struct LedgerCells:View,Animatable {
    let fields:[String], negative:Bool, header:Bool
    var progress:CGFloat
    var animatableData:CGFloat {
        get {progress}
        set {progress=newValue}
    }
    let edges:[CGFloat]=[0,91,232,358,484]
    func typed(_ i:Int)->Text {
        let value=fields[i]
        guard progress<1 else {return Text(value)}
        let start=edges[i]+5
        let width=edges[i+1]-edges[i]-10
        let textWidth=min(width,CGFloat(value.count)*7.2)
        let origin=i<2 ? start:start+width-textWidth
        let fraction=max(0,min(1,(progress*484-origin)/max(1,textWidth)))
        let n=Int(fraction*CGFloat(value.count))
        return Text(String(value.prefix(n))) + Text(String(value.dropFirst(n))).foregroundColor(.clear)
    }
    var body:some View {
        HStack(spacing:0){
            ForEach(0..<4,id:\.self){i in
                typed(i).font(.system(size:header ? 10:12,weight:header || i==3 ? .bold:.regular,design:header ? .default:.serif)).monospacedDigit()
                    .foregroundStyle(negative && i==2 ? rust:header ? blue:ink)
                    .lineLimit(1).minimumScaleFactor(i==1 ? 0.9:0.65)
                    .padding(.horizontal,5).frame(width:edges[i+1]-edges[i],alignment:i<2 ? .leading:.trailing)
                    .frame(maxHeight:.infinity)
                    .overlay(alignment:.trailing){Rectangle().fill(blue.opacity(0.35)).frame(width:1)}
                    .help(fields[i])
            }
        }.overlay(alignment:.bottom){Rectangle().fill(blue.opacity(0.35)).frame(height:1)}
        .overlay(alignment:.leading) {
            if progress<1 {
                RoundedRectangle(cornerRadius:2)
                    .fill(LinearGradient(colors:[rust,gold,paper,gold,rust],startPoint:.leading,endPoint:.trailing))
                    .frame(width:8).padding(.vertical,2).offset(x:progress*476)
            }
        }.contentShape(Rectangle())
    }
}
