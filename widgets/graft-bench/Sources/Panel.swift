import SwiftUI
import DockMagicKit

struct Panel:View {
    let c:PopupContext
    @ObservedObject var model = Bench.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var page = "Labels"
    @State var group = "Method"
    @State var inserted:UUID?
    @State var slide:CGFloat = 0
    @State var tie:CGFloat = 1
    var book:Book { c.isPreview ? (c.previewState == .empty ? Book():Book.example(Date())) : model.book }
    var draft:Graft {book.draft ?? Graft()}
    var tab:String { c.previewExample ?? page }
    var today:Int {model.today}
    func field<T>(_ path:WritableKeyPath<Graft,T>)->Binding<T>{
        Binding(get:{draft[keyPath:path]},set:{ value in
            var b = book
            var g = draft
            g[keyPath:path] = value
            b.draft = g
            _ = model.save(b)
        })
    }
    func primary(_ title:String,_ action:@escaping ()->Void)->some View {
        Button(action:action){
            Text(title).font(.system(size:14,weight:.semibold)).padding(.horizontal,16).frame(height:34).background(pine,in:RoundedRectangle(cornerRadius:7)).foregroundStyle(.white)
        }.buttonStyle(.plain)
    }
    var body:some View {
        VStack(spacing:12){
            HStack(spacing:8){
                Sprig().frame(width:51,height:51)
                VStack(alignment:.leading,spacing:1){
                    Text("Graft Bench").font(.system(size:26,weight:.bold,design:.serif))
                    if (c.isPreview ? c.previewState == .failed || c.previewState == .loading : model.unreadable || model.loading) {
                        Text("Orchard records")
                    } else {
                        let age = book.oldest(today)
                        Text(book.waiting.isEmpty ? "No grafts waiting" : "\(book.waiting.count) waiting  ·  Oldest \(age) " + (age == 1 ? "day":"days"))
                    }
                }.font(.system(size:13,weight:.medium))
                Spacer()
            }
            if c.isPreview ? c.previewState == .failed : model.unreadable {
                message("Can’t read your labels","Stored records have been left untouched.")
                Button("Try again"){model.reload()}
            } else if c.isPreview ? c.previewState == .loading : model.loading {
                message("Opening the bench","Reading saved labels…")
            } else {
                HStack(spacing:3){
                    ForEach(["Labels","Take rates","New label"],id:\.self){ p in
                        Button {
                            page = p
                        } label:{
                            Text(p).font(.system(size:14,weight:.semibold)).frame(maxWidth:.infinity).frame(height:31).background(tab == p ? pine:.clear,in:RoundedRectangle(cornerRadius:6)).foregroundStyle(tab == p ? .white:graphite)
                        }.buttonStyle(.plain)
                    }
                }.padding(3).background(.white.opacity(0.59),in:RoundedRectangle(cornerRadius:8))
                if !model.warning.isEmpty { HStack { Text(model.warning); Button("Retry"){_ = model.save(book)} }.foregroundStyle(rust) }
                if tab == "New label" {form}
                else if tab == "Take rates" {rates}
                else if book.labels.isEmpty {
                    message("Make your first label","Write down what you joined. In three weeks,\ncheck here for swelling buds.")
                    primary(book.draft == nil ? "Make a label":"Finish draft"){page = "New label"}
                } else {
                    ScrollView {
                        LazyVStack(spacing:13){
                            ForEach(book.labels.sorted{priority($0) < priority($1)}) { g in
                                row(g)
                            }
                        }.padding(.vertical,5).padding(.leading,13).padding(.trailing,5)
                    }
                }
            }
            Spacer(minLength:0)
        }.padding(16).frame(width:444,height:482).foregroundStyle(graphite).background(Wood()).environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en_US"))
        .onAppear{
            model.today = Day.key(Date())
            if book.draft != nil { page = "New label" }
        }
    }
    func message(_ title:String,_ detail:String)->some View {
        VStack(spacing:8){
            Sprig().frame(width:85,height:85)
            Text(title).font(pencil(23))
            Text(detail).multilineTextAlignment(.center).font(.system(size:14))
        }.padding(24).frame(maxWidth:.infinity).background(Zinc()).padding(.leading,12).padding(.top,14)
    }
    func stamp(_ title:String, selected:Bool, ink:Color = pine, action:@escaping ()->Void)->some View {
        Button(action:action) {
            Text(title).font(pencil(14)).lineLimit(1)
                .foregroundStyle(selected ? .white : ink)
                .padding(.horizontal,9).frame(height:27)
                .frame(maxWidth:.infinity)
                .background(selected ? ink : .clear,in:RoundedRectangle(cornerRadius:4))
                .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(ink.opacity(0.7),lineWidth:1.2))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected:[])
    }
    var form:some View {
        VStack(alignment:.leading,spacing:12){
            ForEach(["Variety","Rootstock"],id:\.self){ title in
                VStack(alignment:.leading,spacing:2){
                    Text(title).bold()
                    TextField(title == "Variety" ? "Fruit variety":"Rootstock name",text:field(title == "Variety" ? \.variety : \.stock)).textFieldStyle(.plain).font(pencil(17)).padding(.vertical,3).overlay(alignment:.bottom){Rectangle().fill(graphite.opacity(0.55)).frame(height:1)}
                }
            }
            HStack(spacing:7){
                ForEach(Method.allCases,id:\.self){ m in
                    stamp(m.rawValue,selected:draft.method == m){ field(\.method).wrappedValue = m }
                        .frame(width:m == .whip ? 148:nil)
                }
            }.accessibilityLabel("Method")
            DatePicker("Graft date",selection:Binding(get:{Day.date(draft.day) ?? Date()},set:{field(\.day).wrappedValue = Day.key($0)}),in:(Day.date(10000101) ?? Date())...Date(),displayedComponents:.date)
            Text(draft.ready(today) ? "Check buds on " + Day.label(draft.day,adding:21) : "Enter both names, up to 48 characters each.").font(.system(size:13))
            HStack{
                Button("Clear draft"){var b = book; b.draft = nil; _ = model.save(b)}.buttonStyle(.plain).underline().disabled(book.draft == nil)
                Spacer()
                Button {
                    var b = book
                    guard b.add(Day.key(Date())), model.save(b) else {return}
                    inserted = b.labels.first?.id
                    page = "Labels"
                    slide = reduce ? 0 : -360
                    tie = reduce ? 1 : 0
                } label: {
                    let ready = draft.ready(today)
                    Label("Tie on label",systemImage:ready ? "checkmark.circle.fill":"lock.fill")
                        .font(.system(size:14,weight:.bold))
                        .foregroundStyle(ready ? .white:graphite.opacity(0.72))
                        .padding(.horizontal,16).frame(height:34)
                        .background(ready ? pine:graphite.opacity(0.08),in:RoundedRectangle(cornerRadius:6))
                        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(ready ? pine:graphite.opacity(0.5),style:StrokeStyle(lineWidth:1,dash:[4,3])))
                }.buttonStyle(.plain).disabled(!draft.ready(today))
            }
        }.padding(18).padding(.leading,15).background(Zinc()).padding(.leading,12)
    }
    func priority(_ g:Graft)->Int { g.id == inserted ? 0 : g.due(today) ? 1 : g.outcome == .waiting ? 2:3 }
    func row(_ g:Graft)->some View {
        let new = inserted == g.id
        return VStack(alignment:.leading,spacing:4){
            Text(g.variety + " on " + g.stock).font(pencil(18)).fixedSize(horizontal:false,vertical:true)
            Text(g.method.rawValue + "  ·  " + Day.label(g.day)).font(.system(size:13))
            if g.outcome == .waiting {
                Text(g.due(today) ? "Check for swelling buds" : "Check buds on " + Day.label(g.day,adding:21)).font(.system(size:13,weight:.bold)).foregroundStyle(g.due(today) ? rust:pine)
            }
            HStack(spacing:8) {
                ForEach(Outcome.allCases,id:\.self){ v in
                    stamp(v.rawValue,selected:g.outcome == v,ink:v == .failed ? rust:v == .waiting ? graphite:pine){
                        var b = book
                        if let i = b.labels.firstIndex(where:{$0.id == g.id}) {
                            b.labels[i].outcome = v
                            _ = model.save(b)
                        }
                    }
                }
            }.padding(.top,4)
        }.padding(12).padding(.leading,22).background(Zinc(tie:new ? tie:1)).offset(x:new ? slide:0)
        .onAppear{
            if new && !reduce {
                withAnimation(.easeOut(duration:0.29)){slide = 0}
                withAnimation(.easeInOut(duration:0.35).delay(0.26)){tie = 1}
            }
        }
    }
    var rates:some View {
        VStack(spacing:12){
            HStack(spacing:8) {
                ForEach(["Method","Rootstock","Variety"],id:\.self){ name in
                    stamp(name,selected:group == name){group = name}
                }
            }.padding(9).padding(.leading,24).background(Zinc()).padding(.leading,13).padding(.trailing,4)
            Text("Taken ÷ (taken + failed)  ·  Waiting excluded").font(.system(size:13))
            ScrollView {
                VStack(spacing:10){
                    if book.labels.isEmpty {Text("Make your first label to start tracking results.")}
                    ForEach(book.rates(group == "Method" ? \.method.rawValue : group == "Variety" ? \.variety : \.stock),id:\.0){ name,r in
                        HStack{
                            Text(name).font(pencil(17))
                            Spacer()
                            if r.total > 0 { Text("\(r.taken) of \(r.total)").fixedSize() }
                            Text(r.percent).bold().foregroundStyle(pine).fixedSize()
                        }.padding(10).padding(.leading,24).background(Zinc()).padding(.leading,13).padding(.trailing,4)
                    }
                }.padding(.vertical,4)
            }
        }
    }
}
