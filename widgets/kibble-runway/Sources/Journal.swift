import DockMagicKit
import SwiftUI

struct Stamp: ButtonStyle {
    var primary = false
    func makeBody(configuration c:Configuration) -> some View {
        c.label.font(.system(size:13,weight:.bold,design:.rounded))
            .padding(.horizontal,10).frame(minHeight:29)
            .foregroundStyle(primary ? paper : pine)
            .background(RoundedRectangle(cornerRadius:8).fill(primary ? rust : wheat.opacity(0.4))
                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(umber.opacity(0.2)))
                .shadow(color:umber.opacity(0.25),radius:0,y:c.isPressed ? 0 : 1.5))
            .offset(y:c.isPressed ? 1 : 0)
    }
}
struct Entry:View {
    let label:String
    @Binding var text:String
    var body:some View {
        TextField("",text:$text,prompt:Text(label).foregroundColor(pine.opacity(0.68)))
            .accessibilityLabel(label).textFieldStyle(.plain).padding(7)
            .background(.white.opacity(0.61),in:RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(umber.opacity(0.28)))
    }
}

struct CalendarPage:View {
    let minDay:Int
    let today:Int
    @State var month:Int
    let selected:Int
    let pick:(Int)->Void
    let cancel:()->Void
    func shift(_ count:Int) -> Int {
        Day.calendar.date(byAdding:.month,value:count,to:Day.date(month)).map{Day.index($0,zone:Day.calendar.timeZone)} ?? month
    }
    var body:some View {
        let cal = Day.calendar
        let start = month - cal.component(.day,from:Day.date(month)) + 1
        let offset = cal.component(.weekday,from:Day.date(start))-1
        let count = cal.range(of:.day,in:.month,for:Day.date(start))?.count ?? 30
        VStack(spacing:12) {
            HStack {
                Button("‹"){ month = shift(-1) }.disabled(start <= minDay).accessibilityLabel("Previous month")
                Spacer()
                Text(Day.label(month,month:true)).bold()
                Spacer()
                Button("›"){ month = shift(1) }.disabled(start+count > today).accessibilityLabel("Next month")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:7),spacing:6) {
                ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self){ Text($0).foregroundStyle(rust).bold() }
                ForEach(0..<42,id:\.self) { i in
                    let d = start+i-offset
                    let valid = d >= minDay && d <= today
                    if d >= start && d < start+count {
                        Button { pick(d) } label:{
                            Text(String(i-offset+1)).frame(width:32,height:29)
                                .foregroundStyle(d == selected ? paper : pine)
                                .background(d == selected ? rust : wheat.opacity(0.23),in:RoundedRectangle(cornerRadius:7))
                        }.buttonStyle(.plain).disabled(!valid).opacity(valid ? 1 : 0.32)
                    } else { Color.clear.frame(height:29) }
                }
            }
            HStack { Button("Cancel",action:cancel); Spacer(); Button("Today"){pick(today)} }
        }
    }
}

