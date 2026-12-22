import SwiftUI
import DockMagicKit

enum SectionName: String, CaseIterable {
    case orbit = "Orbit", list = "List", yearly = "Yearly", scenario = "What if"
    var symbol: String {
        switch self {
        case .orbit: "circle.hexagongrid"
        case .list: "list.bullet"
        case .yearly: "chart.pie"
        case .scenario: "switch.2"
        }
    }
}

struct ActionStyle: ButtonStyle {
    var prominent = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold))
            .foregroundStyle(prominent ? Color.deep : Color.ice)
            .padding(.horizontal,14).frame(height:34)
            .background(prominent ? Color.tide : Color.pool,in:Capsule())
            .opacity(configuration.isPressed ? 0.65 : 1)
            .contentShape(Capsule())
    }
}

struct Metric: View {
    let title: String
    let value: String
    var tint: Color = .ice
    var right = false
    var body: some View {
        VStack(alignment:right ? .trailing : .leading,spacing:3) {
            Text(title).font(.system(size:12,weight:.medium)).foregroundStyle(Color.foam)
            Text(value).font(.system(size:30,weight:.bold,design:.rounded)).monospacedDigit()
                .foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.52)
        }.frame(maxWidth:.infinity,alignment:right ? .trailing : .leading)
    }
}

