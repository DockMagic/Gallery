import SwiftUI
import DockMagicKit

struct BillSplitterPopup: View {
    let c: PopupContext
    @ObservedObject var book = DinnerBook.shared
    var body: some View {
        let failed = c.isPreview ? c.previewState == .failed : book.failed
        let loading = c.isPreview ? c.previewState == .loading : !book.ready && !failed
        let full = c.previewExample == "Full table"
        ZStack {
            Color.paper
            if failed || loading {
                Checks()
                VStack(spacing:14) {
                    Pie().frame(width:106,height:106)
                    Text("Bill Splitter").font(.custom("Georgia-BoldItalic",size:28))
                    Text(failed ? "Couldn’t open your saved bill." : "Setting the table…").font(.system(size:15))
                    if failed {
                        Button("Try again") { Task { await book.load() } }.buttonStyle(DinerButton())
                    }
                }.padding(36).background(Color.paper,in:RoundedRectangle(cornerRadius:22))
            } else {
                let example = Dinner.preview(c.previewState,full)
                DinnerView(dinner: c.isPreview ? .constant(example) : $book.dinner,
                           selected: full ? example.dishes.first?.id : nil)
            }
        }.foregroundStyle(Color.ink).preferredColorScheme(.light)
            .environment(\.colorScheme,.light)
            .overlay(alignment:.top) {
                if book.saveFailed && !c.isPreview {
                    Button("Couldn’t save • Retry") { book.save() }.buttonStyle(DinerButton()).padding(8)
                }
            }
    }
}

struct DinerButton: ButtonStyle {
    var fill: Color = .tomato
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.bold,design:.rounded))
            .padding(.horizontal,12).frame(height:34)
            .foregroundStyle(Color.white)
            .background(fill.opacity(configuration.isPressed ? 0.78 : 1),in:RoundedRectangle(cornerRadius:9))
            .opacity(enabled ? 1 : 0.53)
    }
}

struct DinnerView: View {
    @Binding var dinner: Dinner
    @State var selected: UUID?
    @State private var dragged: Dish?
    @State private var point = CGPoint.zero
    @State private var page = 0
    @State private var confirming = false
    @State private var copyLabel = "Copy summary"
    @State private var revision = 0
    @FocusState private var focus: Entry?
    @Environment(\.accessibilityReduceMotion) var reduce
    enum Entry { case guest, dish, price, tax, tip }

    var seats: [Guest] { Array(dinner.guests.dropFirst(page*8).prefix(8)) }
    var active: Dish? { dinner.dishes.first { $0.id == (dragged?.id ?? selected) } }
    var motion: Animation? { reduce ? nil : .easeInOut(duration:0.24) }
    func location(_ i: Int) -> CGPoint {
        let n = seats.count
        if n == 8 {
            // Leave room below each plate for its folded card.
            let xs: [CGFloat] = [0, 96, 135, 90, 0, -90, -135, -96]
            let ys: [CGFloat] = [-134, -100, -3, 94, 131, 94, -3, -100]
            return CGPoint(x:218+xs[i],y:281+ys[i])
        }
        let angle = CGFloat(i)*2*CGFloat.pi/CGFloat(max(1,n)) - (n == 2 ? 0 : CGFloat.pi/2)
        return CGPoint(x:218+131*cos(angle),y:281+131*sin(angle))
    }
    func target(_ p: CGPoint) -> Guest? {
        for (i,guest) in seats.enumerated() {
            let center = location(i)
            if hypot(center.x-p.x,center.y-p.y) < 52 { return guest }
        }
        return nil
    }

