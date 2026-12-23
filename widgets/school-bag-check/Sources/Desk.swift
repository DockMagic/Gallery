import SwiftUI
import DockMagicKit

struct Packing: View {
    let bag: Bag
    let day: Date
    var tick: (UUID)->Void
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var flying: Gear?
    @State var start = CGPoint.zero
    @State var drop = false
    var body: some View {
        let items = bag.due(day)
        let left = bag.left(day)
        HStack(alignment:.top,spacing:14) {
            Satchel(shut:left == 0 && !items.isEmpty,size:112,contents:items.filter { $0.tick == School.key(day) && $0.id != flying?.id }).padding(.top,5)
            VStack(spacing:6) {
                if items.isEmpty { Text("Nothing due").foregroundStyle(mint).frame(maxWidth:.infinity,minHeight:90) }
                ForEach(items) { item in
                    let packed = item.tick == School.key(day)
                    Patch(item:item,packed:packed)
                        .overlay(GeometryReader { geo in
                            Button {
                                if !packed && !reduce {
                                    let r = geo.frame(in:.named(bag.id))
                                    start = CGPoint(x:r.midX,y:r.midY)
                                    drop = false
                                    flying = item
                                } else { flying = nil }
                                tick(item.id)
                            } label: { Color.clear.contentShape(Rectangle()) }
                            .accessibilityLabel((packed ? "Unpack " : "Pack ") + item.name)
                        })
                }
            }
        }.coordinateSpace(name:bag.id)
        .overlay(alignment:.topLeading) {
            if let f = flying, !reduce {
                Patch(item:f,packed:false).frame(width:235)
                    .scaleEffect(drop ? 0.22 : 1).opacity(drop ? 0 : 1)
                    .position(drop ? CGPoint(x:56,y:56) : start).allowsHitTesting(false)
                    .id(f.id).task(id:f.id) {
                        do {
                            try await Task.sleep(for:.milliseconds(15))
                            withAnimation(.easeIn(duration:0.31)) { drop = true }
                            try await Task.sleep(for:.milliseconds(330))
                            flying = nil
                        } catch {}
                    }
            }
        }
    }
}

