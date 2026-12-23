import DockMagicKit
import SwiftUI

struct Stamp:ButtonStyle {
    var selected = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.serif))
            .padding(.horizontal,10).frame(minHeight:28)
            .foregroundStyle(selected ? paper:pine)
            .background(RoundedRectangle(cornerRadius:5).fill(selected ? pine:paper.opacity(0.65))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(ink.opacity(0.24))))
            .opacity(configuration.isPressed ? 0.55:1)
    }
}
struct Page:View {
    let c:PopupContext
    @ObservedObject var book = Book.shared
    @State var tab = "Batch"
    @State var first:UUID?
    @State var second:UUID?
    @State var deleteID:UUID?
    @State var extraID:UUID?
    var ledger:Ledger { book.display(c.isPreview,c.previewState,c.previewExample).0 }
    var activeTab:String { c.previewExample ?? tab }
    func change(_ action:(inout Ledger)->Void){
        var b = ledger
        action(&b)
        book.update(b)
        deleteID = nil
        extraID = nil
    }
    func edit(_ action:(inout Recipe)->Void, reset:Bool = true) {
        guard var r = ledger.active else { return }
        if reset { r.revise(action) }
        else { action(&r) }
        r.edited = Date()
        change{$0.put(r)}
    }
    func field(_ hint:String,_ key:WritableKeyPath<Recipe,String>)->some View {
        entry(hint,Binding(get:{ ledger.active?[keyPath:key] ?? "" },set:{ v in edit({$0[keyPath:key] = v},reset:key != \.name) }))
    }
    func entry(_ hint:String,_ value:Binding<String>)->some View {
        TextField(hint,text:value).textFieldStyle(.plain).accessibilityLabel(hint)
            .padding(.horizontal,8).frame(height:28).background(paper.opacity(0.85))
            .overlay(alignment:.bottom){Rectangle().fill(rust.opacity(0.55)).frame(height:1)}
    }
    func start(_ r:Recipe) { change{$0.put(r)}; tab = "Batch" }
    var body:some View {
        let (b,state) = book.display(c.isPreview,c.previewState,c.previewExample)
        let r = b.active
        let m = r?.mix
        VStack(spacing:0) {
            HStack(spacing:16) {
                Balance(reading:ScaleReading(r)).frame(width:164,height:114)
                VStack(alignment:.leading,spacing:6) {
                    Text("Dough Ratios").font(.system(size:27,weight:.bold,design:.serif))
                    if let m {
                        HStack(spacing:18) {
                            metric("True hydration",m.label)
                            metric("Total flour",number(m.flour)+" g")
                        }
                    } else {
                        Text(state.isEmpty ? (r == nil ? "Baker’s formula ledger":"Complete the batch to level the scale.") : state).foregroundStyle(gold)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,18).padding(.vertical,6).foregroundStyle(paper).background(Linen())
            Rectangle().fill(gold.gradient).frame(height:3)
            if state.isEmpty {
                HStack {
                    ForEach(["Batch","Formulas","Compare"],id:\.self){ t in
                        Button(t){tab = t; deleteID = nil; extraID = nil}.buttonStyle(Stamp(selected:activeTab == t))
                    }
                    Spacer()
                    Button("+ New loaf"){start(Recipe())}
                }.padding(.horizontal,18).padding(.vertical,12)
                if !book.warning.isEmpty { Button(book.warning){book.update(book.data)} }
                if activeTab == "Compare" { compare(b) }
                else if activeTab == "Formulas" { library(b) }
                else if let r { editor(r) }
                else { welcome(b.recipes.isEmpty ? "Your first loaf":"Ready for another bake?",b.recipes.isEmpty ? "Name a formula and enter the dough weight and percentages. Your ledger saves as you type.":"Open a saved formula or start a fresh batch.") {
                    if !b.recipes.isEmpty { Button("Open formulas"){tab = "Formulas"} }
                    Button("Start a batch"){start(Recipe())}.buttonStyle(Stamp(selected:true))
                } }
            } else {
                welcome(state == "Opening" ? "Opening your ledger":"Couldn’t read your ledger","Your saved formulas stay on this Mac.") {
                    if state != "Opening" { Button("Try again"){Task{await book.load()}} }
                }
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        .foregroundStyle(ink).font(.system(size:14,design:.serif)).buttonStyle(Stamp())
        .background(Linen(dark:false)).environment(\.colorScheme,.light).tint(pine)
    }
    func metric(_ title:String,_ value:String)->some View {
        VStack(alignment:.leading,spacing:1){
            Text(value).font(.system(size:22,weight:.bold,design:.serif)).foregroundStyle(gold).lineLimit(1).minimumScaleFactor(0.65)
            Text(title).font(.system(size:12,weight:.medium))
        }
    }
    func welcome<A:View>(_ title:String,_ detail:String,@ViewBuilder actions:()->A)->some View {
        VStack(spacing:16){
            Spacer()
            Text("❧").font(.system(size:50)).foregroundStyle(rust)
            Text(title).font(.system(size:24,weight:.bold,design:.serif))
            Text(detail).multilineTextAlignment(.center).frame(width:310)
            HStack { actions() }
            Spacer()
        }.frame(maxWidth:.infinity).padding(16)
        .overlay(Rectangle().strokeBorder(rust.opacity(0.45),style:StrokeStyle(lineWidth:1,dash:[5,3]))).padding(18)
    }
    func extraField(_ id:UUID,_ key:WritableKeyPath<Extra,String>)->some View {
        entry(key == \.name ? "Ingredient":"Percent",Binding(get:{
            ledger.active?.additions.first{$0.id == id}?[keyPath:key] ?? ""
        },set:{ v in edit { r in
            if let i = r.additions.firstIndex(where:{$0.id == id}) { r.extras?[i][keyPath:key] = v }
        }}))
    }
    func editor(_ r:Recipe)->some View {
        let m = r.mix
        let names = r.rows
        let weights = r.rowWeights
        return VStack(spacing:8) {
            HStack {
                VStack(alignment:.leading){Text("Name · autosaved");field("Loaf name",\.name)}
                VStack(alignment:.leading){Text("Loaves");field("Count",\.count)}.frame(width:66)
                VStack(alignment:.leading){Text("Grams each");field("Weight",\.weight)}.frame(width:94)
                VStack(alignment:.leading){Text("Starter hydration %");field("Hydration",\.strength)}.frame(width:118)
            }.font(.system(size:12,weight:.medium))
            HStack {
                Text("Weigh   /   Ingredient")
                Spacer()
                Text("Baker’s %").frame(width:74)
                Text("Grams").frame(width:100,alignment:.trailing)
                Spacer().frame(width:36)
            }.font(.system(size:12,weight:.bold)).foregroundStyle(rust)
            ScrollView {
                VStack(spacing:0){
                    ForEach(names.indices,id:\.self) { i in
                        let n = names[i]
                        let done = r.ticks?.contains(n) == true
                        let extra = i >= 4 ? r.additions[i-4]:nil
                        HStack(spacing:8) {
                            Button { edit({ item in
                                var set = item.ticks ?? []
                                if done { set.remove(n) } else { set.insert(n) }
                                item.ticks = set
                            },reset:false) } label:{
                                Image(systemName:done ? "checkmark.square.fill":"square").font(.system(size:19)).foregroundStyle(pine).frame(width:26,height:28)
                            }.buttonStyle(.plain).disabled(m == nil || extra?.blank == true).accessibilityLabel((done ? "Uncheck ":"Weigh ")+n)
                            if let extra { extraField(extra.id,\.name) }
                            else { Text(n).strikethrough(done); Spacer() }
                            Group {
                                if let extra { extraField(extra.id,\.percent) }
                                else if i == 0 { Text("100") }
                                else { field(n+" percent",i == 1 ? \.water:i == 2 ? \.salt:\.starter) }
                            }.frame(width:74)
                            Text(weights[n].map(number) ?? "—").bold().monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).frame(width:100,alignment:.trailing)
                            Group {
                                if let extra { Button("×"){extraID = extra.id}.accessibilityLabel("Remove "+n) }
                                else { Color.clear }
                            }.frame(width:36,height:28)
                        }.frame(height:37).background(done ? pine.opacity(0.09):.clear)
                        Divider()
                        if let extra, extraID == extra.id {
                            HStack { Button("Delete ingredient"){edit{$0.extras?.removeAll{$0.id == extra.id}}};Button("Cancel"){extraID = nil} }
                        }
                    }
                    HStack{
                        Button("+ Ingredient"){edit{$0.extras = $0.additions+[Extra()]}}
                        Spacer()
                        Text(m.map{number($0.total)+" g dough"} ?? "Incomplete").bold()
                    }.padding(.vertical,6)
                }
            }
            if let m {
                HStack {
                    Text("Total water  "+number(m.water)+" g")
                    Spacer()
                    Text("Weighed  "+String(r.ticks?.intersection(Set(names)).count ?? 0)+" of "+String(r.names.count))
                }.foregroundStyle(pine).bold()
            }
            if let issue = r.issue { Text(issue).foregroundStyle(rust) }
            else { Text("Flour is 100%. Totals include starter flour and water.").font(.system(size:12)) }
            HStack {
                Button("Clear ticks"){edit({$0.ticks = []; $0.pendingWeights = nil},reset:false)}.disabled(r.ticks?.isEmpty != false)
                Spacer()
                if m != nil { Button("Finish batch"){change{ b in var finished = r; finished.ticks = []; b.put(finished); b.current = nil }}.buttonStyle(Stamp(selected:true)) }
            }
        }.padding(.horizontal,18).padding(.bottom,16)
    }
    func library(_ b:Ledger)->some View {
        ScrollView {
            if b.recipes.isEmpty { welcome("No saved formulas","Start a batch to add your first formula."){Button("Start a batch"){start(Recipe())}}.frame(height:390) }
            ForEach(b.recipes){ r in
                HStack {
                    VStack(alignment:.leading){
                        Text(r.title).bold()
                        Text(r.mix.map{$0.label+" hydration"} ?? "Incomplete").foregroundStyle(rust)
                    }
                    Spacer()
                    if deleteID == r.id {
                        Button("Confirm deletion"){change{$0.remove(r.id)}}
                        Button("Cancel"){deleteID = nil}
                    } else {
                        Button("Edit"){start(r)}
                        Button("Copy"){var copy = r; copy.id = UUID(); copy.name = r.title+" copy"; copy.ticks = []; copy.pendingWeights = nil; start(copy)}
                        Button("Delete"){deleteID = r.id}
                    }
                }.padding(.vertical,6)
                Divider()
            }
        }.padding(.horizontal,18)
    }
    func compare(_ b:Ledger)->some View {
        let list = b.recipes.filter{$0.mix != nil}
        let a = list.first{$0.id == first} ?? list.first
        let d = list.first{$0.id == second && $0.id != a?.id} ?? list.first{$0.id != a?.id}
        return ScrollView {
            if let a,let d,let x = a.mix,let y = d.mix {
                ForEach(list){ r in
                    HStack {
                        Text(r.title)
                        Spacer()
                        Button("Left"){first = r.id; if r.id == d.id {second = a.id}}.buttonStyle(Stamp(selected:r.id == a.id))
                        Button("Right"){second = r.id; if r.id == a.id {first = d.id}}.buttonStyle(Stamp(selected:r.id == d.id))
                    }
                }
                line("Formula",a.title,d.title)
                line("True hydration",x.label,y.label)
                line("Total flour",number(x.flour)+" g",number(y.flour)+" g")
                line("Batch",a.count+" × "+a.weight+" g",d.count+" × "+d.weight+" g")
                line("Starter hydration",a.strength+"%",d.strength+"%")
                ForEach(a.names+d.names.filter{!a.names.contains($0)},id:\.self){ n in
                    line(n,portion(a,x,n),portion(d,y,n))
                }
            } else { welcome("Compare two loaves","Complete two formulas to see percentages and weights side by side."){Button("View formulas"){tab = "Formulas"}}.frame(height:390) }
        }.padding(.horizontal,18)
    }
    func portion(_ r:Recipe,_ m:Mix,_ n:String)->String {
        guard let i = r.names.firstIndex(of:n) else { return "—" }
        return r.ratios[i]+"% · "+number(m.grams[i])+" g"
    }
    func line(_ label:String,_ a:String,_ b:String)->some View {
        VStack {
            HStack { Text(label).foregroundStyle(rust).frame(width:122,alignment:.leading)
                Text(a).frame(maxWidth:.infinity);Text(b).frame(maxWidth:.infinity) }.padding(.vertical,3)
            Divider()
        }
    }
}
