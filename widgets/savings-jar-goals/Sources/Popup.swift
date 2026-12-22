import SwiftUI

private struct ActionStyle: ButtonStyle {
    var main = false
    var destructive = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold)).lineLimit(1)
            .padding(.horizontal, 15).frame(height: 38)
            .foregroundStyle(main ? Color.paper : Color.ink)
            .background(RoundedRectangle(cornerRadius: 11).fill(main ? (destructive ? Color.clay : Color.pine) : Color.paper))
            .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Color.ink.opacity(0.13)))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

struct CoinPopup: View {
    @ObservedObject var store: JarStore
    @State private var attempted = false
    @State private var filter: UUID?
    private var book: Ledger { store.book }
    private var jar: Jar? { book.focus }
    private var draft: Draft { book.draft }
    private var page: Page { book.jars.isEmpty ? .new : draft.page }

    var body: some View {
        VStack(spacing: 10) {
            if store.unsaved {
                HStack {
                    Text("Changes haven’t been saved.").fontWeight(.medium)
                    Button("Retry") { store.save() }.underline()
                }.foregroundStyle(Color.clay)
            }
            if !store.ready {
                status
            } else {
                switch page {
                case .list: overview
                case .history: history
                case .edit,.new: editor
                case .deposit,.withdraw: transaction
                case .remove: removal
                }
            }
        }
        .font(.system(size: 14))
        .foregroundStyle(Color.ink)
        .buttonStyle(.plain)
        .padding(18)
        .frame(maxWidth: .infinity,maxHeight: .infinity)
        .background(LinearGradient(colors: [.linen,.linen,Color(red:0.93,green:0.87,blue:0.78)],startPoint: .top,endPoint: .bottom))
        .environment(\.colorScheme,.light)
        .environment(\.locale,Locale(identifier: "en_US"))
        .tint(Color.pine)
    }