struct Journal:View {
    let c:PopupContext
    @ObservedObject var store = Store.shared
    @State private var prices = false
    @State private var calendar:Int?
    @State private var error = ""
    @State private var confirm = ""
    @State private var remove:()->Void = {}
    let preview:Pantry?
    init(c:PopupContext) {
        self.c = c
        preview = c.isPreview ? previewBook(c.previewState,c.previewExample,Day.today) : nil
    }
    var p:Pantry { preview ?? store.book }
    var status:String { c.isPreview ? (c.previewState == .failed ? "Retry" : c.previewState == .loading ? "Loading" : "") : store.state }
    var history:Bool { prices || c.previewExample == "Prices" }
    var draft:Binding<Sack> {
        Binding(get:{p.draft ?? Sack()},set:{ b in
            guard store.book.draft != nil else { return }
            store.book.draft = b
            store.save()
            error = ""
        })
    }
    func edit(_ b:Sack) {
        store.book.draft = b
        store.book.draftLead = p.delivery
        error = ""
        store.save()
    }
    func ask(_ text:String,_ action:@escaping ()->Void) {
        confirm = text
        remove = action
    }
    func finish(_ b:Sack,delete:Bool) {
        if !delete { store.book.past.insert(b,at:0) }
        if b.id == p.current?.id { store.book.current = nil }
        else { store.book.past.removeAll{$0.id == b.id} }
        store.save(true)
    }
    func newBag() {
        edit(Sack(pets:p.current?.pets ?? p.past.first?.pets ?? [Pet()]))
    }
    var body:some View {
        let b = p.current
        let f = b?.forecast(store.today,lead:Int(p.delivery) ?? 0)
        HStack(spacing:0) {
            VStack(spacing:10) {
                Text("Kibble Runway").font(.system(size:21,weight:.heavy,design:.rounded))
                Spacer(minLength:0)
                SackArt(level:f?.level ?? 0,day:store.today,event:store.dip).frame(width:162,height:234)
                if let f {
                    Text(f.caption).font(.system(size:32,weight:.heavy,design:.rounded)).minimumScaleFactor(0.72).lineLimit(1)
                    Text(number(f.grams/1000)+" kg left").bold().foregroundStyle(wheat)
                } else {
                    Text(status.isEmpty ? "No open bag" : status == "Retry" ? "Bag unavailable" : "Opening pantry").font(.headline).foregroundStyle(wheat)
                }
                Spacer(minLength:0)
            }.padding(.vertical,22).frame(width:202).frame(maxHeight:.infinity)
            .foregroundStyle(paper).background(pine)
            .overlay(alignment:.trailing){ Rectangle().fill(wheat).frame(width:4) }
            VStack(alignment:.leading,spacing:12) {
                if !store.warning.isEmpty {
                    HStack { Text(store.warning).foregroundStyle(rust); Button("Retry"){store.save(true)} }
                }
                if !confirm.isEmpty {
                    Spacer()
                    Text(confirm).font(.title3.bold())
                    HStack { Button("Keep"){confirm = ""}; Button("Confirm"){ remove(); confirm = "" }.buttonStyle(Stamp(primary:true)) }
                    Spacer()
                } else if !status.isEmpty {
                    Spacer()
                    Text(status == "Retry" ? "Couldn’t read your bags" : "Reading saved bags").font(.title2.bold())
                    Text(status == "Retry" ? "Your saved records are untouched. Try opening them again." : "Checking portions, weigh-ins and delivery dates on this Mac.")
                    if status == "Retry" { Button("Try again"){ Task { await store.load() } }.buttonStyle(Stamp(primary:true)) }
                    Spacer()
                } else if let d = p.draft {
                    if let index = calendar ?? (c.previewExample == "Calendar" ? -1 : nil) {
                        let n = index < 0 ? d.opened : (d.readings ?? []).dropFirst(index).first?.day ?? store.today
                        CalendarPage(minDay:index < 0 ? -25567 : d.opened,today:store.today,month:n,selected:n,pick:{ day in
                            var copy = d
                            if index < 0 { copy.opened = day }
                            else if copy.readings?.indices.contains(index) == true { copy.readings?[index].day = day }
                            draft.wrappedValue = copy
                            calendar = nil
                        },cancel:{ calendar = nil })
                    } else { editor(d) }
                } else if history { ledger }
                else if let b, let f { overview(b,f) }
                else {
                    Spacer()
                    Text("Open a bag").font(.system(size:27,weight:.heavy,design:.rounded))
                    Text("Enter the bag weight and opening date, then add each animal’s daily portion.").lineSpacing(3)
                    Text("Weigh what’s left later to fine-tune your reorder date.").lineSpacing(3)
                    Button("Add a bag",action:newBag).buttonStyle(Stamp(primary:true))
                    if !p.past.isEmpty { Button("Past bags & prices"){prices = true} }
                    Spacer()
                }
            }.frame(maxWidth:.infinity,alignment:.leading).padding(18)
        }.frame(width:548,height:456)
        .font(.system(size:14,weight:.medium,design:.rounded)).monospacedDigit()
        .buttonStyle(Stamp()).foregroundStyle(pine)
        .background(LinearGradient(colors:[paper,Color(red:0.97,green:0.88,blue:0.72)],startPoint:.top,endPoint:.bottomTrailing))
        .environment(\.colorScheme,.light)
        .task { if !c.isPreview { await store.load() } }
    }
    func overview(_ b:Sack,_ f:Forecast) -> some View {
        VStack(alignment:.leading,spacing:10) {
            HStack { Text("Open bag").font(.title2.bold()); Spacer(); Button("Prices"){prices = true} }
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    if f.days > 999 { Text(f.days.formatted()+" full days left") }
                    Text("REORDER BY").font(.caption.bold()).tracking(1.8)
                    Text(Day.label(f.order)).font(.system(size:25,weight:.heavy,design:.rounded)).foregroundStyle(rust)
                    if f.order <= store.today { Text(f.order == store.today ? "Order today" : "Order now · past due").bold().foregroundStyle(rust) }
                    Text("Delivery · "+p.delivery+(p.delivery == "1" ? " day" : " days"))
                    HStack {
                        Button(p.remind ? "Turn off" : "Remind me"){store.book.remind.toggle(); store.save(true)}
                        Text("Reminder\n"+(c.isPreview ? (f.order < store.today ? "Reminder sent" : "Scheduled · 9 AM") : store.reminder)).font(.caption.bold())
                    }
                    Divider()
                    Text(number(b.weight)+" kg  ·  Opened "+Day.label(b.opened))
                    Text(number(f.rate)+" g/day · "+(f.measured ? "Measured" : "Planned")).bold()
                    ForEach(Array(b.pets.enumerated()),id:\.element.id) { i,pet in
                        HStack { Text(pet.name.isEmpty ? "Animal "+String(i+1) : pet.name); Spacer(); Text(number(amount(pet.grams) ?? 0)+" g/day") }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,3)
            }
            HStack {
                Button("Weigh in") {
                    var copy = b
                    var entries = copy.readings ?? []
                    let reading = entries.first(where:{$0.day == store.today}) ?? Reading()
                    entries.removeAll{$0.day == store.today}
                    entries.insert(reading,at:0)
                    copy.readings = entries
                    edit(copy)
                }.buttonStyle(Stamp(primary:true))
                Button("Edit bag"){edit(b)}
                Button("New bag",action:newBag)
            }
            HStack {
                Button("Finish"){ ask("Finish this bag and keep its price?"){finish(b,delete:false)} }
                Button("Delete"){ ask("Delete this bag and all its records?"){finish(b,delete:true)} }
            }
        }
    }
    var ledger:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack { Text("Bag prices").font(.title2.bold()); Spacer(); Button("Back"){prices = false} }
            Text("Compare totals in the same currency.").font(.callout)
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    ForEach([p.current].compactMap{$0} + p.past) { b in
                        VStack(alignment:.leading,spacing:6) {
                            Text((b.id == p.current?.id ? "Open · " : "")+Day.label(b.opened)).bold()
                            Text(number(b.weight)+" kg  ·  "+(b.cost.map{number($0,money:true)+" / kg"} ?? "Price missing")).foregroundStyle(rust).font(.headline)
                            HStack {
                                Button("Edit"){edit(b)}
                                Button("Delete"){ask("Delete this bag and all its records?"){finish(b,delete:true)}}
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading).padding(10).background(paper,in:RoundedRectangle(cornerRadius:10))
                    }
                    if p.past.isEmpty { Text("Finished bags will appear here.") }
                }
            }
        }
    }
    func petText(_ id:UUID,_ key:WritableKeyPath<Pet,String>) -> Binding<String> {
        Binding(get:{p.draft?.pets.first(where:{$0.id == id})?[keyPath:key] ?? ""},set:{ value in
            var d = draft.wrappedValue
            guard let i = d.pets.firstIndex(where:{$0.id == id}) else { return }
            d.pets[i][keyPath:key] = value
            draft.wrappedValue = d
        })
    }
    func readingText(_ id:UUID) -> Binding<String> {
        Binding(get:{p.draft?.readings?.first(where:{$0.id == id})?.kg ?? ""},set:{ value in
            var d = draft.wrappedValue
            guard let i = d.readings?.firstIndex(where:{$0.id == id}) else { return }
            d.readings?[i].kg = value
            draft.wrappedValue = d
        })
    }
    func readings(_ d:Sack) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Text("Weigh-ins · kg left").bold()
            ForEach(Array((d.readings ?? []).enumerated()),id:\.element.id) { i,r in
                HStack {
                    Button(Day.label(r.day)){calendar = i}
                    Entry(label:"kg left",text:readingText(r.id))
                    Button("Remove"){ask("Remove this weigh-in?"){draft.wrappedValue.readings?.removeAll{$0.id == r.id}}}
                }
            }
            Button("Add weigh-in"){
                var copy = d
                copy.readings = (copy.readings ?? []) + [Reading()]
                draft.wrappedValue = copy
            }
            Text("Use one reading per day. A drop since opening or the previous reading sets actual use. Otherwise daily portions apply.").font(.caption)
        }
    }
    func editor(_ d:Sack) -> some View {
        let old = p.past.contains(where:{$0.id == d.id})
        let fresh = !old && p.current?.id != d.id
        let weigh = d.readings?.first?.day == store.today && !fresh
        return VStack(alignment:.leading,spacing:10) {
            Text(old ? "Past bag" : fresh ? "New bag" : "Edit bag").font(.title2.bold())
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    if weigh { readings(d); Divider() }
                    if fresh && p.current != nil { Text("Saving moves the open bag to past prices.").font(.caption.bold()).foregroundStyle(rust) }
                    HStack {
                        VStack(alignment:.leading){ Text("Bag weight · kg"); Entry(label:"kg",text:draft.kg) }
                        VStack(alignment:.leading){ Text("Total price"); Entry(label:"Optional",text:draft.price) }
                    }
                    HStack { Text("Opened"); Spacer(); Button(Day.label(d.opened)){calendar = -1} }
                    if !old {
                        HStack {
                            Text("Delivery days")
                            Spacer()
                            Entry(label:"Days",text:Binding(get:{p.draftLead ?? p.delivery},set:{store.book.draftLead = $0; error = ""; store.save()})).frame(width:80)
                        }
                    }
                    Divider()
                    Text("Animals · grams per day").bold()
                    ForEach(d.pets) { pet in
                        HStack {
                            Entry(label:"Name",text:petText(pet.id,\.name))
                            Entry(label:"g/day",text:petText(pet.id,\.grams)).frame(width:76)
                            Button("Remove"){ask("Remove this animal?"){draft.wrappedValue.pets.removeAll{$0.id == pet.id}}}
                        }
                    }
                    Button("Add animal"){draft.wrappedValue.pets.append(Pet())}
                    if !weigh { Divider().padding(.vertical,8); readings(d) }
                }.padding(.bottom,4)
            }
            if !error.isEmpty { Text(error).font(.callout.bold()).foregroundStyle(rust) }
            HStack {
                Button("Discard"){ask("Discard these edits?"){
                    store.book.draft = nil
                    store.book.draftLead = nil
                    store.save()
                }}
                Spacer()
                Button("Save bag") {
                    if let issue = d.problem(store.today) { error = issue; return }
                    guard Pantry.validLead(p.draftLead ?? p.delivery) != nil else { error = "Enter 0 to 3,650 whole delivery days."; return }
                    let previous = p.current?.readings ?? []
                    let revised = d.readings ?? []
                    let corrected = !fresh && !old && !previous.elementsEqual(revised,by:{$0.day == $1.day && $0.kg == $1.kg})
                    store.book.commit(d)
                    if corrected { store.dip += 1 }
                    store.save(true)
                }.buttonStyle(Stamp(primary:true))
            }
        }
    }
}