struct OrbitPopup: View {
    let c: PopupContext
    @ObservedObject var state = OrbitState.shared
    @State var current = SectionName.orbit
    @State var selected: UUID?
    @State var confirmDelete = false
    @State var page = 0
    var today: Day { state.today }
    var mode: SectionName { SectionName(rawValue:c.previewExample ?? "") ?? current }
    var preview: (Face,Ledger) { display(c.previewState,c.previewExample,today) }
    var face: Face { c.isPreview ? preview.0 : state.face }
    var book: Ledger { c.isPreview ? preview.1 : state.book }
    var draft: Draft? { c.isPreview ? (c.previewExample == "Add" ? Draft() : nil) : state.book.draft }
    var body: some View {
        VStack(spacing:14) {
            header
            if !c.isPreview && state.unsaved {
                Button("Changes not saved · Retry") { state.save() }.buttonStyle(.plain).foregroundStyle(Color.gold)
            } else if !c.isPreview, let error = state.alertError {
                Button(error) { state.sync() }.buttonStyle(.plain).foregroundStyle(Color.gold)
            }
            if let draft { editor(draft) }
            else if face != .filled { welcome }
            else {
                tabs
                switch mode {
                case .orbit: orbit(book)
                case .list: list(book)
                case .yearly: yearly(book)
                case .scenario: scenario(book)
                }
            }
            footer
        }
        .padding(20).frame(width:c.size.width,height:c.size.height)
        .font(.system(size:14)).foregroundStyle(Color.ice)
        .background(Color.ocean).tint(Color.tide)
        .environment(\.colorScheme,.dark)
        .environment(\.locale,Locale(identifier:"en_US"))
        .task { if !c.isPreview { await state.load() } }
    }
    var header: some View {
        HStack(spacing:8) {
            Emblem(size:34)
            Text("Sub Orbit").font(.system(size:21,weight:.bold,design:.rounded))
            Spacer()
            if face == .filled && draft == nil {
                Button { begin(nil) } label: { Label("Add plan",systemImage:"plus") }
                    .buttonStyle(ActionStyle(prominent:true)).keyboardShortcut("n",modifiers:.command)
            }
        }.frame(height:34)
    }
    var tabs: some View {
        HStack(spacing:4) {
            ForEach(SectionName.allCases,id:\.self) { tab in
                Button { current = tab } label: {
                    HStack(spacing:6) {
                        Image(systemName:tab.symbol)
                        Text(tab.rawValue)
                    }.font(.system(size:13,weight:.semibold))
                        .frame(maxWidth:.infinity).frame(height:32)
                        .foregroundStyle(tab == mode ? Color.tide : Color.foam)
                        .background(tab == mode ? Color.pool : .clear,in:Capsule())
                        .contentShape(Capsule())
                }.buttonStyle(.plain)
            }
        }.padding(4).background(Color.deep,in:Capsule())
    }
    @ViewBuilder var footer: some View {
        if face == .filled || face == .empty {
            HStack(spacing:8) {
                Image(systemName:book.reminders && state.alertError == nil ? "bell" : "bell.slash")
                Text("Remind me two days before a charge")
                Toggle("Reminders",isOn:Binding(get:{ book.reminders },set:{
                    state.book.reminders = $0
                    state.save(syncAlerts:true)
                })).labelsHidden().toggleStyle(.switch).controlSize(.small)
                Spacer()
                Text(book.currency.rawValue).fontWeight(.semibold)
            }.font(.system(size:12)).foregroundStyle(Color.foam).frame(height:23)
        }
    }
    var welcome: some View {
        VStack(spacing:10) {
            Spacer(minLength:0)
            WelcomeArt(c:c)
            Text(face == .empty ? "Give your wallet its first planet" : face == .failed ? "Couldn’t open your plans" : "Loading your orbit")
                .font(.system(size:23,weight:.bold,design:.rounded))
            Text(face == .empty ? "Add a subscription to see what you spend each month\nand which charge is coming up next." : face == .failed ? "Your saved subscriptions haven’t been changed." : "Checking saved subscriptions and charge dates.")
                .multilineTextAlignment(.center).foregroundStyle(Color.foam).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
            if face != .loading {
                Button {
                    if face == .failed { Task { await state.load() } }
                    else { begin(nil) }
                } label: {
                    Label(face == .failed ? "Try again" : "Add subscription",systemImage:face == .failed ? "arrow.clockwise" : "plus")
                }.buttonStyle(ActionStyle(prominent:true)).padding(.top,10)
            }
            Spacer(minLength:0)
        }.frame(maxWidth:.infinity)
    }
    func orbit(_ b: Ledger) -> some View {
        let sorted = b.sorted(today,by:.date)
        let index = min(page,max(0,(sorted.count-1)/8))
        let batch = Array(sorted.dropFirst(index*8).prefix(8))
        let choice = batch.first { $0.id == selected } ?? batch.first
        return VStack(spacing:10) {
            if let next = sorted.first {
                HStack(spacing:12) {
                    Metric(title:"Monthly total",value:b.currency.money(b.monthly))
                    Metric(title:"Next charge · \(next.next(today).when(today))",value:b.currency.money(next.price),tint:.tide,right:true)
                }.padding(.horizontal,4)
            }
            Sky(c:c,plans:batch,peak:sorted.map(\.annual).max() ?? 1,today:today,selected:choice?.id) { selected = $0 }
            HStack {
                Text("Larger costs more per month · Closer renews sooner").font(.system(size:12)).foregroundStyle(Color.foam)
                if sorted.count > 8 {
                    Spacer()
                    Button { page = index-1 } label: { Image(systemName:"chevron.left").frame(width:22,height:22) }
                        .disabled(index == 0).accessibilityLabel("Previous planets")
                    Text("\(index+1)/\((sorted.count+7)/8)").font(.system(size:12))
                    Button { page = index+1 } label: { Image(systemName:"chevron.right").frame(width:22,height:22) }
                        .disabled((index+1)*8 >= sorted.count).accessibilityLabel("Next planets")
                }
            }.buttonStyle(.plain)
            if let plan = choice {
                HStack(spacing:10) {
                    Emblem(size:40,group:plan.group)
                    VStack(alignment:.leading,spacing:3) {
                        Text(plan.name).font(.system(size:16,weight:.semibold)).lineLimit(2).minimumScaleFactor(0.75).help(plan.name)
                        Text("\(plan.group.rawValue) · \(plan.cycle.rawValue)").font(.system(size:12)).foregroundStyle(Color.foam)
                    }
                    Spacer(minLength:0)
                    VStack(alignment:.trailing,spacing:3) {
                        Text(b.currency.money(plan.price)).font(.system(size:16,weight:.semibold)).monospacedDigit()
                        Text(plan.next(today).when(today)).font(.system(size:12)).foregroundStyle(Color.foam)
                    }.fixedSize()
                    Button("Edit") { begin(plan) }.buttonStyle(ActionStyle())
                }.padding(12).background(Color.deep,in:RoundedRectangle(cornerRadius:16))
            }
        }
    }
    func begin(_ plan: Plan?) {
        let currency = state.book.currency
        var draft = Draft(currency:currency)
        if let plan {
            draft = Draft(editing:plan.id,name:plan.name,price:currency.input(plan.price),cycle:plan.cycle,
                          start:plan.next(today),group:plan.group,currency:currency)
        }
        state.book.draft = draft
        state.save()
    }
}
