import SwiftUI
import DockMagicKit

struct PaperButton: ButtonStyle {
    var fill: Color = .paper
    var foreground: Color = .ink
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(type(13,.bold)).foregroundStyle(foreground)
            .padding(.horizontal,13).frame(height:34)
            .background {
                RoundedRectangle(cornerRadius:10).fill(fill)
                    .shadow(color:.ink.opacity(0.26),radius:1,y:configuration.isPressed ? 0 : 2)
            }
            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(Color.ink.opacity(0.16)))
            .offset(y:configuration.isPressed ? 1 : 0)
    }
}

struct PaperField: View {
    let label: String
    @Binding var value: String
    var suffix: String = ""
    var body: some View {
        HStack(spacing:3) {
            TextField("",text:$value,prompt:Text(label).foregroundColor(.umber.opacity(0.8)))
                .textFieldStyle(.plain).accessibilityLabel(label)
            if !suffix.isEmpty { Text(suffix).foregroundStyle(Color.umber) }
        }.font(type(14)).padding(.horizontal,10).frame(height:33)
            .background(Color(0xFFFCF0),in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(Color.umber.opacity(0.36)))
    }
}

struct TablePopup: View {
    let c: PopupContext
    @ObservedObject var model = TableModel.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var filter: Course?
    @State var query = ""
    @State var deleting = false
    @State var warning = ""
    @State var copyNote = ""
    @State var carried: Dish?
    @State var point = CGPoint.zero
    var book: Book { c.isPreview ? Example.book(c.previewState,c.previewExample) : model.book }
    var plan: Lunch { book.lunch }
    var phase: Phase { c.isPreview ? Example.phase(c.previewState) : model.phase }
    var editing: Bool { book.ticket != nil || book.settings != nil || plan.guests == 0 }
    var searchTerm: String { c.isPreview && c.previewExample == "Allergen search" ? "nuts" : query.clean }
    var cue: Landing? { c.isPreview || reduce ? nil : model.landing }
    static let cloth = CGRect(x:16,y:76,width:668,height:224)
    static func destination(_ point: CGPoint) -> Course? {
        guard cloth.contains(point) else { return nil }
        let index = Int((point.x-cloth.minX)/(cloth.width/6))
        return Course.allCases.indices.contains(index) ? Course.allCases[index] : nil
    }
    func start(_ d: Dish? = nil, _ course: Course = .main) {
        guard !editing, phase == .ready else { return }
        warning = ""
        deleting = false
        model.change { $0.ticket = Ticket(d,course:course) }
    }
    func drag(_ dish: Dish) -> some Gesture {
        DragGesture(minimumDistance:5,coordinateSpace:.named("oak"))
            .onChanged { value in
                guard !editing else { return }
                carried = dish
                point = value.location
            }
            .onEnded { value in
                defer { carried = nil }
                guard !editing, let dest = Self.destination(value.location), dest != dish.course else { return }
                var moved = dish
                moved.course = dest
                filter = nil
                model.place(moved,animate:false)
            }
    }

    var body: some View {
        ZStack(alignment:.topLeading) {
            Oak()
            VStack(spacing:0) {
                header.frame(height:76)
                cloth.frame(width:668,height:224)
                lower.padding(.top,14).padding(.bottom,16)
            }.padding(.horizontal,16)
            if let carried {
                Placed(dish:carried).frame(width:74,height:74)
                    .rotationEffect(.degrees(reduce ? 0 : -10))
                    .position(x:min(660,max(40,point.x)),y:min(580,max(40,point.y)))
                    .allowsHitTesting(false)
            }
        }
        .frame(width:700,height:620)
        .coordinateSpace(name:"oak")
        .foregroundStyle(Color.ink).font(type(13))
        .environment(\.colorScheme,.light).tint(.redInk)
        .task { if !c.isPreview { await model.load() } }
        .onChange(of:plan) { _,_ in copyNote = "" }
        .onChange(of:query) { _,_ in copyNote = "" }
    }

    var header: some View {
        HStack(spacing:10) {
            Text("Potluck Table").font(serif(29)).tracking(-0.6)
            Canvas { g,_ in
                let sprig = Paint(g:g)
                sprig.line([3,30,20,20,39,8],0x45642C,2.5)
                sprig.leaf(11,18,-14)
                sprig.leaf(21,25,80,0x709631)
                sprig.leaf(25,11,8,0x659040)
                sprig.leaf(36,12,55)
            }.frame(width:48,height:36)
            Spacer()
            if phase == .ready && !editing {
                Button { warning = ""; model.change { $0.settings = Targets($0.lunch) } } label:{
                    Label(quantity(plan.guests,"guest") + " · Targets",systemImage:"slider.horizontal.3")
                }.buttonStyle(PaperButton())
                Button { start(nil,filter ?? plan.shortage?.course ?? .main) } label:{
                    Label("Add dish",systemImage:"plus")
                }.buttonStyle(PaperButton(fill:.redInk,foreground:.paper))
            } else if phase == .ready {
                Text(book.ticket != nil ? "Dish details" : "Guests & targets").font(serif(18))
            }
        }
    }

