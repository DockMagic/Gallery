import DockMagicKit
import SwiftUI

struct Stamp:ButtonStyle {
    var solid = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.serif))
            .padding(.horizontal,12).frame(height:31)
            .foregroundStyle(solid ? paper : pine)
            .background(RoundedRectangle(cornerRadius:6).fill(solid ? pine : paper)
                .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(Color(0xa27440).opacity(0.65))))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
struct DateSheet:View {
    let selected:Int
    let pick:(Int)->Void
    @State var offset = 0
    var body:some View {
        let cal = Day.utc
        let first = cal.dateInterval(of:.month,for:Day.date(selected))?.start ?? Day.date(selected)
        let month = cal.date(byAdding:.month,value:offset,to:first) ?? first
        let start = Day.number(month,zone:cal.timeZone)
        let lead = cal.component(.weekday,from:month)-1
        let length = cal.range(of:.day,in:.month,for:month)?.count ?? 30
        VStack(spacing:12) {
            HStack {
                Button("‹"){offset -= 1}.disabled(start <= -73000)
                Spacer()
                Text(Day.label(start,"MMMM yyyy")).font(.system(size:21,design:.serif))
                Spacer()
                Button("›"){offset += 1}.disabled(start+length > 290000)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7)) {
                ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self){ Text($0).bold() }
                ForEach(0..<42,id:\.self){ i in
                    let d = i-lead
                    if d >= 0 && d < length && Book.absSafe(start+d) {
                        Button {pick(start+d)} label:{
                            Text(String(d+1)).frame(width:34,height:30)
                                .foregroundStyle(start+d == selected ? paper : pine)
                                .background(Capsule().fill(start+d == selected ? pine : .clear))
                        }.buttonStyle(.plain)
                    } else { Color.clear.frame(height:30) }
                }
            }
            HStack { Button("Today"){pick(Day.number())}; Button("Cancel"){pick(selected)} }
        }.padding(20).frame(width:354).background(paper,in:RoundedRectangle(cornerRadius:14))
    }
}
struct RecipeCard:View {
    let c:PopupContext
    @ObservedObject var store = Ledger.shared
    @State private var calendar = false
    @State private var confirm:UUID?
    @State private var discard = false
    var body:some View {
        let (book,state) = store.snapshot(c.isPreview,c.previewState,c.previewExample)
        let next = book.draft ?? book.active.first
        ZStack {
            LinearGradient(colors:[Color(0xfff6df),Color(0xf5dfb7)],startPoint:.top,endPoint:.bottom)
            VStack(spacing:0) {
                HStack {
                    VStack(alignment:.leading,spacing:5) {
                        Text("POUR NOTES").tracking(3).font(.system(size:12,weight:.bold,design:.serif)).foregroundStyle(gold)
                        Text(book.draft != nil ? "Pour recipe" : next?.name ?? "Candle journal")
                            .font(.system(size:29,weight:.semibold,design:.serif)).lineLimit(1)
                        if let p = next, p.problem == nil {
                            Text("Cure · \(Day.label(p.due))   /   \(p.status(store.today))")
                        } else { Text("Soy wax  ·  Batch records") }
                    }.foregroundStyle(paper)
                    Spacer(minLength:4)
                    Shelf(pour:next?.problem == nil ? next : nil,today:store.today,slots:3)
                        .frame(width:186,height:91)
                }.padding(.horizontal,21).frame(height:111).background(Velvet())
                Rectangle().fill(Color(0xc38a43)).frame(height:3)
                if store.unsaved && !c.isPreview {
                    HStack { Text("Not saved. Check storage space.").bold(); Button("Retry"){store.save()} }.padding(4)
                }
                if let p = book.draft {
                    ScrollView { form(p,editing:book.items.contains{$0.id == p.id}).padding(18) }
                } else if book.items.isEmpty {
                    welcome(state)
                } else {
                    HStack {
                        heading("Pour log")
                        Spacer()
                        Button("New pour"){newPour(book)}.buttonStyle(Stamp(solid:true))
                    }.padding(18)
                    ScrollView {
                        LazyVStack(spacing:12) {
                            ForEach(book.active + book.items.filter{$0.finished == true}) { p in
                                entry(p)
                            }
                        }.padding(.horizontal,18).padding(.bottom,18)
                    }
                }
            }
            if calendar, let p = book.draft {
                ink.opacity(0.55).onTapGesture {calendar = false}
                DateSheet(selected:p.poured) { d in
                    store.change{$0.draft?.poured = d}
                    calendar = false
                }
            }
        }.font(.system(size:13,design:.serif)).foregroundStyle(ink).tint(pine).buttonStyle(Stamp())
        .environment(\.colorScheme,.light)
        .task { if !c.isPreview {store.today = Day.number(); await store.load()} }
    }
    func newPour(_ book:Book) {
        var p = Pour()
        for key in ["factor","spill","days","wax","oil","jar","wickPrice"] {
            if let s = book.items.first?.fields[key] {p[key] = s}
        }
        confirm = nil
        store.change{$0.draft = p}
    }
    func welcome(_ state:String)->some View {
        VStack(spacing:17) {
            Spacer()
            Glass(lit:false,volume:360).frame(width:125,height:148)
            Text(state.isEmpty ? "Your first pour" : state == "Opening" ? "Opening the journal" : "Journal unavailable")
                .font(.system(size:24,weight:.semibold,design:.serif))
            Text(state.isEmpty ? "Weigh out wax and fragrance, price each candle,\nand keep track of its cure." : state == "Opening" ? "Reading saved pours on this Mac." : "The saved journal couldn’t be read.\nYour records haven’t been overwritten.").multilineTextAlignment(.center)
            if state != "Opening" {
                Button(state.isEmpty ? "Plan a pour" : "Try again") {
                    if state.isEmpty {newPour(Book())} else {Task { await store.load() }}
                }.buttonStyle(Stamp(solid:true))
            }
            Spacer()
        }.frame(maxWidth:.infinity).overlay(RoundedRectangle(cornerRadius:10).stroke(Color(0xb58e5c))).padding(18)
    }
    func heading(_ s:String)->some View {
        HStack {Text(s).font(.system(size:18,weight:.semibold,design:.serif)).foregroundStyle(pine); Rectangle().fill(Color(0xb58e5c)).frame(height:1)}
    }
    func entry(_ p:Pour)->some View {
        let done = p.finished == true
        return VStack(alignment:.leading,spacing:6) {
            HStack {
                Text(p.name).font(.system(size:19,weight:.bold,design:.serif)).textSelection(.enabled)
                Spacer()
                Text(done ? "Finished" : p.status(store.today)).bold().foregroundStyle(pine).fixedSize()
            }
            Text("Poured \(Day.label(p.poured))  ·  Cure \(Day.label(p.due))")
            Text("\(p.count) jars × \(roundedText(p.number("ml") ?? 0)) ml  ·  Wick \(p["wick"].isEmpty ? "unspecified" : p["wick"])")
            if let m = p.mix { totals(m) }
            if let warning = p.warning { Text(warning).foregroundStyle(Color(0x963308)) }
            if !p["notes"].isEmpty { Text(p["notes"]).italic().textSelection(.enabled) }
            HStack {
                if confirm == p.id {
                    Text("Delete this pour?")
                    Button("Cancel"){confirm = nil}
                    Button("Delete pour"){store.change{$0.items.removeAll{$0.id == p.id}};confirm = nil}
                } else {
                    Button("Edit"){confirm = nil;store.change{$0.draft = p}}
                    Button(done ? "Reopen" : "Finish"){store.change{b in
                        if let i = b.items.firstIndex(where:{$0.id == p.id}) { b.items[i].finished = !done }
                    }}
                    Spacer()
                    Button("Delete"){confirm = p.id}
                }
            }
        }.padding(12).background(.white.opacity(0.34),in:RoundedRectangle(cornerRadius:9))
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(Color(0xb9915d)))
    }
    func totals(_ m:Mix)->some View {
        ViewThatFits(in:.horizontal) {
            HStack(spacing:14){amounts(m)}.fixedSize()
            VStack(alignment:.leading){amounts(m)}
        }.font(.system(size:14,weight:.semibold,design:.serif)).monospacedDigit().foregroundStyle(pine)
    }
    @ViewBuilder func amounts(_ m:Mix)->some View {
        Text("Wax \(roundedText(m.wax)) g")
        Text("Fragrance \(roundedText(m.oil)) g")
        Text(m.cost.map{"Each " + roundedText($0,money:true)} ?? "Add prices for cost")
    }
    func field(_ p:Pour,_ key:String,_ label:String,_ hint:String = "")->some View {
        VStack(alignment:.leading,spacing:3) {
            Text(label).fontWeight(.semibold)
            TextField(hint,text:Binding(get:{p[key]},set:{v in store.change{$0.draft?[key] = v}}),axis:key == "notes" || key == "name" ? .vertical : .horizontal)
                .textFieldStyle(.plain).padding(6).background(Color(0xfffaec),in:RoundedRectangle(cornerRadius:5))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(Color(0xb99867)))
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    func form(_ p:Pour,editing:Bool)->some View {
        VStack(alignment:.leading,spacing:10) {
            HStack(alignment:.top) {
                field(p,"name","Batch name","Scent or batch name")
                VStack(alignment:.leading,spacing:3){ Text("Pour date").bold(); Button(Day.label(p.poured)){calendar = true} }
                field(p,"days","Cure days").frame(width:84)
            }
            HStack {
                field(p,"count","Jars")
                field(p,"ml","ml per jar")
                field(p,"factor","Blend g/ml")
                field(p,"spill","Spill %")
            }
            HStack {
                field(p,"load","Load % of wax")
                field(p,"waxMax","Wax limit %")
                field(p,"oilMax","Fragrance limit %")
            }
            Text(p.warning ?? "Within both label limits.").foregroundStyle(p.warning == nil ? pine : Color(0x922f09)).bold()
            heading("Prices in one currency")
            HStack {
                field(p,"wax","Wax / kg")
                field(p,"oil","Fragrance / kg")
                field(p,"jar","Jar each")
                field(p,"wickPrice","Wick each")
            }
            Group {
                if let mix = p.mix { totals(mix) }
                else { Text(p.problem ?? "Check quantities").bold() }
            }.padding(10).frame(maxWidth:.infinity,alignment:.leading).background(Color(0xe2d6ad),in:RoundedRectangle(cornerRadius:6))
            HStack(alignment:.top) {
                field(p,"wick","Wick size").frame(width:115)
                field(p,"notes","Burn notes","Flame, melt pool, scent…")
            }
            HStack {
                if discard {
                    Text("Discard draft?")
                    Button("Keep editing"){discard = false}
                    Button("Discard"){store.change{$0.draft = nil};discard = false}
                } else {
                    Button("Cancel"){discard = true}
                    Spacer()
                    if p.name.isEmpty { Text("Name your batch to save.") }
                    Button(editing ? "Save changes" : "Log pour"){store.change{$0.commit()}}
                        .buttonStyle(Stamp(solid:true)).disabled(p.problem != nil || p.name.isEmpty)
                        .opacity(p.problem != nil || p.name.isEmpty ? 0.5 : 1)
                }
            }
            Text("Use a point or comma for decimals, without thousands separators. Enter both limits as percentages of wax weight. Prices include no labour.").font(.system(size:12))
        }
    }
}
