import SwiftUI
import DockMagicKit
import Combine

struct Rail:View {
    let c:PopupContext
    @ObservedObject var store=Closet.shared
    @State var page=0
    @State private var railIDs: [UUID] = []
    @Environment(\.accessibilityReduceMotion) private var reduce
    func ordered(_ items: [Piece]) -> [Piece] {
        guard !c.isPreview, railIDs.count == items.count, !items.isEmpty else { return items }
        let lookup = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        let arranged = railIDs.compactMap { lookup[$0] }
        return arranged.count == items.count ? arranged : items
    }
    @State var now=Date()
    var book:Book {c.isPreview ? sampleBook(c.previewState,c.previewExample=="Add item" || c.previewExample=="Calendar"):store.book}
    var body:some View {
        let b=book
        let pieces = ordered(b.items)
        let failed=c.isPreview ? c.previewState == .failed:store.failed
        let loading=c.isPreview ? c.previewState == .loading:store.loading
        VStack(spacing:0){
            HStack {
                Text("Wear Worth").font(.system(size:25,weight:.bold,design:.serif))
                Spacer()
                if b.draft == nil && !failed && !loading && !b.items.isEmpty {
                    if b.undo != nil {Button("Undo use"){store.change{$0.reverse()}}.buttonStyle(Leather(bright:false))}
                    Button("Add item"){store.change{$0.draft=Draft()}}
                }
            }.frame(height:52)
            if store.warning {Button("Unsaved · Retry"){store.flush()}.buttonStyle(.plain).foregroundStyle(gold)}
            if failed || loading || (b.items.isEmpty && b.draft == nil){
                Rod()
                HStack(spacing:12){
                    ForEach(0..<3){_ in Outfit(kind:-1).frame(width:142)}
                }.padding(.top,-11).frame(height:114,alignment:.top)
                VStack(spacing:14){
                    Text(failed ? "Wardrobe unavailable":loading ? "Opening wardrobe":"Your rail is empty").font(.system(size:23,weight:.bold,design:.serif))
                    Text(failed ? "Saved items could not be read. Your data is untouched.":loading ? "Reading saved tags…":"Add a piece, then tap it each time you wear it.").font(.system(size:14))
                    if failed {Button("Retry"){store.load()}}
                    else if !loading {Button("Add first item"){store.change{$0.draft=Draft()}}.buttonStyle(Leather(bright:false))}
                }.foregroundStyle(ink).frame(width:404,height:180).background(Tag())
                Spacer()
            } else if let draft=b.draft {
                Editor(picking:c.isPreview && c.previewExample=="Calendar",draft:Binding(get:{store.book.draft ?? draft},set:{v in store.change{$0.draft=v}}),old:b.items.first{$0.id==draft.id},store:store,done:{railIDs=store.book.items.map(\.id);page=0})
            } else {
                Rod()
                HStack(spacing:11){
                    ForEach(Array(pieces.dropFirst(page*3).prefix(3))){p in
                        tag(p)
                    }
                }.padding(.top,-11)
                Spacer(minLength:0)
                HStack(spacing:10) {
                    if let best=b.ranked(true),let worst=b.ranked(false),best.id != worst.id {
                        rank("Best",best,pieces);rank("Worst",worst,pieces)
                    } else {Text(b.items.filter{$0.uses>0}.count>1 ? "All used items are tied":"Use two items to compare buys").font(.caption)}
                    if b.items.count>3 {
                        Button("‹"){page=max(0,page-1)}.disabled(page==0)
                        Text("\(page+1) / \((b.items.count+2)/3)")
                        Button("›"){page+=1}.disabled((page+1)*3>=b.items.count)
                    }
                }.frame(height:62)
            }
        }.padding(.horizontal,16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        .foregroundStyle(ivory).background(Wood()).buttonStyle(Leather())
        .environment(\.locale,Locale(identifier:"en_US"))
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){_ in now=Date()}
        .onAppear{now=Date();railIDs=b.items.map(\.id)}
        .onChange(of:b.items.count){_,_ in railIDs=b.items.map(\.id);page=0}
    }
    func rank(_ label:String,_ p:Piece,_ pieces:[Piece])->some View {
        let best = label == "Best"
        return Button {page=(pieces.firstIndex{$0.id==p.id} ?? 0)/3} label:{
            HStack(spacing:8){
                Circle().fill(ink).frame(width:7,height:7).overlay(Circle().stroke(ivory.opacity(0.7)))
                VStack(alignment:.leading,spacing:1){
                    Text(label+" buy").font(.system(size:12,weight:.heavy))
                    Text(p.name).font(.system(size:13,weight:.medium))
                }
                Spacer(minLength:0)
                Text(p.value).font(.system(size:19,weight:.bold,design:.serif)).minimumScaleFactor(0.6)
            }.lineLimit(1).padding(.horizontal,12).frame(width:pieces.count>3 ? 166:205,height:43)
                .foregroundStyle(best ? ink:ivory)
                .background(Paper().fill((best ? gold:rust).gradient))
                .overlay(Paper().stroke(ivory.opacity(0.5),lineWidth:1))
                .rotationEffect(.degrees(best ? -1.5:1.5))
                .shadow(radius:2,y:2)
        }.buttonStyle(.plain)
    }
    func tag(_ p:Piece)->some View {
        VStack(spacing:0){
            Button {store.logUse(p.id)} label:{
                VStack(spacing:0){
                    HangingPiece(kind:p.kind,pulse:c.isPreview ? nil:store.pulses[p.id]).frame(width:146,height:146)
                    Rectangle().fill(gold).frame(width:2,height:9)
                    VStack(spacing:4){
                        Circle().fill(ink).frame(width:7,height:7).overlay(Circle().stroke(rust,lineWidth:2))
                        Text(p.name).font(.system(size:15,weight:.semibold)).lineLimit(1)
                        Falling(value:p.value).font(.system(size:33,weight:.bold,design:.serif)).minimumScaleFactor(0.4).foregroundStyle(rust)
                        Text(p.uses==1 ? "per use · 1 use":"per use · \(p.uses) uses").font(.system(size:12))
                        Capsule().fill(ink.opacity(0.16))
                            .overlay(alignment:.leading) {
                                Capsule().fill(rust).frame(width:124*p.progress)
                                    .animation(reduce ? nil:.easeOut(duration:0.42),value:p.progress)
                            }.frame(width:124,height:5).padding(.vertical,2)
                            .accessibilityLabel("Target progress")
                            .accessibilityValue(p.progress.formatted(.percent))
                        Text("Under "+money(p.goal)).font(.system(size:12,weight:.medium))
                        Text(p.remaining==0 ? "Target met":p.remaining==1 ? "1 more use":"\(p.remaining) more uses").font(.system(size:12,weight:.bold))
                        Text(p.stale(now) ? "Unused 90+ days":p.last == nil ? "No uses yet":"Last worn "+(p.last?.date.formatted(.dateTime.locale(Locale(identifier:"en_US")).month().day()) ?? "")).foregroundStyle(p.stale(now) ? rust:ink).font(.system(size:11,weight:.semibold))
                    }.lineLimit(1).minimumScaleFactor(0.83).padding(.horizontal,6).frame(width:158,height:186).foregroundStyle(ink).background(Tag())
                }
            }.buttonStyle(.plain)
            HStack {
                Button("Edit"){store.change{$0.draft=Draft(p)}}.buttonStyle(Leather(bright:false))
                Button("+ Use"){store.logUse(p.id)}
            }.padding(.top,9)
        }.frame(width:158)
    }
}
struct Editor:View {
    @State var picking=false
    @Binding var draft:Draft
    let old:Piece?
    @ObservedObject var store:Closet
    var done:()->Void
    var body:some View {
        let item=draft.piece(old)
        VStack(spacing:10){
            HStack {
                ForEach(0..<3){i in
                    Button{draft.kind=i} label:{
                        Outfit(kind:i).frame(width:80,height:80).background(draft.kind==i ? gold.opacity(0.25):.clear,in:RoundedRectangle(cornerRadius:9))
                    }.buttonStyle(.plain).accessibilityLabel(["Coat","Shoes","Knit"][i])
                }
            }
            if picking {
                PaperCalendar(selected:$draft.bought,close:{picking=false})
            } else {
            VStack(spacing:10){
                field("Item name",$draft.name,"Name")
                HStack{
                    field("Price",$draft.price,"Required")
                    field("Repairs",$draft.repair,"0")
                }
                HStack{
                    field("Resale",$draft.resale,"0")
                    field("Under",$draft.goal,"Per use")
                }
                HStack {
                    Text("Bought")
                    Button(draft.bought.date.formatted(.dateTime.locale(Locale(identifier:"en_US")).month().day().year())){picking=true}
                    Spacer()
                    Text("Use one currency throughout").font(.caption)
                }
                let error = draft.inputError(old)
                Text(error ?? (item.map { "Net cost  " + money($0.net) } ?? "Enter a name, price and positive target. Use up to two decimal places."))
                    .font(.caption).foregroundStyle(error == nil ? ink.opacity(0.8):rust)
                HStack{
                    Button("Cancel"){store.change{$0.draft=nil}}.buttonStyle(Leather(bright:false))
                    Spacer()
                    Button("Save item"){
                        guard let p=item else{return}
                        store.change{b in
                            if let i=b.items.firstIndex(where:{$0.id==p.id}){b.items[i]=p}
                            else {b.items.insert(p,at:0);b.undo=nil}
                            b.draft=nil
                        };done()
                    }.disabled(item==nil).opacity(item==nil ? 0.45:1).keyboardShortcut(.defaultAction)
                }
            }.padding(18).foregroundStyle(ink).background(Tag()).environment(\.colorScheme,.light)
            }
        }.font(.system(size:13,weight:.semibold))
    }
    func field(_ label:String,_ value:Binding<String>,_ hint:String)->some View {
        HStack {
            Text(label).frame(width:69,alignment:.leading)
            TextField(hint,text:value).textFieldStyle(.plain).padding(8).background(.white.opacity(0.6),in:RoundedRectangle(cornerRadius:6)).tint(rust)
        }
    }
}
struct PaperCalendar:View {
    @Binding var selected:Day
    let close:()->Void
    @State var offset=0
    var month:Date {
        let start=calendar.date(from:DateComponents(year:selected.y,month:selected.m,day:1)) ?? Date()
        return calendar.date(byAdding:.month,value:offset,to:start) ?? start
    }
    var body:some View {
        let pad=calendar.component(.weekday,from:month)-1
        let count=calendar.range(of:.day,in:.month,for:month)?.count ?? 0
        VStack(spacing:6){
            HStack {
                shift(-12,"«");shift(-1,"‹")
                Text(month.formatted(.dateTime.locale(Locale(identifier:"en_US")).month(.wide).year())).frame(width:155)
                shift(1,"›");shift(12,"»")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(48)),count:7),spacing:3){
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self){Text($0).foregroundStyle(rust)}
                ForEach(0..<42,id:\.self){i in
                    if i>=pad && i<pad+count,let day=calendar.date(byAdding:.day,value:i-pad,to:month){
                        Button {selected=Day(day);close()} label:{
                            Text(String(i-pad+1)).frame(width:42,height:26).background(selected==Day(day) ? gold:ivory,in:RoundedRectangle(cornerRadius:5))
                        }.buttonStyle(.plain).disabled(day>Date()).opacity(day>Date() ? 0.35:1)
                    } else {Color.clear.frame(height:26)}
                }
            }
            Button("Back",action:close).buttonStyle(Leather(bright:false))
        }.padding(14).foregroundStyle(ink).background(Tag())
    }
    func shift(_ delta:Int,_ title:String)->some View {
        let next=calendar.date(byAdding:.month,value:delta,to:month) ?? month
        return Button(title){offset+=delta}.disabled(next>Date() || Day(next).y<1).opacity(next>Date() ? 0.4:1)
    }
}
