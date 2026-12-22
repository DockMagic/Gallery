import DockMagicKit
import SwiftUI

enum SectionTab: String, CaseIterable {
    case day = "Day", week = "Week", month = "Month", lists = "Lists"
    var tint: Color {
        switch self {
        case .day: Color(0xb74e2b)
        case .week: Color(0x407668)
        case .month: Color(0xad6b1b)
        case .lists: Color(0x556a85)
        }
    }
}
struct Location {
    var tab: SectionTab = .day
    var date = Date()
    var list: UUID?
}
struct PlannerPopup: View {
    let c: PopupContext
    @ObservedObject var store: BinderStore
    @State var place: Location
    @State var query: String
    @State var selectedHit = 0
    @State var fold = 0.0
    @State var forward = true
    @State var turning = false
    @State var notice = ""
    @State var undoCarry: Book?
    @State var target: String?
    @State var showExport = false
    @State var confirmList: UUID?
    @FocusState var searchActive: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    init(c: PopupContext) {
        self.c = c
        let sample = c.previewState == .empty ? Book() : Book.sample
        store = c.isPreview ? BinderStore(preview:sample) : .shared
        let tab = SectionTab(rawValue:c.previewExample ?? "") ?? .day
        let previewDate = Dates.demo
        _fold = State(initialValue:c.previewExample == "Page turn" ? 0.64 : 0)
        _showExport = State(initialValue:c.previewExample == "Export")
        _place = State(initialValue:Location(tab:tab,date:c.isPreview ? previewDate : Date(),list:nil))
        _query = State(initialValue:c.previewExample == "Search" ? "studio" : "")
    }
    var today: Date { c.isPreview ? Dates.demo : Date() }
    var day: Date { place.date }
    var page: Page { store.book[day] }
    var searching: Bool { !query.clean.isEmpty }
    var failed: Bool { c.isPreview ? c.previewState == .failed : store.loadFailed }
    var loaded: Bool { store.ready && c.previewState != .loading && !failed }
    var body: some View {
        ZStack {
            Leather()
            VStack(spacing:0) {
                toolbar.frame(height:54)
                ZStack(alignment:.trailing) {
                    tabs
                    ZStack {
                        ForEach([4,2,0],id:\.self) { n in
                            HStack(spacing:0) { Sheet(left:true); Sheet(left:false) }
                                .shadow(color:.black.opacity(0.45),radius:1,y:1)
                                .offset(y:CGFloat(n))
                        }
                        HStack(spacing:0) { leaf(true); leaf(false) }
                            .shadow(color:.black.opacity(abs(fold)*0.34),radius:abs(fold)*9,x:(forward ? 1 : -1)*fold*11,y:3)
                        BindingRings()
                    }
                    .shadow(color:.black.opacity(0.24),radius:2,y:2)
                    .padding(.trailing,34)
                }.padding(.leading,18).padding(.trailing,14).padding(.bottom,21)
            }
            if showExport { exportPanel }
        }
        .font(.system(size:14)).foregroundStyle(Color.ink)
        .buttonStyle(.plain).textFieldStyle(.plain).tint(Color.brick)
        .environment(\.colorScheme,.light)
        .environment(\.locale,Locale(identifier:"en_US"))
        .onChange(of:query) { _,_ in selectedHit = 0 }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in
            if Dates.key(day) == Dates.key(Dates.add(today,-1)) { place.date = today }
        }
    }
    var toolbar: some View {
        HStack(spacing:14) {
            Image(systemName:"sun.max").font(.system(size:20)).foregroundStyle(Color(0xffd492))
            Text("Binder Planner").font(.custom("Georgia-Italic",size:21))
            Spacer()
            if store.saveFailed {
                Button("Unsaved · Retry") { store.save() }.font(.system(size:12,weight:.bold))
            } else {
                HStack(spacing:6) {
                    Image(systemName:"magnifyingglass").font(.system(size:12))
                    TextField("",text:$query)
                        .accessibilityLabel("Search everything")
                        .overlay(alignment:.leading) {
                            if query.isEmpty {
                                Text("Search everything").foregroundStyle(Color.linen.opacity(0.9)).allowsHitTesting(false)
                            }
                        }
                        .focused($searchActive).font(.system(size:13)).tint(.linen)
                    if searching { Button { query = "" } label:{ Image(systemName:"xmark.circle.fill") }.accessibilityLabel("Clear search") }
                }.padding(.horizontal,10).frame(width:186,height:29).background(.black.opacity(0.23),in:Capsule())
                .overlay(Capsule().strokeBorder(Color.linen.opacity(0.27)))
            }
            Button("Today") { go(.day,today) }
            Button { showExport = true } label:{
                Label("Export week",systemImage:"square.and.arrow.up").frame(height:30)
            }
        }.font(.system(size:13,weight:.semibold)).foregroundStyle(Color.linen)
        .shadow(color:.black.opacity(0.36),radius:1,y:1)
        .padding(.horizontal,24).disabled(!loaded)
    }
    var tabs: some View {
        VStack(spacing:6) {
            ForEach(SectionTab.allCases,id:\.self) { tab in
                let active = tab == place.tab && !searching
                Button { go(tab,day) } label:{
                    Text(tab.rawValue).font(serif(15,bold:active))
                        .foregroundStyle(Color.white).frame(width:86,height:32)
                        .rotationEffect(.degrees(90)).frame(width:32,height:86)
                        .padding(.leading,active ? 9 : 4)
                        .background(tab.tint.gradient,in:RoundedRectangle(cornerRadius:6))
                        .overlay(alignment:.trailing) { if active { Capsule().fill(.white.opacity(0.8)).frame(width:2,height:35).padding(.trailing,3) } }
                        .shadow(color:.black.opacity(0.4),radius:2,y:2)
                }.padding(.trailing,active ? 0 : 4)
            }
        }.padding(.bottom,62).disabled(!loaded)
    }
    func leaf(_ left: Bool) -> some View {
        let amount = (forward != left) ? max(fold,0) : max(-fold,0)
        return ZStack {
            Sheet(left:left)
            if loaded {
                content(left)
                    .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                    .padding(.leading,left ? 21 : 31).padding(.trailing,left ? 31 : 21)
                    .padding(.vertical,21)
                if left && !notice.isEmpty { message }
            } else if left {
                VStack(spacing:16) {
                    Image(systemName:failed ? "exclamationmark.circle" : "book").font(.title)
                    Text(failed ? "Couldn’t open your pages" : "Opening your pages").font(serif(19))
                    if failed { Button("Try again") { Task { await store.load() } }.foregroundStyle(Color.brick) }
                }
            } else { VStack { Spacer(); Ridge().frame(height:118) } }
        }
        .clipShape(RoundedRectangle(cornerRadius:6))
        .overlay {
            LinearGradient(colors:[.black.opacity(0.26),.clear,.white.opacity(0.16),.black.opacity(0.10)],
                           startPoint:left ? .trailing : .leading,endPoint:left ? .leading : .trailing)
                .opacity(amount).allowsHitTesting(false)
        }
        .modifier(TurnSheet(left:left,amount:amount))
        .allowsHitTesting(!turning)
    }
    @ViewBuilder func content(_ left: Bool) -> some View {
        if searching { searchPage(left) }
        else {
            switch place.tab {
            case .day: if left { schedule } else { journal }
            case .week: weekPage(left)
            case .month: if left { monthPage } else { agenda }
            case .lists: listsPage(left)
            }
        }
    }
    func go(_ tab: SectionTab,_ date: Date,list: UUID? = nil) {
        guard !turning else { return }
        let next = Location(tab:tab,date:date,list:list ?? place.list)
        let before = SectionTab.allCases.firstIndex(of:place.tab) ?? 0
        let after = SectionTab.allCases.firstIndex(of:tab) ?? 0
        forward = before == after ? date >= day : after > before
        notice = ""
        undoCarry = nil
        searchActive = false
        if reduced || searching || (tab == place.tab && Dates.key(day) == Dates.key(date)) || (tab == .month && place.tab == tab && Dates.calendar.isDate(day,equalTo:date,toGranularity:.month)) {
            place = next
            query = ""
            return
        }
        turning = true
        withAnimation(.easeIn(duration:0.18),completionCriteria:.logicallyComplete) { fold = 1 } completion: {
            var t = Transaction(animation:nil)
            t.disablesAnimations = true
            withTransaction(t) {
                place = next
                query = ""
                fold = -1
            }
            Task { @MainActor in
                await Task.yield()
                withAnimation(.easeOut(duration:0.23),completionCriteria:.logicallyComplete) { fold = 0 } completion: { turning = false }
            }
        }
    }
    func navigate(_ n: Int) {
        let next = place.tab == .month ? Dates.calendar.date(byAdding:.month,value:n,to:day) ?? day : Dates.add(day,place.tab == .week ? n*7 : n)
        go(place.tab,next)
    }
    var arrows: some View {
        HStack(spacing:3) {
            ForEach([-1,1],id:\.self) { n in
                Button { navigate(n) } label:{
                    Image(systemName:n < 0 ? "chevron.left" : "chevron.right")
                        .font(.system(size:13,weight:.semibold)).frame(width:27,height:28).contentShape(Rectangle())
                }.accessibilityLabel((n < 0 ? "Previous " : "Next ") + place.tab.rawValue.lowercased())
            }
        }.foregroundStyle(Color.brick)
    }
    var message: some View {
        VStack {
            Spacer()
            HStack {
                Text(notice).font(.system(size:12,weight:.medium))
                Spacer()
                if let previous = undoCarry {
                    Button("Undo") { store.book = previous; changed() }.bold()
                }
                Button { changed() } label:{ Image(systemName:"xmark").frame(width:20,height:22) }.accessibilityLabel("Dismiss")
            }.padding(10).foregroundStyle(Color.white).background(Color.pine,in:RoundedRectangle(cornerRadius:7))
        }.padding(22)
    }
    func changed() { notice = ""; undoCarry = nil }
    var exportPanel: some View {
        let dates = Dates.week(day)
        return ZStack {
            Color.black.opacity(0.34).onTapGesture { showExport = false }
            VStack(spacing:18) {
                Text("Export week").font(serif(24,bold:true))
                Text(Dates.label(dates[0],"MMM d, yyyy") + " – " + Dates.label(dates[6],"MMM d, yyyy"))
                HStack(spacing:12) {
                    ForEach(["PDF","Text"],id:\.self) { kind in
                        Button {
                            showExport = false
                            changed()
                            Task {
                                do {
                                    let pdf = kind == "PDF"
                                    let data = pdf ? try store.book.pdf(day) : Data(store.book.report(day).utf8)
                                    try await DM.saveFile(name:"Week-" + Dates.key(dates[0]) + (pdf ? ".pdf" : ".txt"),data:data)
                                    notice = "Week exported"
                                } catch DMError.cancelled {} catch DMError.permissionDenied {
                                    notice = "Allow file saving to export."
                                } catch { notice = "Couldn’t save this week." }
                            }
                        } label: { Text(kind + " file").frame(width:106,height:36).foregroundStyle(.white).background(Color.pine,in:RoundedRectangle(cornerRadius:6)) }
                    }
                }
                Button("Cancel") { showExport = false }
            }.padding(30).background(RoundedRectangle(cornerRadius:10).fill(Color.linen).shadow(radius:12))
        }
    }
}

// Project each half of the turn around the inside edge. The outer corner
// lifts as the page rises, while the punched edge stays on the spine.
struct TurnSheet: GeometryEffect {
    let left: Bool
    var amount: Double
    var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        let angle = min(1,max(0,amount)) * Double.pi / 2
        let width = max(0.001,cos(angle))
        let rise = sin(angle) * 9
        let slope = (left ? rise : -rise) / max(1,size.width)
        return ProjectionTransform(CGAffineTransform(a:width,b:slope,c:0,d:1,
            tx:left ? size.width*(1-width) : 0,ty:left ? -rise : 0))
    }
}