    var cloth: some View {
        ZStack {
            RoundedRectangle(cornerRadius:18).fill(Color(0xAA4732)).offset(y:4)
                .shadow(color:.ink.opacity(0.45),radius:5,y:3)
            Gingham(pitch:13).clipShape(RoundedRectangle(cornerRadius:18))
            RoundedRectangle(cornerRadius:14).inset(by:5)
                .stroke(Color.paper.opacity(0.9),style:StrokeStyle(lineWidth:1.6,dash:[5,3]))
            HStack(spacing:0) {
                ForEach(Course.allCases) { course in
                    zone(plan.count(course)).frame(width:668/6.0,height:206)
                        .background {
                            if carried != nil && Self.destination(point) == course {
                                RoundedRectangle(cornerRadius:12).fill(Color.paper.opacity(0.58))
                                    .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(Color.basil,lineWidth:3))
                            }
                        }
                }
            }
        }
    }
    func zone(_ count: Count) -> some View {
        let ready = phase == .ready && plan.guests > 0
        let selected = filter == count.course && !editing
        return VStack(spacing:0) {
            Button {
                filter = selected ? nil : count.course
                copyNote = ""
            } label:{
                VStack(spacing:2) {
                    Text(count.course.title).font(serif(16))
                    if ready {
                        Text(String(count.total) + " of " + String(count.target)).font(type(12,.bold)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.84)
                    }
                }.foregroundStyle(selected ? Color.paper : Color.ink)
                    .frame(width:98,height:46)
                    .background {
                        RoundedRectangle(cornerRadius:7).fill(selected ? Color.basil : Color.paper)
                            .shadow(color:.ink.opacity(0.32),radius:1,y:2)
                    }
            }.buttonStyle(.plain).allowsHitTesting(!editing && ready)
            plates(count)
                .frame(width:110,height:115)
            if ready {
                Text(count.status).font(type(12,.heavy)).lineLimit(1).minimumScaleFactor(0.85)
                    .foregroundStyle(count.gap > 0 ? Color.redInk : Color.basil)
                    .padding(.horizontal,9).frame(height:26)
                    .background(Color.paper,in:Capsule())
                    .overlay(Capsule().strokeBorder(count.gap > 0 ? Color.redInk : Color.basil,lineWidth:1.3))
            } else {
                Capsule().fill(Color.paper.opacity(0.7)).frame(width:68,height:5).padding(.vertical,10.5)
            }
        }
    }

    func plates(_ count: Count) -> some View {
        let items = count.dishes
        let visible = Array(items.prefix(2))
        let gap = !items.isEmpty && count.gap > 0
        let multiple = items.count > 1
        return ZStack {
            if items.isEmpty {
                Button { start(nil,count.course) } label:{
                    Placed(dish:nil).frame(width:84,height:84)
                }.buttonStyle(.plain).allowsHitTesting(!editing && phase == .ready)
                    .accessibilityLabel("Add to " + count.course.title)
            }
            if gap {
                Button { start(nil,count.course) } label:{
                    let size = 35 + 21 * CGFloat(count.gap) / CGFloat(max(1,count.target))
                    Placed(dish:nil).frame(width:size,height:size)
                }.buttonStyle(.plain).allowsHitTesting(!editing)
                    .offset(x:29,y:30).accessibilityLabel("Add to " + count.course.title)
            }
            ForEach(visible.reversed()) { d in
                let top = items.first?.id == d.id
                let flying = cue?.dish.id == d.id
                let ratio = CGFloat(d.portions) / CGFloat(max(1,count.target))
                let side: CGFloat = top ? (multiple ? 60 : gap ? 65 : 82) + 11*min(1,ratio) : 49 + 7*min(1,ratio)
                Placed(dish:d,flight:flying ? 56 : 0)
                    .frame(width:side,height:side)
                    .id(flying ? cue?.id : nil)
                    .opacity(carried?.id == d.id ? 0.16 : 1)
                    .contentShape(Circle())
                    .onTapGesture { start(d) }
                    .simultaneousGesture(drag(d))
                    .help("\(d.name) · \(d.who) · \(quantity(d.portions,"portion"))")
                    .accessibilityLabel("Edit " + d.name)
                    .offset(x:top ? (gap || multiple ? -12 : 0) : 22,y:top ? (multiple ? 14 : gap ? -11 : 0) : -22)
            }
            if items.count > visible.count {
                Button("+\(items.count-visible.count)") { filter = count.course; query = "" }
                    .buttonStyle(.plain).font(type(12,.heavy)).foregroundStyle(Color.paper)
                    .padding(5).background(Color.ink,in:Capsule()).offset(x:28,y:0)
                    .allowsHitTesting(!editing)
            }
        }
    }

    var lower: some View {
        VStack(spacing:8) {
            if phase != .ready {
                Spacer()
                Text(phase == .loading ? "Opening the table" : "Couldn’t read the lunch plan").font(serif(21))
                Text(phase == .loading ? "Looking for saved dishes on this Mac." : "Your saved table has been left untouched.")
                if phase == .failed {
                    Button("Try again") { Task { await model.load() } }.buttonStyle(PaperButton())
                }
                Spacer()
            } else {
                if let error = model.saveError, !c.isPreview {
                    HStack {
                        Text(error).foregroundStyle(Color.redInk)
                        Button("Retry save") { model.retry() }.buttonStyle(.plain).underline()
                    }
                }
                if let t = book.ticket { ticketForm(t) }
                else if let s = book.settings { targets(s) }
                else if plan.guests == 0 { targets(Targets(plan)) }
                else { ledger }
            }
        }
        .padding(.horizontal,18).padding(.vertical,14)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background {
            RoundedRectangle(cornerRadius:15).fill(Color.paper)
                .shadow(color:.ink.opacity(0.32),radius:3,y:3)
        }
        .overlay(RoundedRectangle(cornerRadius:12).inset(by:5).stroke(Color.umber.opacity(0.23)))
    }
}