    func heading(_ text: String) -> some View {
        Text(text).font(.system(size: 28,weight: .semibold,design: .serif)).lineLimit(1)
    }
    func go(_ page: Page) {
        attempted = false
        filter = nil
        store.book.open(page)
    }
    func commit() {
        attempted = true
        if book.error == nil {
            store.submit()
            attempted = false
        }
    }
    var back: some View {
        Button { go(.list) } label: { Label("All jars",systemImage:"chevron.left") }
            .fontWeight(.semibold).foregroundStyle(Color.pine).frame(height: 32)
    }
    var status: some View {
        VStack(spacing: 18) {
            JarArt(size: 196,jar: nil)
            heading("Coin Jars")
            Text(store.failed ? "Couldn’t open your jars. Your saved data is unchanged." : "Opening your jars…")
                .foregroundStyle(Color.muted)
            if store.failed {
                Button("Try again") { Task { await store.load() } }.buttonStyle(ActionStyle(main:true))
            }
        }
    }
    var overview: some View {
        VStack(spacing: 14) {
            HStack(spacing: 18) {
                heading("Coin Jars")
                Spacer()
                Button { go(.history) } label: { Label("History",systemImage:"clock.arrow.circlepath") }
                    .fontWeight(.medium)
                Button { go(.new) } label: { Label("New jar",systemImage:"plus") }
                    .buttonStyle(ActionStyle(main:true))
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(book.jars) { item in
                            card(item).id(item.id)
                        }
                        if book.jars.count < 3 {
                            recent
                        }
                    }
                }
                .onAppear {
                    if let id = book.selected, book.jars.count > 3 { proxy.scrollTo(id,anchor: .center) }
                }
            }
            if let jar {
                HStack(spacing: 10) {
                    VStack(alignment:.leading,spacing: 2) {
                        Text("Focused jar").font(.system(size: 12)).foregroundStyle(Color.muted)
                        Text(jar.label).font(.system(size:16,weight:.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    Button { go(.withdraw) } label: { Label("Withdraw",systemImage:"minus") }
                        .buttonStyle(ActionStyle()).disabled(jar.saved == 0).opacity(jar.saved == 0 ? 0.54 : 1)
                    Button { go(.deposit) } label: { Label("Deposit",systemImage:"plus") }
                        .keyboardShortcut(.defaultAction).buttonStyle(ActionStyle(main:true))
                }
            }
        }
    }

    func card(_ item: Jar) -> some View {
        let active = item.id == book.selected
        let art: CGFloat = book.jars.count == 1 ? 162 : 120
        return HStack(spacing: 14) {
            JarArt(size: art,jar: item,drop: store.drop)
                .id(store.drop?.jar == item.id ? store.drop?.id : nil)
            VStack(alignment: .leading,spacing: 8) {
                HStack(spacing: 8) {
                    Text(item.label).font(.system(size: 19,weight:.semibold,design:.serif)).lineLimit(2).minimumScaleFactor(0.78)
                        .help(item.label)
                    Spacer(minLength: 0)
                    Button { store.book.selected = item.id } label: {
                        Label(active ? "On Dock" : "Pin",systemImage:active ? "pin.fill" : "pin")
                            .font(.system(size:12,weight:.semibold)).frame(height:24)
                            .foregroundStyle(active ? Color.pine : Color.muted)
                    }.fixedSize().help("Focus this jar on the Dock")
                    Button {
                        store.book.selected = item.id
                        go(.edit)
                    } label: {
                        Image(systemName:"pencil").font(.system(size:16,weight:.medium)).frame(width:24,height:24)
                    }.accessibilityLabel("Edit " + item.label)
                }
                let balance = item.unit.show(item.saved)
                let target = "of " + item.unit.show(item.target)
                let vertical = balance.count + target.count > 24
                let amounts = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
                HStack(spacing: 6) {
                    amounts {
                        Text(balance).font(.system(size:22,weight:.semibold))
                        Text(target).font(.system(size:14,weight:.medium)).foregroundStyle(Color.muted)
                    }
                    Spacer(minLength: 0)
                    Text(item.percent).font(.system(size:17,weight:.bold))
                        .foregroundStyle(item.fill == 1 ? Color.pine : Color.clay).fixedSize()
                }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.76)
                Meter(fill: item.fill).frame(height: 6)
                TimelineView(.periodic(from: .now,by: 60)) { tick in
                    let narrow = item.pace(at: tick.date).count > 23 && item.due != nil
                    let paceLayout = narrow ? AnyLayout(VStackLayout(alignment: .leading,spacing: 2)) : AnyLayout(HStackLayout(spacing: 4))
                    paceLayout {
                        Text(item.pace(at: tick.date)).fontWeight(.semibold)
                            .foregroundStyle(item.fill == 1 ? Color.pine : Color.ink)
                        if !narrow { Spacer(minLength: 0) }
                        if let due = item.due {
                            Label(due.label,systemImage:"calendar")
                        } else {
                            Text("No deadline")
                        }
                    }.font(.system(size:13)).foregroundStyle(Color.muted).lineLimit(1).minimumScaleFactor(0.81)
                }
            }.padding(.trailing,8)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius:17).fill(Color.paper))
        .overlay(RoundedRectangle(cornerRadius:17).strokeBorder(active ? Color.pine : Color.ink.opacity(0.11),lineWidth:active ? 1.8 : 1))
        .contentShape(Rectangle())
        .onTapGesture { store.book.selected = item.id }
    }

    var recent: some View {
        let entries = book.history
        return VStack(alignment:.leading,spacing: 9) {
            Text("Recent activity").font(.system(size:17,weight:.semibold,design:.serif))
            if entries.isEmpty {
                Text("Make a deposit to start filling your jar.").foregroundStyle(Color.muted)
            }
            ForEach(entries.prefix(book.jars.count == 1 ? 3 : 1),id: \.1.id) { pair in
                entryRow(pair.0,pair.1)
            }
        }.frame(maxWidth:.infinity,alignment:.leading).padding(8)
    }
    func entryRow(_ jar: Jar,_ entry: Entry) -> some View {
        let added = entry.amount > 0
        let tone: Color = added ? .pine : .clay
        return HStack(spacing:10) {
            Image(systemName: added ? "arrow.down.left" : "arrow.up.right")
                .font(.system(size:16,weight:.semibold)).foregroundStyle(tone)
                .frame(width:32,height:32).background(Circle().fill(tone.opacity(0.1)))
            VStack(alignment:.leading,spacing: 4) {
                Text(jar.label).fontWeight(.semibold).lineLimit(2)
                Text((added ? "Deposit" : "Withdrawal") + " · " + entry.time.formatted(.dateTime.locale(Locale(identifier:"en_US")).month().day().year().hour().minute()))
                    .font(.system(size:12)).foregroundStyle(Color.muted)
            }
            Spacer(minLength:0)
            Text((added ? "+" : "−") + jar.unit.show(abs(entry.amount)))
                .font(.system(size:16,weight:.semibold)).monospacedDigit().foregroundStyle(tone).fixedSize()
        }.padding(11).background(RoundedRectangle(cornerRadius:12).fill(Color.paper))
    }
    var history: some View {
        let items = book.history.filter { filter == nil || filter == $0.0.id }
        return VStack(alignment:.leading,spacing:16) {
            back
            HStack {
                heading("History")
                Spacer()
                Picker("Show",selection:$filter) {
                    Text("All jars").tag(nil as UUID?)
                    ForEach(book.jars) { item in Text(item.label).tag(Optional(item.id)) }
                }.pickerStyle(.menu).buttonStyle(.bordered).frame(width:208)
            }
            if items.isEmpty {
                Spacer()
                VStack(spacing:14) {
                    JarArt(size:130,jar:nil)
                    Text("No transactions yet").font(.headline)
                    Text("Your deposits and withdrawals will appear here.").foregroundStyle(Color.muted)
                }.frame(maxWidth:.infinity)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing:8) {
                        ForEach(items,id: \.1.id) { pair in entryRow(pair.0,pair.1) }
                    }
                }
            }
        }
    }

    func field(_ title: String, _ value: Binding<String>, amount: Bool = false) -> some View {
        TextField(title,text: Binding(get:{ value.wrappedValue },set:{ value.wrappedValue = String($0.prefix(amount ? 32 : 28)) }))
            .textFieldStyle(.plain)
            .font(.system(size: amount ? 19 : 16,weight:.medium))
            .padding(.horizontal,12).frame(height:42)
            .background(RoundedRectangle(cornerRadius:10).fill(Color.paper))
            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(Color.ink.opacity(0.21)))
    }
    @ViewBuilder var validation: some View {
        if attempted, let error = book.error {
            Text(error).foregroundStyle(Color.clay).font(.system(size:13,weight:.medium))
        }
    }
    var editor: some View {
        let editing = page == .edit
        let first = jar == nil
        return VStack(alignment:.leading,spacing:16) {
            HStack {
                heading(first ? "Coin Jars" : editing ? "Edit jar" : "New jar")
                Spacer()
                if !first { Button("Cancel") { go(.list) }.fontWeight(.medium) }
            }
            HStack(spacing:18) {
                JarArt(size: 128,jar: editing ? jar : nil)
                VStack(alignment:.leading,spacing:8) {
                    Text(first ? "Create your first jar" : editing ? "Your goal" : "Start saving")
                        .font(.system(size:21,weight:.semibold,design:.serif))
                    Text(editing ? "Changing the target keeps every deposit and withdrawal." : "Choose a target. Add a date to see how much to save each week.")
                        .foregroundStyle(Color.muted).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
                }
            }
            VStack(alignment:.leading,spacing:7) {
                Text("Jar name").fontWeight(.semibold)
                field("What are you saving for?", $store.book.draft.label)
            }
            VStack(alignment:.leading,spacing:7) {
                Text("Target amount").fontWeight(.semibold)
                HStack(spacing:10) {
                    field("0", $store.book.draft.number, amount:true)
                    Picker("Currency",selection:$store.book.draft.unit) {
                        ForEach(UnitOfMoney.allCases,id:\.self) { u in Text(u.rawValue).tag(u) }
                    }.pickerStyle(.menu).buttonStyle(.bordered).labelsHidden().frame(width:94)
                        .disabled(editing && jar?.entries.isEmpty == false)
                }
            }
            HStack {
                Toggle("Target date",isOn:$store.book.draft.dated).toggleStyle(.switch)
                Spacer()
                if draft.dated {
                    DatePicker("Target date",selection:Binding(get:{ draft.due.date() },set:{ store.book.draft.due = Day($0) }),displayedComponents:.date)
                        .labelsHidden().datePickerStyle(.compact)
                } else { Text("Optional").foregroundStyle(Color.muted) }
            }.frame(height:32)
            validation
            Spacer(minLength:0)
            HStack {
                if editing {
                    Button("Delete jar") { go(.remove) }.foregroundStyle(Color.clay)
                    Spacer()
                }
                Button { commit() } label: {
                    Text(editing ? "Save changes" : "Create jar").frame(maxWidth:editing ? nil : .infinity)
                }.keyboardShortcut(.defaultAction).buttonStyle(ActionStyle(main:true))
            }
        }
    }
    @ViewBuilder var transaction: some View {
        if let jar {
            let adding = page == .deposit
            let word = adding ? "Deposit" : "Withdraw"
            VStack(alignment:.leading,spacing:16) {
                HStack {
                    heading(word)
                    Spacer()
                    Button("Cancel") { go(.list) }
                }
                Spacer(minLength:0)
                HStack(spacing:18) {
                    JarArt(size:176,jar:jar)
                    VStack(alignment:.leading,spacing:10) {
                        Text(jar.label).font(.system(size:21,weight:.semibold,design:.serif)).lineLimit(2)
                        Text(jar.unit.show(jar.saved)).font(.system(size:28,weight:.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.68)
                        Text("of " + jar.unit.show(jar.target) + "  ·  " + jar.percent).lineLimit(1).minimumScaleFactor(0.8)
                        Meter(fill:jar.fill).frame(height:7)
                    }
                }
                Spacer(minLength:0)
                Text("Amount (" + jar.unit.rawValue + ")").fontWeight(.semibold)
                field("0", $store.book.draft.number, amount:true)
                if let amount = jar.unit.parse(draft.number), book.error == nil {
                    let total = jar.saved + (adding ? amount : -amount)
                    Text("New balance  " + jar.unit.show(total)).foregroundStyle(Color.pine).fontWeight(.medium)
                } else if attempted { validation }
                else { Text("Current balance  " + jar.unit.show(jar.saved)).foregroundStyle(Color.muted) }
                Spacer(minLength:0)
                Button { commit() } label: { Text(word).frame(maxWidth:.infinity) }
                    .keyboardShortcut(.defaultAction).buttonStyle(ActionStyle(main:true))
            }
        }
    }
    @ViewBuilder var removal: some View {
        if let jar {
            VStack(spacing:20) {
                JarArt(size:168,jar:jar)
                heading("Delete this jar?")
                Text("“" + jar.label + "” and its entire history will be permanently deleted.").multilineTextAlignment(.center)
                HStack {
                    Button("Cancel") { go(.edit) }.buttonStyle(ActionStyle())
                    Button("Delete jar") { store.book.remove() }.buttonStyle(ActionStyle(main:true,destructive:true))
                }
            }
        }
    }
}