    var body: some View {
        let split = Split(dinner)
        ZStack(alignment:.topLeading) {
            HStack(spacing:0) {
                VStack(spacing:0) {
                    header.frame(height:58)
                    table(split).frame(width:436,height:446)
                    guestEditor.frame(height:66)
                }.frame(width:436)
                receipt(split).frame(width:276,height:570)
                    .background(Color.paper.shadow(.drop(color:.black.opacity(0.18),radius:5,x:-2,y:0)))
            }
            if let dragged {
                Text(dragged.name).font(.system(size:13,weight:.bold)).lineLimit(1)
                    .foregroundStyle(.white).frame(maxWidth:134).padding(8)
                    .background(Color.tomato,in:Capsule()).shadow(radius:4)
                    .position(x:min(624,max(86,point.x)),y:max(26,min(544,point.y-60)))
                    .allowsHitTesting(false)
            }
            if confirming { resetPanel }
        }.frame(width:712,height:570)
            .coordinateSpace(name:"check")
            .font(.system(size:13,design:.rounded))
            .buttonStyle(.plain)
            .onChange(of:dinner) { _,_ in copyLabel = "Copy summary" }
    }
    var header: some View {
        HStack(spacing:9) {
            Image(systemName:"fork.knife").font(.system(size:17,weight:.bold)).foregroundStyle(Color.paper)
                .frame(width:33,height:33).background(Color.tomato,in:Circle())
            Text("Bill Splitter").font(.custom("Georgia-BoldItalic",size:24)).foregroundStyle(Color.tomato)
            Spacer()
            if dinner.guests.count > 8 {
                Button { withAnimation(motion) { page = 1-page } } label: {
                    Label("Table \(page+1) of 2",systemImage:"arrow.left.arrow.right")
                        .font(.system(size:12,weight:.semibold)).frame(height:30)
                }
            }
            Button { confirming = true } label: {
                Label("New bill",systemImage:"arrow.counterclockwise").font(.system(size:12,weight:.semibold))
                    .foregroundStyle(Color.pine).frame(height:30)
            }
        }.padding(.horizontal,18)
    }
    var resetPanel: some View {
        ZStack {
            Color.ink.opacity(0.6).onTapGesture { confirming = false }
            VStack(spacing:18) {
                Text("Start a new bill?").font(.custom("Georgia-Bold",size:21))
                Text("This clears the guests, dishes, tax and tip.")
                HStack(spacing:22) {
                    Button("Cancel") { confirming = false }
                    Button("Clear bill") {
                        dinner = Dinner(currency:dinner.currency)
                        page = 0
                        selected = nil
                        confirming = false
                    }.buttonStyle(DinerButton())
                }
            }.padding(26).background(Color.paper,in:RoundedRectangle(cornerRadius:18))
        }
    }
    func table(_ split:Split) -> some View {
        ZStack {
            Checks()
            Circle().fill(Color(red:0.35,green:0.17,blue:0.07)).frame(width:410,height:410)
                .shadow(color:.black.opacity(0.36),radius:7,y:6)
            Circle().fill(RadialGradient(colors:[Color(red:0.1,green:0.43,blue:0.37),Color(red:0.02,green:0.28,blue:0.245)],center:.center,startRadius:30,endRadius:202))
                .frame(width:402,height:402)
                .overlay(Circle().strokeBorder(Color.honey.opacity(0.85),lineWidth:2))
                .overlay(Circle().strokeBorder(Color.paper.opacity(0.5),style:StrokeStyle(lineWidth:1.2,dash:[4,4])).padding(5))
            centerpiece
            ForEach(Array(seats.enumerated()),id:\.element.id) { i,guest in
                let amount = split.validRates ? dinner.currency.money(split.owed[guest.id,default:0]) : "—"
                let pos = location(i)
                Setting(crowded:seats.count == 8,guest:guest,amount:amount,active:active?.seats.contains(guest.id) == true,
                        targeted:dragged != nil && target(point)?.id == guest.id,
                        plateAction:{ tap(guest) },nameAction:{ edit(guest) })
                    .position(x:pos.x,y:pos.y-58)
                    .transition(.scale(scale:0.82).combined(with:.opacity))
            }
        }.animation(motion,value:seats.map(\.id))
    }
    var centerpiece: some View {
        let empty = dinner.guests.isEmpty
        let size: CGFloat = empty ? 138 : 98
        return VStack(spacing:12) {
            ZStack {
                Circle().fill(Color.paper)
                Circle().strokeBorder(Color.tomato.opacity(0.7),lineWidth:1.5).padding(4)
                Pie().padding(8).rotationEffect(.degrees(reduce ? 0 : Double(revision)*15))
                    .animation(reduce ? nil : .easeOut(duration:0.42),value:revision)
            }.frame(width:size,height:size).shadow(color:.black.opacity(0.35),radius:4,y:3)
            if empty {
                Text("Who’s at the table?").font(.custom("Georgia-BoldItalic",size:24))
                Text("Add a guest below to get started.").font(.system(size:14,weight:.medium))
            }
        }.foregroundStyle(Color.paper)
    }
    func tap(_ guest:Guest) {
        guard let selected else { edit(guest); return }
        dinner.assign(selected,to:guest.id,toggle:true)
        revision += 1
    }
    func edit(_ guest:Guest) {
        dinner.editingGuest = guest.id
        dinner.guestDraft = guest.name
        focus = .guest
    }
    func saveGuest() {
        guard let id = dinner.saveGuest() else { return }
        page = (dinner.guests.firstIndex { $0.id == id } ?? 0)/8
        focus = .guest
        revision += 1
    }
    func field(_ title:String,_ binding:Binding<String>,_ key:Entry,_ limit:Int) -> some View {
        TextField("",text:Binding(get:{binding.wrappedValue},set:{binding.wrappedValue = String($0.prefix(limit))}),
                  prompt:Text(title).foregroundColor(.muted))
            .textFieldStyle(.plain).focused($focus,equals:key)
            .font(.system(size:13,weight:.medium)).padding(.horizontal,9).frame(height:34)
            .background(Color.white,in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(focus == key ? Color.pine : Color.ink.opacity(0.23),lineWidth:1))
            .accessibilityLabel(title)
    }
    func icon(_ name:String,_ label:String,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Image(systemName:name).frame(width:24,height:26).contentShape(Rectangle())
        }.accessibilityLabel(label).help(label)
    }
    var guestEditor: some View {
        HStack(spacing:10) {
            Image(systemName:"person.2.fill").foregroundStyle(Color.pine).font(.system(size:17))
            if dinner.guests.count >= Dinner.maxGuests && dinner.editingGuest == nil {
                Text("Both tables are full • Click a name to edit").fontWeight(.medium)
            } else {
                field("Guest name",$dinner.guestDraft,.guest,24).onSubmit(saveGuest)
                if let id = dinner.editingGuest {
                    icon("trash","Remove guest") {
                        dinner.removeGuest(id)
                        if dinner.guests.count <= 8 { page = 0 }
                    }.foregroundStyle(Color.tomato)
                    icon("xmark","Cancel edit") { dinner.editingGuest = nil; dinner.guestDraft = "" }
                }
                Button(dinner.duplicate ? "Name taken" : dinner.editingGuest == nil ? "Add guest" : "Save",action:saveGuest)
                    .buttonStyle(DinerButton()).disabled(dinner.guestName.isEmpty || dinner.duplicate)
            }
        }.padding(.horizontal,18)
    }

    var tear: some View {
        GeometryReader { g in
            Path { p in p.move(to:.zero); p.addLine(to:CGPoint(x:g.size.width,y:0)) }
                .stroke(Color.ink.opacity(0.36),style:StrokeStyle(lineWidth:1,dash:[4,4]))
        }.frame(height:1)
    }
    func receipt(_ split: Split) -> some View {
        VStack(spacing:8) {
            HStack {
                Text("Dishes").font(.custom("Georgia-Bold",size:21))
                if !dinner.dishes.isEmpty {
                    Text("\(dinner.dishes.count)").font(.system(size:12,weight:.bold))
                        .foregroundStyle(Color.pine).padding(.horizontal,7).frame(height:21)
                        .background(Color.pine.opacity(0.1),in:Capsule())
                }
                Spacer()
                if let id = dinner.editingDish {
                    icon("trash","Remove dish") {
                        dinner.dishes.removeAll { $0.id == id }
                        if selected == id { selected = nil }
                        clearEditor()
                    }.foregroundStyle(Color.tomato)
                    icon("xmark","Cancel edit",clearEditor)
                } else {
                    Menu {
                        ForEach(Tender.allCases,id:\.self) { currency in
                            Button(currency.rawValue + "  " + currency.symbol) { dinner.currency = currency }
                        }
                    } label: { Text(dinner.currency.rawValue) }
                        .frame(width:76).disabled(!dinner.dishes.isEmpty)
                        .help("Choose currency before adding dishes")
                }
            }.frame(height:30)
            HStack(spacing:6) {
                field("Dish name",$dinner.dishDraft,.dish,40).onSubmit { focus = .price }
                field("Price",$dinner.priceDraft,.price,16).frame(width:81).onSubmit(saveDish)
                Button(action:saveDish) {
                    Image(systemName:dinner.editingDish == nil ? "plus" : "checkmark").frame(width:10)
                }.buttonStyle(DinerButton())
                    .disabled(dinner.dishName.isEmpty || (dinner.price ?? 0) == 0 || (dinner.dishes.count >= 200 && dinner.editingDish == nil))
                    .accessibilityLabel(dinner.editingDish == nil ? "Add dish" : "Save changes")
            }
            instructions.frame(height:34)
            tear
            if dinner.dishes.isEmpty {
                VStack(spacing:9) {
                    Image(systemName:"menucard").font(.system(size:32)).foregroundStyle(Color.tomato)
                    Text("No dishes yet").font(.custom("Georgia-BoldItalic",size:17))
                    Text("Enter a dish and its price above.").foregroundStyle(Color.muted)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing:1) {
                            ForEach(dinner.dishes) { dish in
                                row(dish).id(dish.id)
                            }
                        }.padding(.vertical,1)
                    }.frame(height:201)
                    .onChange(of:dinner.dishes.count) { old,new in
                        if new > old, let last = dinner.dishes.last { proxy.scrollTo(last.id,anchor:.bottom) }
                    }
                    .onChange(of:selected) { _,id in
                        if let id { proxy.scrollTo(id) }
                    }
                }.frame(maxHeight:.infinity)
            }
            tear
            HStack {
                Text("Subtotal")
                Spacer()
                priceText(dinner.subtotal)
            }
            rateRow("Tax",$dinner.tax,.tax,split.tax)
            rateRow("Tip",$dinner.tip,.tip,split.tip)
            HStack {
                Text("Total").font(.custom("Georgia-Bold",size:20))
                Spacer(minLength:8)
                Text(split.validRates ? dinner.currency.money(split.total) : "Check rates")
                    .font(.system(size:24,weight:.heavy,design:.rounded)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.56).foregroundStyle(Color.pine)
            }.frame(height:30)
            Button {
                if let unassigned = dinner.dishes.first(where: { $0.seats.isEmpty }) {
                    selected = unassigned.id
                    if dinner.guests.isEmpty { focus = .guest }
                } else if let summary = split.summary(dinner) {
                    Task {
                        do { try await DM.copy(summary); copyLabel = "Copied!" }
                        catch { copyLabel = "Retry copy" }
                    }
                }
            } label: {
                let pending = split.missing == 1 ? "Assign 1 dish" : "Assign \(split.missing) dishes"
                Label(split.missing > 0 ? pending : copyLabel,
                      systemImage:split.missing > 0 ? "fork.knife" : copyLabel == "Copied!" ? "checkmark" : "doc.on.doc")
                    .frame(maxWidth:.infinity)
            }.buttonStyle(DinerButton(fill:split.missing > 0 ? .tomato : .pine)).disabled(!split.complete && split.missing == 0)
                .keyboardShortcut("c",modifiers:[.command,.shift])
        }.padding(.horizontal,17).padding(.vertical,16)
    }
    func priceText(_ amount:Int) -> some View {
        Text(dinner.currency.money(amount)).font(.system(size:14,weight:.semibold,design:.rounded))
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.76)
    }
    func rateRow(_ name:String,_ rate:Binding<String>,_ key:Entry,_ value:Int) -> some View {
        let valid = Dinner.rate(rate.wrappedValue) != nil
        return HStack(spacing:6) {
            Text(name).frame(width:26,alignment:.leading)
            field("0",rate,key,6).frame(width:64).accessibilityLabel(name + " percent")
            Text("%")
            Spacer(minLength:2)
            if valid { priceText(value) }
            else { Text("Use 0–100").foregroundStyle(Color.tomato) }
        }.help("\(name) is calculated on the subtotal")
    }
    @ViewBuilder var instructions: some View {
        if !dinner.priceDraft.isEmpty && (dinner.price ?? 0) == 0 {
            Text("Check the price • Up to \(dinner.currency.money(Dinner.maxSubtotal)) per bill.")
                .foregroundStyle(Color.tomato).font(.system(size:12))
        } else if dinner.dishes.count >= 200 && dinner.editingDish == nil && !dinner.dishDraft.isEmpty {
            Text("This bill has reached 200 dishes.").foregroundStyle(Color.tomato)
        } else if let selected, let dish = active {
            HStack(spacing:7) {
                Text("Drag or tap plates").foregroundStyle(Color.muted)
                Spacer(minLength:0)
                Button("Everyone") {
                    if let i = dinner.dishes.firstIndex(where:{ $0.id == selected }) {
                        dinner.dishes[i].seats = Set(dinner.guests.map(\.id))
                        revision += 1
                    }
                }.disabled(dinner.guests.isEmpty).help("Share \(dish.name) with all guests")
                Button("Done") { self.selected = nil }.padding(.horizontal,9).frame(height:26)
                    .background(Color.pine.opacity(0.12),in:Capsule())
            }.font(.system(size:12,weight:.semibold)).foregroundStyle(Color.pine)
        } else {
            Text("Drag a dish to each plate, or select it and tap the plates to share.")
                .font(.system(size:12,weight:.medium)).foregroundStyle(Color.muted)
                .frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    func clearEditor() {
        dinner.editingDish = nil
        dinner.dishDraft = ""
        dinner.priceDraft = ""
    }
    func saveDish() {
        guard let id = dinner.saveDish() else { return }
        selected = id
        focus = .dish
    }
    func row(_ dish:Dish) -> some View {
        let isActive = active?.id == dish.id
        let names = dinner.names(dish)
        return HStack(spacing:1) {
            HStack(spacing:7) {
                Image(systemName:"circle.grid.2x3.fill").font(.system(size:12))
                    .foregroundStyle(isActive ? Color.tomato : .muted.opacity(0.74))
                VStack(alignment:.leading,spacing:2) {
                    HStack(spacing:4) {
                        Text(dish.name).font(.system(size:14,weight:.bold,design:.rounded)).lineLimit(1)
                        Spacer(minLength:0)
                        priceText(dish.price).layoutPriority(1)
                    }
                    Text(names.isEmpty ? "Choose plates" : dish.seats.count == dinner.guests.count && dish.seats.count > 1 ? "Everyone" : names.count > 27 ? "\(dish.seats.count) guests" : names)
                        .font(.system(size:12,weight:.medium)).lineLimit(1)
                        .foregroundStyle(names.isEmpty ? Color.tomato : .muted)
                }
            }.frame(maxWidth:.infinity,alignment:.leading).frame(height:39)
                .contentShape(Rectangle())
                .onTapGesture { selected = isActive ? nil : dish.id }
                .gesture(DragGesture(minimumDistance:4,coordinateSpace:.named("check"))
                    .onChanged { drag in
                        point = drag.location
                        dragged = dish
                    }.onEnded { drag in
                        dragged = nil
                        if let guest = target(drag.location) {
                            selected = dish.id
                            dinner.assign(dish.id,to:guest.id,toggle:false)
                            revision += 1
                        }
                    })
                .help(dish.name + " • " + (names.isEmpty ? "Unassigned" : names))
            icon("pencil","Edit \(dish.name)") {
                dinner.editingDish = dish.id
                dinner.dishDraft = dish.name
                dinner.priceDraft = dinner.currency.digits(dish.price)
                focus = .dish
            }.foregroundStyle(Color.muted)
        }.padding(.leading,6)
            .background(isActive ? Color.tomato.opacity(0.12) : Color.clear,in:RoundedRectangle(cornerRadius:8))
    }
}
