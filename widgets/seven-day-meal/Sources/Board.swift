import SwiftUI
import DockMagicKit

struct MealGrid {
    private let columns: [CGFloat] = [78,257]
    func rect(_ i: Int) -> CGRect {
        CGRect(x:columns[i%2],y:170+CGFloat(i/2)*58,width:169,height:48)
    }
    func target(_ at: CGPoint) -> Int? {
        (0..<14).first { rect($0).insetBy(dx:-3,dy:-3).contains(at) }
    }
}

private struct Pick: Equatable {
    let id: String
    var slot: Int?
}

struct Board: View {
    @Binding var plan: Planner
    let date: Date
    let preview: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var offset = 0
    @State private var page = 0
    @State private var selected: Pick?
    @State private var hovering: Pick?
    @GestureState private var drag: Pick?
    @GestureState private var point: CGPoint = .zero
    @State private var requested: Int?
    @State private var landed: Int?
    @State private var landing = 0

    private var dates: Dates { Dates(date,offset:offset) }
    private var week: MenuWeek { plan.weeks[dates.key] ?? MenuWeek() }
    private var motion: Animation? { reduce ? nil : .spring(response:0.32,dampingFraction:0.7) }
    private var pageCount: Int { (plan.dishes.count + 2)/3 }
    private let dayNames = ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"]
    private let grid = MealGrid()

    private func clear() { selected = nil; requested = nil; hovering = nil }
    private func put(_ pick: Pick, _ i: Int) {
        plan.place(pick.id,in:dates.key,at:i,from:pick.slot)
        clear()
        if !reduce {
            landed = i
            landing += 1
        }
    }
    private func edit(_ dish: Dish) {
        selected = nil
        plan.draft = dish
    }
    private func choose(_ pick: Pick) {
        if let i = requested, pick.slot == nil { put(pick,i) }
        else if let i = pick.slot, let selected, selected != pick { put(selected,i) }
        else {
            requested = nil
            selected = pick == selected ? nil : pick
        }
    }
    private func tapEmpty(_ i: Int) {
        if let selected { put(selected,i) }
        else {
            requested = requested == i ? nil : i
            if plan.dishes.isEmpty { edit(Dish()) }
        }
    }

    var body: some View {
        ZStack(alignment:.topLeading) {
            Group {
                header.frame(height:40)
                shelf.frame(height:50).offset(y:52)
                instructions.frame(height:30).offset(y:106)
                labels.frame(height:30).offset(y:136)
                ForEach(0..<7,id:\.self) { day in
                    weekday(day).frame(width:71,height:48).offset(y:grid.rect(day*2).minY)
                }
                ForEach(0..<14,id:\.self) { i in
                    let r = grid.rect(i)
                    slot(i).frame(width:r.width,height:r.height).offset(x:r.minX,y:r.minY)
                }
                Shopping(plan:$plan,key:dates.key)
                    .frame(width:212,height:432).offset(x:444,y:136)
                    .id(dates.key)
            }
            .disabled(plan.draft != nil)
            .allowsHitTesting(plan.draft == nil)
            if let drag, let dish = plan.dish(drag.id) {
                Magnet(dish:dish).frame(width:148,height:48)
                    .rotationEffect(.degrees(reduce ? 0 : -4))
                    .shadow(color:.ink.opacity(0.3),radius:6,y:7)
                    .position(x:min(575,max(81,point.x)),y:min(541,max(33,point.y)))
                    .allowsHitTesting(false)
            }
        }
        .frame(width:656,height:574,alignment:.topLeading)
        .coordinateSpace(name:"fridge")
        .overlay {
            if plan.draft != nil {
                ZStack {
                    Color.ink.opacity(0.26).frame(width:712,height:606).offset(x:-10)
                    Editor(plan:$plan,onClose:{ id in
                        if let id, let requested { put(Pick(id:id),requested) }
                        else { clear() }
                        page = 0
                    },preview:preview).offset(x:-10)
                }
            }
        }
    }