struct Desk: View {
    let c: PopupContext
    @ObservedObject var store = Store.shared
    @State var day = School.target(Date())
    @State var page = "Bags"
    @State var deleting: UUID?
    @State var minute = 1080
    var body: some View {
        let (p,status) = store.display(c.isPreview,c.previewState,c.previewExample,day)
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text("Bag Check").font(.system(size:24,weight:.heavy,design:.rounded))
                Spacer()
                if (!p.bags.isEmpty || p.reminder != nil) && p.draft == nil {
                    if page == "Bags" {
                        Button { minute = p.reminder ?? 1080; page = "Reminder" } label: {
                            Image(systemName:p.reminder == nil ? "bell" : "bell.fill").frame(width:30,height:30)
                        }.accessibilityLabel("Evening reminder")
                        if !p.bags.isEmpty { Button("Edit bags") { page = "Edit" }.padding(8).background(linen.opacity(0.12),in:Capsule()) }
                    } else { Button("Done") { page = "Bags"; deleting = nil }.foregroundStyle(mango) }
                }
            }
            if !store.warning.isEmpty && !c.isPreview {
                if store.warning.hasPrefix("Changes") {
                    Button(store.warning) { store.change { _ in } }.foregroundStyle(mango)
                } else { Text(store.warning).foregroundStyle(mango) }
            }
            if !status.isEmpty {
                Spacer()
                VStack(spacing:16) {
                    Satchel(shut:false,size:120)
                    Text(status == "Retry" ? "Couldn’t read your bags" : "Opening your bags")
                    if status == "Retry" { Button("Try again") { Task { await store.load() } }.primary() }
                }.frame(maxWidth:.infinity)
                Spacer()
            } else if (p.bags.isEmpty && page != "Reminder") || p.draft != nil {
                editor(p)
            } else if page == "Reminder" {
                reminder(p)
            } else if page == "Edit" {
                manage(p)
            } else {
                let count = p.left(day)
                HStack {
                    Text(day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().locale(Locale(identifier:"en_US"))))
                    Spacer()
                    Text(count == 0 ? "All ready" : "\(count) to pack").foregroundStyle(count == 0 ? mint : mango)
                }.font(.system(size:16,weight:.bold,design:.rounded))
                ScrollView {
                    LazyVStack(spacing:14) {
                        ForEach(p.bags) { bag in
                            VStack(alignment:.leading,spacing:10) {
                                HStack {
                                    Text(bag.name).font(.system(size:18,weight:.bold,design:.rounded))
                                    Spacer()
                                    let n = bag.left(day)
                                    Text(n > 0 ? "\(n) left" : bag.due(day).isEmpty ? "Day off" : "Packed").foregroundStyle(n > 0 ? mango : mint)
                                }
                                Packing(bag:bag,day:day) { id in
                                    store.change { data in
                                        guard let i = data.bags.firstIndex(where:{$0.id == bag.id}),
                                              let j = data.bags[i].items.firstIndex(where:{$0.id == id}) else { return }
                                        let key = School.key(day)
                                        data.bags[i].items[j].tick = data.bags[i].items[j].tick == key ? nil : key
                                    }
                                }
                            }.padding(12).background(linen.opacity(0.085),in:RoundedRectangle(cornerRadius:18))
                        }
                    }
                }
                Text(p.bags.contains { !$0.due(day).isEmpty } ? "Click a patch to pack or unpack it." : "Use Edit bags to change the schedule.").foregroundStyle(mint).frame(maxWidth:.infinity)
            }
        }.font(.system(size:13,weight:.semibold,design:.rounded)).buttonStyle(.plain)
        .foregroundStyle(linen).padding(18).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).background(pine)
        .environment(\.locale,Locale(identifier:"en_US")).environment(\.calendar,School.cal)
        .modifier(SchoolClock(day:$day)).task { if !c.isPreview { await store.load() } }
    }

    let names = ["Mon","Tue","Wed","Thu","Fri"]
    func field<T>(_ key: WritableKeyPath<Draft,T>) -> Binding<T> {
        Binding(get:{ (store.plan.draft ?? Draft())[keyPath:key] },set:{ value in
            store.change { p in
                var d = p.draft ?? Draft()
                d[keyPath:key] = value
                p.draft = d
            }
        })
    }
    func editor(_ p: Plan) -> some View {
        let d = p.draft ?? Draft()
        return ScrollView {
            VStack(alignment:.leading,spacing:14) {
                HStack(spacing:18) {
                    Satchel(shut:false,size:104)
                    VStack(alignment:.leading,spacing:6) {
                        Text(p.bags.isEmpty ? "Your first bag" : d.child == nil ? "New bag" : "Bag details").font(.title2.bold())
                        Text("Who needs what, and when?").foregroundStyle(mint)
                    }
                }
                TextField("Child’s name or nickname",text:field(\.name)).entry()
                TextField("Item to pack",text:field(\.item.name)).entry()
                Picker("Schedule",selection:field(\.dated)) {
                    Text("Weekly").tag(false)
                    Text("One date").tag(true)
                }.pickerStyle(.segmented)
                if d.dated {
                    DatePicker("School day",selection:field(\.date),displayedComponents:.date)
                    if !(2...6).contains(School.cal.component(.weekday,from:d.date)) { Text("Choose Monday through Friday.").foregroundStyle(mango) }
                    else if d.date < day { Text("This school day has passed.").foregroundStyle(mango) }
                } else {
                    HStack {
                        ForEach(2...6,id:\.self) { n in
                            let on = d.item.days.contains(n)
                            Button {
                                var days = d.item.days
                                if on { days.remove(n) } else { days.insert(n) }
                                field(\.item.days).wrappedValue = days
                            } label: {
                                Text(names[n-2]).frame(maxWidth:.infinity,minHeight:34).foregroundStyle(on ? pine : linen)
                                    .background(on ? mint : linen.opacity(0.1),in:Capsule())
                            }
                        }
                    }
                    if d.item.days.isEmpty { Text("Pick at least one day.") }
                }
                if max(d.name.utf8.count,d.item.name.utf8.count) > 512 { Text("Shorten the name or item to 512 bytes each.").foregroundStyle(mango) }
                HStack {
                    Button(p.bags.isEmpty ? "Create bag" : "Save") {
                        store.change { $0.commit() }
                    }.primary().disabled(!d.valid).opacity(d.valid ? 1 : 0.55)
                    if !p.bags.isEmpty { Button("Cancel") { store.change { $0.draft = nil } }.padding(10) }
                }
            }.padding(3)
        }
    }
    func removal(_ id: UUID, action:@escaping ()->Void) -> some View {
        HStack {
            if deleting == id {
                Button("Remove") { action(); deleting = nil }.foregroundStyle(mango)
                Button("Keep") { deleting = nil }
            } else {
                Button { deleting = id } label: { Image(systemName:"trash").frame(width:28,height:28) }.accessibilityLabel("Remove")
            }
        }.fixedSize()
    }
    func manage(_ p: Plan) -> some View {
        VStack {
            Button("Add child") { store.change { $0.draft = Draft() } }.primary()
            ScrollView {
                VStack(spacing:16) {
                    ForEach(p.bags) { b in
                        VStack(alignment:.leading,spacing:12) {
                            HStack {
                                Text(b.name).font(.headline)
                                Spacer()
                                Button("Add item") { store.change { $0.draft = Draft(child:b.id,name:b.name) } }.foregroundStyle(mango)
                                removal(b.id) { store.change { $0.bags.removeAll { $0.id == b.id } }; if p.bags.count == 1 { page = "Bags" } }
                            }
                            ForEach(b.items) { g in
                                HStack {
                                    Button {
                                        let date = g.once.flatMap(Self.parse) ?? day
                                        store.change { $0.draft = Draft(child:b.id,name:b.name,item:g,dated:g.once != nil,date:date) }
                                    } label: {
                                        VStack(alignment:.leading) {
                                            Text(g.name)
                                            Text(g.once ?? (2...6).filter { g.days.contains($0) }.map { names[$0-2] }.joined(separator:" · ")).foregroundStyle(mint)
                                        }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                                    }
                                    removal(g.id) { store.change { data in
                                        if let i = data.bags.firstIndex(where:{$0.id == b.id}) { data.bags[i].items.removeAll { $0.id == g.id } }
                                    } }
                                }
                            }
                        }.padding(12).background(linen.opacity(0.09),in:RoundedRectangle(cornerRadius:14))
                    }
                }
            }
            Text("Click an item to edit it or rename the bag.").foregroundStyle(mint)
        }
    }
    static func parse(_ s:String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "yyyy-M-d"
        return f.date(from:s)
    }
    func reminder(_ p:Plan) -> some View {
        VStack(spacing:20) {
            Satchel(shut:true,size:132)
            Text("Daily evening reminder").font(.title2.bold())
            Text(p.reminder.map { "Every day at " + School.time($0) } ?? "Reminders are off").foregroundStyle(mint)
            Text(School.time(minute)).font(.title.monospacedDigit())
            Slider(value:Binding(get:{Double(minute)},set:{minute = Int($0)}),in:900...1439,step:1)
            HStack {
                Button("Set daily reminder") { Task { await store.remind(minute) } }.primary()
                if p.reminder != nil { Button("Turn off") { Task { await store.remind(nil) } }.padding() }
            }.disabled(store.busy)
        }
    }
}
extension View {
    func primary() -> some View { padding(.horizontal,18).padding(.vertical,11).foregroundStyle(pine).background(mango,in:Capsule()) }
    func entry() -> some View { textFieldStyle(.plain).font(.system(size:15)).padding(12).background(.black.opacity(0.24),in:RoundedRectangle(cornerRadius:10)) }
}
