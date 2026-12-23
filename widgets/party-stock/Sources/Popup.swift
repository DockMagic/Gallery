import SwiftUI
import DockMagicKit

enum Page: String,CaseIterable {
    case list = "Shopping", party = "Party", rules = "Rules", notes = "Leftovers"
}
struct PartyStockPopup: View {
    let c: PopupContext
    @ObservedObject private var store = PartyStore.shared
    @State private var page: Page?
    @State private var selected: UUID?
    @State private var calendar = false
    @State private var history = false
    @State private var deleting = false

    var status: Status { Status(store,c.isPreview,c.previewState,c.previewExample) }
    var plan: Party? {
        if !c.isPreview, let id = selected, let past = store.book.parties.first(where: { $0.id == id }) { return past }
        return status.plan
    }
    var tab: Page {
        if c.isPreview { return Page(rawValue:c.previewExample ?? "") ?? .list }
        if let page { return page }
        if let p = plan, let field = p.invalid, ruleKeys.contains(field) { return .rules }
        return plan?.issue == nil ? .list : .party
    }
    let ruleKeys: [Field] = [.first,.next,.coolIce,.hotIce,.bag,.softBottle,.glasses,.bites,.mealHours]
    func edit(_ change:(inout Party)->Void) {
        guard let id = plan?.id, !c.isPreview else { return }
        store.change { b in
            if let i = b.parties.firstIndex(where: { $0.id == id }) { change(&b.parties[i]) }
        }
    }
    func start(_ p: Party) {
        guard !c.isPreview, store.book.active == nil else { return }
        store.change { $0.parties.insert(p,at:0) }
        selected = nil
        page = .party
        history = false
    }
    func closeHistory() {
        history = false
        selected = nil
        page = nil
        calendar = false
        deleting = false
    }
    var body: some View {
        ZStack {
            Sea()
            if history { library }
            else if let p = plan {
                VStack(spacing:12) {
                    header(p)
                    if calendar || c.previewExample == "Calendar" {
                        DateBoard(p.day,today:status.today) { d in
                            edit { $0.day = d }
                            calendar = false
                        }
                        Spacer(minLength:0)
                    } else if deleting {
                        confirmDelete(p)
                    } else {
                        tabs
                        Group {
                            switch tab {
                            case .list: shopping(p)
                            case .party: details(p)
                            case .rules: rules(p)
                            case .notes: notes(p)
                            }
                        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
                        footer(p)
                    }
                }.padding(.horizontal,18).padding(.top,10).padding(.bottom,16)
            } else { welcome }
            if let problem = store.errorText, !c.isPreview {
                VStack {
                    HStack {
                        Text(problem).font(face(12)).fixedSize(horizontal:false,vertical:true)
                        if store.unsaved {
                            Button("Retry") { Task { await store.flush() } }.buttonStyle(Enamel(fill:gold,active:true))
                        } else {
                            Button("Dismiss") { store.errorText = nil }.buttonStyle(Enamel())
                        }
                    }.padding(12).background(deep,in:RoundedRectangle(cornerRadius:12))
                    Spacer()
                }.padding(8)
            }
        }.frame(width:c.size.width,height:c.size.height)
            .font(face(14,.medium)).foregroundStyle(cream).tint(gold)
            .task { if !c.isPreview { await store.load() } }
    }
    var welcome: some View {
        let loading = status.phase == .reading, failed = status.phase == .failed
        return VStack(spacing:14) {
            Pennants()
            Spacer(minLength:0)
            Text("Party Stock").font(face(34,.heavy))
            Tub(stock:StockArt()).frame(width:230,height:133)
            Text(loading ? "Opening your plans" : failed ? "Couldn’t open your plans" : "What’s on ice?")
                .font(face(20)).foregroundStyle(gold)
            Text(loading ? "Reading the shopping list and leftovers on this Mac." : failed ? "Nothing has been overwritten. Try reading your local plans again." : "Set a date, count your guests and get a shopping list for drinks, ice and appetisers.")
                .font(face(15,.medium)).foregroundStyle(foam).multilineTextAlignment(.center)
                .frame(width:333).fixedSize(horizontal:false,vertical:true)
            if failed {
                Button("Try again") { Task { await store.load() } }.buttonStyle(Enamel(fill:gold,active:true))
            } else if !loading {
                HStack {
                    if !c.isPreview && !store.book.parties.isEmpty {
                        Button("Past parties") { history = true }.buttonStyle(Enamel())
                    }
                    Button("Plan a party") { start(Party()) }.buttonStyle(Enamel(fill:gold,active:true))
                }
            }
            Spacer(minLength:30)
        }
    }
    func header(_ p:Party) -> some View {
        HStack(spacing:8) {
            VStack(alignment:.leading,spacing:6) {
                Text(p.archived ? "Past party" : "Party Stock").font(face(29,.heavy))
                Button { calendar.toggle(); deleting = false } label: {
                    HStack(spacing:6) {
                        Image(systemName:"calendar")
                        Text(p.day.long)
                        Image(systemName:"chevron.down").font(.system(size:10,weight:.bold))
                    }
                }.buttonStyle(Enamel()).accessibilityLabel("Choose date, \(p.day.long)")
                HStack(spacing:5) {
                    if !p.archived && status.urgent {
                        Text(status.past ? "Overdue" : "Today").foregroundStyle(coral)
                    }
                    Text(p.archived ? "Finished" : status.value).foregroundStyle(p.archived ? foam:status.color)
                    if p.guests > 0 {
                        Text("· \(p.guests) \(p.guests == 1 ? "guest":"guests")").foregroundStyle(foam)
                    }
                }.font(face(14)).lineLimit(1).minimumScaleFactor(0.82)
            }
            Spacer(minLength:0)
            Tub(stock:StockArt(p)).frame(width:171,height:128)
                .help("The number on the tub is the total number of bottles still to buy.")
        }.frame(height:128)
    }
    var tabs: some View {
        HStack(spacing:2) {
            ForEach(Page.allCases,id:\.self) { option in
                Button { page = option } label: {
                    Text(option.rawValue).font(face(14)).frame(maxWidth:.infinity).frame(height:32)
                        .foregroundStyle(tab == option ? deep:foam)
                        .background(tab == option ? gold:Color.clear,in:RoundedRectangle(cornerRadius:9))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }.padding(4).well()
    }
    func footer(_ p:Party) -> some View {
        HStack {
            Button { deleting = true } label: { Image(systemName:"trash").foregroundStyle(coral) }
                .buttonStyle(Enamel()).accessibilityLabel("Delete party")
            if p.archived {
                Button("Back to history") { history = true }.buttonStyle(Enamel())
            } else if !store.book.parties.filter(\.archived).isEmpty {
                Button("Past parties") { history = true }.buttonStyle(Enamel())
            }
            Spacer()
            if p.archived {
                if store.book.active == nil {
                    Button("Use plan again") { start(p.repeatPlan(today:store.today)) }
                        .buttonStyle(Enamel(fill:gold,active:true))
                } else {
                    Button("Current party") { closeHistory() }.buttonStyle(Enamel())
                }
            } else if tab == .notes {
                Button("Finish & keep in history") {
                    edit { $0.finished = true }
                    closeHistory()
                }.buttonStyle(Enamel(fill:gold,active:true))
            } else if tab == .list {
                Button("After the party") { page = .notes }.buttonStyle(Enamel())
            } else {
                Button("Shopping list") { page = .list }.buttonStyle(Enamel(fill:gold,active:true))
            }
        }
    }
    @ViewBuilder func shopping(_ p:Party) -> some View {
        let rows = p.rows
        if rows.isEmpty {
            VStack(spacing:18) {
                Spacer()
                Text(p.issue ?? "Your rules call for no supplies.").font(face(17)).multilineTextAlignment(.center)
                Button("Review \(p.invalid.map { ruleKeys.contains($0) } ?? (p.issue == nil) ? "rules":"party")") {
                    page = p.invalid.map { ruleKeys.contains($0) } ?? (p.issue == nil) ? .rules:.party
                }.buttonStyle(Enamel(fill:gold,active:true))
                Spacer()
            }.frame(maxWidth:.infinity).well()
        } else {
            VStack(spacing:0) {
                ForEach(rows,id:\.item) { row in
                    Button { edit { $0.tick(row) } } label: {
                        HStack(spacing:10) {
                            Illustration(item:row.item)
                            VStack(alignment:.leading,spacing:3) {
                                HStack {
                                    Text(row.item.rawValue).font(face(16))
                                    Spacer(minLength:4)
                                    Text(row.quantity).font(face(16,.heavy)).foregroundStyle(row.done ? mint:gold)
                                }.lineLimit(1).minimumScaleFactor(0.76)
                                Text(row.breakdown).font(face(12,.medium)).foregroundStyle(foam)
                                    .lineLimit(1).minimumScaleFactor(0.87)
                            }
                            ZStack {
                                RoundedRectangle(cornerRadius:8).fill(row.done ? mint : lagoon)
                                    .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(foam.opacity(0.6)))
                                if row.done { Image(systemName:"checkmark").font(.system(size:14,weight:.heavy)).foregroundStyle(deep) }
                            }.frame(width:25,height:25)
                        }.frame(maxWidth:.infinity).frame(height:61).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                        .accessibilityLabel("\(row.item.rawValue), \(row.quantity), \(row.done ? "bought":"to buy")")
                    if row.item != rows.last?.item { Rectangle().fill(foam.opacity(0.16)).frame(height:1) }
                }
            }.padding(.horizontal,13).padding(.vertical,3).well()
        }
    }
    func quantity(_ field:Field,_ suffix:String = "") -> some View {
        Quantity(key:field,input:Binding(get:{plan?[field] ?? ""},set:{ new in
            if page == nil { page = tab }
            edit { $0[field] = new }
        }),unit:suffix)
    }
    func option(_ title:String,_ icon:String,_ enabled:Bool,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            HStack(spacing:8) {
                Image(systemName:icon)
                Text(title)
                Spacer()
                Image(systemName:enabled ? "checkmark.circle.fill":"circle")
            }.font(face(14)).padding(.horizontal,12).frame(height:37)
                .foregroundStyle(enabled ? deep:foam)
                .background(enabled ? mint:lagoon,in:RoundedRectangle(cornerRadius:10))
        }.buttonStyle(.plain).accessibilityValue(enabled ? "On":"Off")
    }
    func details(_ p:Party) -> some View {
        let previous = c.isPreview ? "Two bags of ice left. Buy less ice next time." : store.book.lastNote(for:p)
        return VStack(alignment:.leading,spacing:10) {
            HStack(spacing:12) { quantity(.adults); quantity(.children); quantity(.hours) }
            HStack(spacing:12) {
                option("Hot day","sun.max.fill",p.hot) { edit { $0.hot.toggle() } }
                option("Meal","fork.knife",p.meal) { edit { $0.meal.toggle() } }
            }
            HStack {
                Text("Adult drink split").font(face(16))
                Spacer()
                Text("\(p.mix)% of 100%").font(face(13)).foregroundStyle(p.mix == 100 ? mint:coral)
            }
            HStack(spacing:12) { quantity(.soft," %"); quantity(.wine," %"); quantity(.beer," %") }
            Text(p.issue ?? "Children get soft drinks only. A meal limits appetisers to \(p[.mealHours]) h. Change amounts and pack sizes in Rules.")
                .font(face(13,.medium)).foregroundStyle(p.issue == nil ? foam:gold)
                .fixedSize(horizontal:false,vertical:true)
            if let previous {
                ScrollView {
                    (Text("Last time: ").foregroundColor(gold).bold() + Text(verbatim:previous))
                        .font(face(14,.medium)).fixedSize(horizontal:false,vertical:true)
                        .frame(maxWidth:.infinity,alignment:.leading)
                }.padding(11).well(10)
            }
        }.padding(.top,5)
    }
    func rules(_ p:Party) -> some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:10) { quantity(.first); quantity(.next); quantity(.bites) }
            HStack(spacing:10) { quantity(.coolIce); quantity(.hotIce); quantity(.bag) }
            HStack(spacing:10) { quantity(.glasses); quantity(.softBottle); quantity(.mealHours) }
            Text(p.invalid.map { "\($0.title) needs \($0.hint)." } ??
                 "Count drinks per guest and one serving per beer bottle. Allow 4–6 bites per guest per hour. Appetiser hours limit how long you serve bites with a meal. Without a meal, the full party length applies.")
                .font(face(13,.medium)).foregroundStyle(p.invalid == nil ? foam:coral)
                .fixedSize(horizontal:false,vertical:true).padding(.top,6)
        }.padding(.top,4)
    }
    func notes(_ p:Party) -> some View {
        VStack(alignment:.leading,spacing:10) {
            Text("What was left over?").font(face(19))
            Text("Note extra bottles, bags or bites and anything you ran out of. Your notes save as you type.")
                .foregroundStyle(foam).fixedSize(horizontal:false,vertical:true)
            TextEditor(text:Binding(get:{plan?.notes ?? ""},set:{ new in edit { $0.notes = new } }))
                .scrollContentBackground(.hidden).font(face(15,.medium))
                .padding(10).well().accessibilityLabel("Leftovers")
            Text(p.archived ? "You can edit this record here. Reuse its settings when you have no current party." : "Finish the party to clear the Dock. You can reuse the plan and adjust its rules from Past parties.")
                .font(face(13,.medium)).foregroundStyle(foam).fixedSize(horizontal:false,vertical:true)
        }.padding(.vertical,4)
    }
    func confirmDelete(_ p:Party) -> some View {
        VStack(spacing:16) {
            Spacer()
            Text("Delete this party?").font(face(22))
            Text("This permanently removes the list, rules and leftover notes for \(p.day.long).").multilineTextAlignment(.center).foregroundStyle(foam)
            HStack {
                Button("Cancel") { deleting = false }.buttonStyle(Enamel())
                Button("Delete party") {
                    store.change { $0.parties.removeAll(where: { $0.id == p.id }) }
                    closeHistory()
                }.buttonStyle(Enamel(fill:coral,active:true))
            }
            Spacer()
        }.padding(24).frame(maxWidth:.infinity).well()
    }
    var library: some View {
        VStack(spacing:12) {
            HStack {
                Text("Past parties").font(face(25,.heavy))
                Spacer()
                Button("Done") { closeHistory() }.buttonStyle(Enamel())
            }
            ScrollView {
                LazyVStack(spacing:10) {
                    ForEach(store.book.parties.filter(\.archived)) { p in
                        Button {
                            selected = p.id
                            history = false
                            page = .notes
                        } label: {
                            HStack {
                                VStack(alignment:.leading,spacing:5) {
                                    Text(p.day.long).font(face(17)).foregroundStyle(gold)
                                    Text("\(p.guests) guests · \(p[.hours]) h").lineLimit(1)
                                    Text(p.notes.isEmpty ? "Add leftover notes" : p.notes).lineLimit(3).foregroundStyle(foam)
                                }
                                Spacer()
                                Image(systemName:"chevron.right")
                            }.padding(15).well().contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }
        }.padding(18)
    }
}