    private func arrow(_ symbol: String,_ label: String,_ action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:symbol).font(.round(14,.bold)).frame(width:26,height:32)
                .contentShape(Rectangle())
        }.accessibilityLabel(label).help(label)
    }

    private var header: some View {
        HStack(spacing:6) {
            FoodArt(drawing:.tomato).frame(width:38,height:38).rotationEffect(.degrees(-11))
            Text("Meal Magnets").font(.round(27,.heavy)).tracking(-0.65)
            Spacer()
            if offset != 0 {
                Button("This week") { offset = 0; clear() }.foregroundStyle(Color.ocean).font(.round(13,.bold))
            }
            HStack(spacing:2) {
                arrow("chevron.left","Previous week") { offset -= 1; clear() }
                Text(dates.title).font(.round(15,.bold)).monospacedDigit().frame(minWidth:142)
                arrow("chevron.right","Next week") { offset += 1; clear() }
            }.padding(.horizontal,3).background(.white.opacity(0.85),in:Capsule())
                .overlay(Capsule().strokeBorder(Color.ink.opacity(0.14)))
        }.frame(width:656)
    }

    private var shelf: some View {
        HStack(spacing:6) {
            Button { edit(Dish()) } label: {
                Label("New dish",systemImage:"plus").font(.round(14,.bold)).foregroundStyle(.white)
                    .padding(.bottom,3).frame(width:106,height:48).background(Rubber(color:.ocean))
            }.keyboardShortcut("n",modifiers:.command)
            if plan.dishes.isEmpty {
                HStack(spacing:12) {
                    Image(systemName:"arrow.left").foregroundStyle(Color.ocean)
                    Text("Make your first magnet with a dish and its ingredients.").font(.round(14,.bold))
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(.white.opacity(0.64),in:RoundedRectangle(cornerRadius:12))
            } else {
                arrow("chevron.left","Previous dishes") { page -= 1 }.disabled(page == 0)
                ForEach(plan.dishes.dropFirst(page*3).prefix(3)) { dish in
                    magnet(dish,Pick(id:dish.id)).frame(width:154,height:48)
                }
                Spacer(minLength:0)
                arrow("chevron.right","More dishes") { page += 1 }.disabled(page+1 >= pageCount)
            }
        }.frame(width:656)
    }

    private var instructions: some View {
        HStack(spacing:10) {
            if drag != nil {
                Text(drag?.slot == nil ? "Drop on lunch or dinner to plan a meal." : "Drop on another meal to move or swap.")
            } else if let selected, let dish = plan.dish(selected.id) {
                Text("Choose a slot").foregroundStyle(Color.muted)
                Button("Edit dish") { edit(dish) }
                if let i = selected.slot {
                    Button("Remove meal") { plan.place(nil,in:dates.key,at:i); clear() }.foregroundStyle(Color.pop)
                }
                Button("Cancel") { clear() }
            } else if let requested {
                Text("Choose a magnet for \(dayNames[requested/2]) \(requested%2 == 0 ? "lunch" : "dinner").")
                Button("Cancel") { clear() }
            } else {
                Image(systemName:"hand.draw").font(.system(size:15))
                Text("Drag a magnet onto a meal, or click a magnet to place or edit it.")
                    .foregroundStyle(Color.muted)
            }
            Spacer(minLength:0)
        }.font(.round(13,.bold)).foregroundStyle(Color.ocean).frame(width:656)
    }

    private var labels: some View {
        HStack(spacing:10) {
            Color.clear.frame(width:68)
            Label { Text("Lunch") } icon: {
                Image(systemName:"sun.max.fill").foregroundStyle(Color(rgb:0xe68c03))
            }.frame(width:169)
            Label { Text("Dinner") } icon: {
                Image(systemName:"moon.stars.fill").foregroundStyle(Color(rgb:0x53559d))
            }.frame(width:169)
        }.font(.round(16,.heavy))
    }

    private func weekday(_ day: Int) -> some View {
        let today = dates.today == day
        return HStack(spacing:3) {
            Text(dayNames[day]).frame(width:35,alignment:.leading)
            Text("\(dates.number(day))").monospacedDigit().frame(width:29,height:29)
                .foregroundStyle(today ? .white : Color.muted)
                .background(today ? Color.pop : .clear,in:Circle()).help(today ? "Today" : dayNames[day])
        }.font(.round(14,.bold))
    }

    private func magnet(_ dish: Dish, _ pick: Pick) -> some View {
        let hot = hovering == pick && drag == nil
        let chosen = selected == pick
        return Magnet(dish:dish)
            .opacity(drag == pick ? 0.42 : 1)
            .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(chosen ? Color.ocean : .clear,lineWidth:2.5))
            .offset(y:hot && !reduce ? -2 : 0)
            .animation(motion,value:hot)
            .onHover { over in
                if over { hovering = pick } else if hovering == pick { hovering = nil }
            }
            .gesture(DragGesture(minimumDistance:4,coordinateSpace:.named("fridge"))
                .updating($drag) { _,state,_ in state = pick }
                .updating($point) { value,state,_ in state = value.location }
                .onEnded { value in
                    if let i = grid.target(value.location) { put(pick,i) }
                })
            .simultaneousGesture(TapGesture().onEnded { choose(pick) })
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { choose(pick) }
            .contextMenu {
                Button("Edit dish") { edit(dish) }
                if let slot = pick.slot {
                    Button("Remove meal") { plan.place(nil,in:dates.key,at:slot); clear() }
                }
            }
    }

    private func slot(_ i: Int) -> some View {
        let active = drag != nil ? grid.target(point) == i : requested == i
        let shape = RoundedRectangle(cornerRadius:12)
        return ZStack {
            if let dish = plan.dish(week.slots[i]) {
                magnet(dish,Pick(id:dish.id,slot:i))
                    .scaleEffect(landed == i ? 0.93 : 1)
                    .animation(motion,value:landed)
                    .task(id:landing) {
                        if landed == i {
                            try? await Task.sleep(for:.milliseconds(95))
                            if !Task.isCancelled { landed = nil }
                        }
                    }
            } else {
                Button { tapEmpty(i) } label: {
                    Image(systemName:"plus").font(.round(16,.bold)).foregroundStyle(active ? Color.ocean : Color.muted.opacity(0.75))
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                        .background(shape.fill(Color.ink.opacity(0.035)))
                        .overlay(shape.strokeBorder(Color.muted.opacity(0.38),style:StrokeStyle(lineWidth:1.2,dash:[5,4])))
                        .contentShape(Rectangle())
                }.accessibilityLabel("Plan \(dayNames[i/2]) \(i%2 == 0 ? "lunch" : "dinner")")
            }
        }
        .overlay(shape.strokeBorder(active ? Color.ocean : .clear,lineWidth:3).allowsHitTesting(false))
    }
}
