import SwiftUI
import DockMagicKit

struct PrintButton: ButtonStyle {
    var solid = false
    var accent = forest
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold))
            .padding(.horizontal,11).frame(height:30)
            .foregroundStyle(solid ? cream:accent)
            .background(solid ? accent:cream.opacity(0.54),in:RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(accent.opacity(0.52)))
            .scaleEffect(configuration.isPressed ? 0.97:1)
            .opacity(configuration.isPressed ? 0.68:1)
            .contentShape(Rectangle())
    }
}
struct SlipField: ViewModifier {
    func body(content:Content) -> some View {
        content.textFieldStyle(.plain).font(.system(size:15,weight:.medium)).padding(.horizontal,10).frame(height:34)
            .background(.white.opacity(0.54),in:RoundedRectangle(cornerRadius:5))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(sepia.opacity(0.48)))
    }
}
enum Sheet { case home, plan, ticket, history }
struct CashPopup: View {
    let c: PopupContext
    @ObservedObject var store: CashStore
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var firstPlan = Plan(nil)
    @State var sheet = Sheet.home
    @State var page = 0
    @State var past: Month?
    @State var message = ""
    @State var flying = false
    @State var receipt: Entry?
    @State var paid: Ticket?
    @State var confirmUndo = false
    @State var hovered: UUID?
    @FocusState var focusAmount: Bool
    init(c:PopupContext) {
        self.c = c
        let model = c.isPreview ? CashStore(example:true) : CashStore.shared
        _store = ObservedObject(wrappedValue:model)
        if c.isPreview, let b = model.ledger.months["2026-06"] {
            switch c.previewExample {
            case "Past month":
                model.ledger.months["2026-05"] = b
                _past = State(initialValue:Month(year:2026,number:5))
            case "Spend","Move","Spent":
                if c.previewExample == "Spent" {
                    let e = Entry(day:12,from:b.pockets[1].id,to:nil,amount:1800)
                    _receipt = State(initialValue:e)
                    _flying = State(initialValue:true)
                    _ = model.ledger.months["2026-06"]?.record(e)
                }
                model.ledger.tickets["2026-06"] = Ticket(source:b.pockets[1].id,destination:c.previewExample == "Move" ? b.pockets[2].id:nil,amount:"18")
                _sheet = State(initialValue:.ticket)
            case "Plan":
                model.ledger.plans["2026-06"] = Plan(b)
                _sheet = State(initialValue:.plan)
            case "History": _sheet = State(initialValue:.history)
            case "Empty envelope":
                _ = model.ledger.months["2026-06"]?.record(Entry(day:12,from:b.pockets[1].id,to:nil,amount:5800))
            default: break
            }
            if c.previewState == .empty { model.ledger = Ledger() }
        }
    }
    var month: Month { past ?? store.today.month }
    var key: String { month.key }
    var budget: Budget? { store.ledger.months[key] }
    var ticket: Ticket? { paid ?? store.ledger.tickets[key] }
    var plan: Plan { store.ledger.plans[key] ?? (budget == nil ? firstPlan : Plan(budget)) }
    var live: Bool { past == nil }
    var failed: Bool { c.isPreview ? c.previewState == .failed : store.failed }
    var loading: Bool { c.isPreview ? c.previewState == .loading : !store.ready }
    func go(_ view: Sheet) {
        message = ""
        confirmUndo = false
        receipt = nil
        paid = nil
        flying = false
        sheet = view
    }
    func navigate(_ m: Month) {
        past = m.key < store.today.month.key ? m : nil
        page = 0
        go(.home)
    }
    var body: some View {
        VStack(spacing:12) {
            header.frame(height:36)
            if failed || loading {
                waiting
            } else if sheet == .plan || (budget == nil && live) {
                planner
            } else if let b = budget {
                switch sheet {
                case .ticket:
                    if let ticket { editor(b,ticket) } else { overview(b) }
                case .history: history(b)
                default: overview(b)
                }
            } else {
                VStack(spacing:18) {
                    CashArt(funded:false).frame(width:156,height:110).overlay(Stamp(label:"No entries").padding(.top,35))
                    Text("No plan for \(month.title)").font(press(22))
                    Button("Back to this month") { navigate(store.today.month) }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            }
            if store.unsaved {
                HStack {
                    Text("Changes haven’t been saved.").foregroundStyle(rust)
                    Button("Retry save") { store.save() }
                }
            } else if !message.isEmpty {
                HStack {
                    Text(message).foregroundStyle(rust).font(.system(size:13,weight:.semibold)).lineLimit(2)
                    Spacer()
                    Button("Dismiss") { message = "" }.buttonStyle(.plain).foregroundStyle(forest)
                }.frame(minHeight:22)
            }
        }
        .buttonStyle(PrintButton()).font(.system(size:14)).foregroundStyle(blackTea)
        .padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Paper()).environment(\.colorScheme,.light)
        .task {
            if !c.isPreview {
                await store.load()
                if ticket != nil && budget != nil { go(.ticket) }
                else if budget != nil && store.ledger.plans[key] != nil { go(.plan) }
            }
        }
        .onChange(of:store.today.month) { _,_ in navigate(store.today.month) }
    }
    var waiting: some View {
        VStack(spacing:16) {
            CashArt(funded:!failed).frame(width:182,height:140)
                .overlay(Stamp(label:failed ? "Try again":"Opening",size:16).padding(.top,46))
            Text(failed ? "Couldn’t open your ledger" : "Opening your envelopes").font(press(23))
            if failed { Button("Retry") { Task { await store.load() } } }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    var header: some View {
        HStack(spacing:8) {
            Text("Cash Envelopes").font(press(26,.black)).foregroundStyle(forest)
            Spacer()
            if sheet == .home {
                arrow("Previous month","chevron.left") { navigate(month.offset(-1)) }
                Menu {
                    Button("This month") { navigate(store.today.month) }
                    ForEach(store.ledger.months.keys.sorted(by:>).filter { $0 < store.today.month.key },id:\.self) { id in
                        let m = Month(year:Int(id.prefix(4)) ?? 2026,number:Int(id.suffix(2)) ?? 1)
                        Button(m.title) { navigate(m) }
                    }
                } label: {
                    Text(month.title).font(.system(size:14,weight:.bold)).frame(width:127)
                }.menuStyle(.borderlessButton).fixedSize()
                arrow("Next month","chevron.right") { navigate(month.offset(1)) }.disabled(live).opacity(live ? 0.3:1)
            } else {
                Text(month.title).font(type(14)).foregroundStyle(sepia)
            }
        }
    }
    func arrow(_ title:String,_ icon:String,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size:13,weight:.bold)).frame(width:26,height:26)
                .background(sepia.opacity(0.1),in:Circle()).contentShape(Circle())
        }.buttonStyle(.plain).accessibilityLabel(title).help(title)
    }
    func banner(_ b:Budget) -> some View {
        Banknote(large:true).frame(height:94)
            .overlay {
                HStack(spacing:120) {
                    metric(live ? "LEFT TO SPEND" : "MONTH END",b.unit.money(b.remaining))
                    metric(live ? "PER DAY · \(store.today.daysLeft) LEFT" : "TOTAL SPENT",b.unit.money(live ? b.daily(store.today.daysLeft):b.allocated-b.remaining))
                }.padding(.horizontal,18)
            }
            .shadow(color:sepia.opacity(0.25),radius:1,y:2)
    }
    func metric(_ text:String,_ value:String) -> some View {
        VStack(spacing:2) {
            Text(text).font(type(12,.bold)).tracking(0.8).lineLimit(1).minimumScaleFactor(0.9)
            Text(value).font(press(32,.black)).monospacedDigit().minimumScaleFactor(0.47).lineLimit(1)
        }.foregroundStyle(forest).frame(maxWidth:.infinity)
    }
    func overview(_ b: Budget) -> some View {
        VStack(spacing:10) {
            banner(b)
            HStack(spacing:8) {
                Text("Envelopes").font(press(19))
                Text(b.unit.rawValue).font(type(11)).foregroundStyle(sepia)
                if b.pockets.count > 3 {
                    arrow("Previous envelopes","chevron.left") { page -= 1 }.disabled(page == 0)
                    Text("\(page+1) / \((b.pockets.count+2)/3)").font(type(12))
                    arrow("Next envelopes","chevron.right") { page += 1 }.disabled((page+1)*3 >= b.pockets.count)
                }
                Spacer()
                if live {
                    Button { editPlan(b) } label: { Label("Plan",systemImage:"pencil") }
                    if b.pockets.count > 1 {
                        Button { begin(b,b.pockets.first(where:{$0.balance>0}) ?? b.pockets[0],move:true) } label: { Label("Move",systemImage:"arrow.left.arrow.right") }
                    }
                } else { Button("This month") { navigate(store.today.month) } }
            }
            HStack(spacing:12) {
                ForEach(Array(b.pockets.dropFirst(page*3).prefix(3))) { p in
                    let index = b.pockets.firstIndex(where:{$0.id == p.id}) ?? 0
                    Button { if live { begin(b,p) } } label: {
                        card(p,b,index).frame(width:165,height:164)
                    }.buttonStyle(.plain)
                        .onHover { over in hovered = over ? p.id:nil }
                        .help(live ? "Spend from \(p.name)" : p.name)
                }
            }.frame(maxWidth:.infinity)
            HStack {
                Text("Last entries").font(press(18))
                Spacer()
                Button { go(.history) } label: { Label("Ledger",systemImage:"list.bullet") }
                export(b)
            }
            if b.entries.isEmpty {
                Text(live ? "Choose an envelope above to record spending." : "No entries this month.")
                    .foregroundStyle(sepia).frame(maxHeight:.infinity)
            } else {
                VStack(spacing:0) {
                    ForEach(b.entries.reversed().prefix(message.isEmpty && !store.unsaved ? 3:2)) { entry in row(entry,b) }
                }
            }
            Spacer(minLength:0)
        }
    }
    func card(_ p:Pocket,_ b:Budget,_ index:Int) -> some View {
        let ink = inks[index % inks.count]
        let up = hovered == p.id && live
        return ZStack {
            CashArt(funded:p.balance > 0,lift:up && !reduced)
            VStack(spacing:4) {
                Stamp(label:p.name,ink:ink,size:13).padding(.horizontal,8).help(p.name)
                Text(b.unit.money(p.balance)).font(press(26,.black)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.48)
                GeometryReader { g in
                    Capsule().fill(blackTea.opacity(0.17))
                        .overlay(alignment:.leading) {
                            Capsule().fill(ink).frame(width:g.size.width*p.fraction)
                        }
                }.frame(height:5).padding(.horizontal,9)
                Text("of " + b.unit.money(p.allocation)).font(.system(size:12,weight:.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.86)
                if live {
                    Label("Spend",systemImage:"minus.circle.fill").font(.system(size:13,weight:.bold))
                        .foregroundStyle(up ? cream:ink).padding(.horizontal,10).frame(height:20)
                        .background(up ? ink:Color.clear,in:Capsule())
                }
            }.padding(.horizontal,9).padding(.top,43)
        }.animation(reduced ? nil:.easeOut(duration:0.18),value:up)
    }
    func row(_ e:Entry,_ b:Budget) -> some View {
        HStack(spacing:10) {
            Text(String(format:"%02d",e.day)).font(type(12)).foregroundStyle(sepia)
            Image(systemName:e.to == nil ? "arrow.up.right":"arrow.left.arrow.right").foregroundStyle(e.to == nil ? rust:forest).frame(width:18)
            let names = (b.pocket(e.from)?.name ?? "") + (b.pocket(e.to).map {" → " + $0.name} ?? "")
            ViewThatFits(in:.horizontal) {
                Text(names).fixedSize()
                Text(names).font(.system(size:12)).fontWidth(.condensed).lineLimit(2)
            }.help(names)
            Spacer()
            Text((e.to == nil ? "−":"") + b.unit.money(e.amount)).font(type(14)).fixedSize()
        }.frame(height:29).overlay(alignment:.top) { Rectangle().fill(sepia.opacity(0.25)).frame(height:1) }
    }
    func export(_ b:Budget) -> some View {
        Button {
            let selected = month
            Task {
                do {
                    try await DM.saveFile(name:"Cash-Envelopes-\(selected.key).csv",data:Data(b.csv(selected).utf8))
                } catch DMError.cancelled { }
                catch { message = "Couldn’t save the CSV. Check file permissions." }
            }
        } label: { Label("Export CSV",systemImage:"square.and.arrow.up") }
    }
    func history(_ b:Budget) -> some View {
        VStack(spacing:14) {
            HStack {
                Button("Back") { go(.home) }
                Text("Monthly ledger").font(press(20))
                Spacer()
                export(b)
            }
            banner(b)
            HStack {
                Text("Income  \(b.unit.money(b.income))")
                Spacer()
                Text("Unassigned  \(b.unit.money(b.income-b.allocated))")
            }.font(type(13))
            if b.entries.isEmpty { Text("No entries yet.").foregroundStyle(sepia).frame(maxHeight:.infinity) }
            else {
                HStack {
                    Text("Day    Envelope").font(type(12)).foregroundStyle(sepia)
                    Spacer()
                    if live {
                        if confirmUndo {
                            Button("Cancel") { confirmUndo = false }
                            Button("Confirm undo") {
                                var copy = b
                                if let problem = copy.undo() { message = problem }
                                else { store.ledger.months[key] = copy }
                                confirmUndo = false
                            }.buttonStyle(PrintButton(solid:true,accent:rust))
                        } else {
                            Button("Undo latest") { confirmUndo = true }
                        }
                    }
                }
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(b.entries.reversed()) { e in row(e,b) }
                    }.padding(.trailing,10)
                }
            }
        }
    }

    func editPlan(_ b:Budget) {
        store.ledger.plans[key] = Plan(b)
        go(.plan)
    }
    func updatePlan(_ edit:(inout Plan)->Void) {
        var copy = plan
        edit(&copy)
        store.ledger.plans[key] = copy
        message = ""
    }
    func rowBinding(_ i:Int,_ field:WritableKeyPath<PlanRow,String>) -> Binding<String> {
        Binding(get:{ plan.rows.indices.contains(i) ? plan.rows[i][keyPath:field] : "" },set:{ value in
            updatePlan { if $0.rows.indices.contains(i) { $0.rows[i][keyPath:field] = String(value.prefix(48)) } }
        })
    }
    func applyPlan() {
        do {
            let b = try plan.result(budget)
            var ledger = store.ledger
            ledger.months[key] = b
            ledger.plans[key] = nil
            ledger.tickets[key] = nil
            store.ledger = ledger
            page = 0
            go(.home)
        } catch { message = (error as? InputError)?.message ?? "Check the amounts." }
    }
    var planner: some View {
        let draft = plan
        return VStack(spacing:12) {
            ZStack {
                Paper(kraft:true).clipShape(RoundedRectangle(cornerRadius:10))
                HStack(spacing:14) {
                    CashArt(funded:true).frame(width:107,height:76)
                        .overlay(Stamp(label:"Budget",ink:forest).padding(.top,23))
                    VStack(alignment:.leading,spacing:5) {
                        Text(budget == nil ? "Plan your month" : "Edit your plan").font(press(22))
                        Text("Enter your income, then give each envelope a name and an amount.").font(.system(size:14)).fixedSize(horizontal:false,vertical:true)
                    }
                }.padding(.horizontal,18)
            }.frame(height:103)
            HStack {
                Text("Monthly income").font(press(17))
                Spacer()
                if budget == nil {
                    Picker("Currency",selection:Binding(get:{draft.unit},set:{ value in updatePlan { $0.unit = value } })) {
                        ForEach(UnitOfCash.allCases,id:\.self) { u in Text(u.rawValue).tag(u) }
                    }.labelsHidden().frame(width:86)
                } else { Text(draft.unit.rawValue).font(type(14)) }
                TextField("Income",text:Binding(get:{plan.income},set:{ v in updatePlan { $0.income = String(v.prefix(32)) } }))
                    .multilineTextAlignment(.trailing).modifier(SlipField()).frame(width:192)
            }
            HStack {
                Text("Envelopes").font(press(17))
                Spacer()
                Text("Amount").font(type(13)).foregroundStyle(sepia).padding(.trailing,46)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing:8) {
                        ForEach(Array(draft.rows.enumerated()),id:\.element.id) { i,r in
                            let used = budget?.entries.contains { $0.from == r.id || $0.to == r.id } ?? false
                            HStack(spacing:9) {
                                Image(systemName:"envelope.fill").foregroundStyle(inks[i%inks.count])
                                TextField(i < 3 ? ["Food","Fun","Transport"][i]:"Name",text:rowBinding(i,\.name)).modifier(SlipField())
                                TextField("Amount",text:rowBinding(i,\.amount)).multilineTextAlignment(.trailing).modifier(SlipField()).frame(width:192)
                                arrow("Remove envelope","minus.circle") {
                                    updatePlan { $0.rows.removeAll { $0.id == r.id } }
                                }.disabled(used || draft.rows.count == 1).opacity(used || draft.rows.count == 1 ? 0.25:1)
                            }.id(r.id)
                        }
                        Button { updatePlan { $0.rows.append(PlanRow()) } } label: {
                            Label("Add envelope",systemImage:"plus.circle")
                        }.frame(maxWidth:.infinity,alignment:.leading).id("add")
                    }.padding(.trailing,10).padding(.vertical,2)
                }.onChange(of:draft.rows.count) { old,new in if new > old { proxy.scrollTo("add",anchor:.bottom) } }
            }
            HStack {
                VStack(alignment:.leading,spacing:2) {
                    Text(draft.free >= 0 ? "Unassigned":"Over budget").font(type(12))
                    Text(draft.unit.money(abs(draft.free))).font(press(20)).lineLimit(1).minimumScaleFactor(0.72)
                }.foregroundStyle(draft.free >= 0 ? forest:rust)
                Spacer()
                if budget != nil {
                    Button("Cancel") { store.ledger.plans[key] = nil; go(.home) }
                }
                Button(budget == nil ? "Start month":"Save plan",action:applyPlan)
                    .buttonStyle(PrintButton(solid:true)).keyboardShortcut(.defaultAction)
            }.padding(.top,9).overlay(alignment:.top) { Rectangle().fill(sepia.opacity(0.35)).frame(height:1) }
        }
    }
    func begin(_ b:Budget,_ p:Pocket,move:Bool = false) {
        store.ledger.tickets[key] = Ticket(source:p.id,destination:move ? b.pockets.first(where:{$0.id != p.id})?.id:nil)
        go(.ticket)
    }
    func submit(_ b:Budget,_ t:Ticket) {
        guard receipt == nil, !flying, live else { return }
        guard let amount = b.unit.parse(t.amount),amount > 0 else {
            message = "Enter a positive amount in \(b.unit.rawValue)."
            return
        }
        var copy = b
        let e = Entry(day:store.today.day,from:t.source,to:t.destination,amount:amount)
        if let problem = copy.record(e) { message = problem; return }
        message = ""
        focusAmount = false
        receipt = e
        flying = !reduced
        paid = t
        var ledger = store.ledger
        ledger.months[key] = copy
        ledger.tickets[key] = nil
        store.ledger = ledger
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(reduced ? 350:950))
            if receipt?.id == e.id { go(.home) }
        }
    }
    func selector(_ b:Budget,_ t:Ticket,_ dest:Bool) -> some View {
        Picker(dest ? "To":"From",selection:Binding(get:{dest ? (t.destination ?? t.source) : t.source},set:{ id in
            var copy = t
            if dest { copy.destination = id }
            else {
                if copy.destination == id { copy.destination = copy.source }
                copy.source = id
            }
            store.ledger.tickets[key] = copy
            message = ""
        })) {
            ForEach(b.pockets.filter { !dest || $0.id != t.source }) { p in
                Text(p.name + "  ·  " + b.unit.money(p.balance)).tag(p.id)
            }
        }.frame(maxWidth:.infinity)
    }
    func editor(_ b:Budget,_ t:Ticket) -> some View {
        let move = t.destination != nil
        let source = b.pocket(t.source)
        return VStack(spacing:14) {
            HStack {
                Text(move ? "Move money":"Record spending").font(press(23))
                Spacer()
                Button("Cancel") { store.ledger.tickets[key] = nil; go(.home) }
            }
            Spacer(minLength:0)
            ZStack {
                CashArt(funded:(source?.balance ?? 0) > 0 || receipt != nil,flying:flying).frame(width:196,height:150)
                VStack(spacing:5) {
                    Stamp(label:source?.name ?? "Envelope",ink:forest,size:14)
                    Text(b.unit.money(source?.balance ?? 0)).font(press(26)).lineLimit(1).minimumScaleFactor(0.55)
                    Text("Remaining").font(type(12))
                }.padding(.top,46).frame(width:178)
                if receipt != nil {
                    Stamp(label:move ? "Moved":"Spent",size:17).offset(x:165,y:18)
                }
            }
            Spacer(minLength:0)
            selector(b,t,false)
            if move { selector(b,t,true) }
            HStack {
                Text("Amount  ·  " + b.unit.rawValue).font(type(14))
                TextField(b.unit.scale == 1 ? "Amount" : "e.g. " + b.unit.raw(1250),text:Binding(get:{ticket?.amount ?? ""},set:{ value in
                    store.ledger.tickets[key]?.amount = String(value.prefix(32))
                    message = ""
                })).modifier(SlipField()).focused($focusAmount)
                Button(move ? "Move money":"Spend") { submit(b,t) }
                    .buttonStyle(PrintButton(solid:true,accent:move ? forest:rust)).keyboardShortcut(.defaultAction)
            }
        }
        .disabled(receipt != nil)
        .onAppear { focusAmount = true }
    }
}

