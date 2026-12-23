import SwiftUI
import DockMagicKit

struct TagStyle:ButtonStyle {
    var bright = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .foregroundStyle(bright ? ink:cream).padding(.horizontal,10).frame(minHeight:30)
            .background(RoundedRectangle(cornerRadius:8).fill(bright ? mint:pine)
                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(cream.opacity(0.18))))
            .opacity(!enabled ? 0.45:configuration.isPressed ? 0.7:1)
    }
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var garden = Garden.shared
    @State private var confirm = false
    var body:some View {
        let (book,phase) = c.isPreview ? example(c.previewState,c.previewExample,Date()) : (garden.book,garden.phase)
        SceneClock(tray:c.isPreview ? nil : book.current) { now in
            VStack(spacing:12) {
                HStack {
                    Text("Harden Off").font(.system(size:22,weight:.bold,design:.serif))
                    Spacer()
                    if !book.trays.isEmpty && book.draft == nil {
                        Button("+ New tray") { draft(Draft()) }
                    }
                }
                if !phase.isEmpty {
                    Greenhouse(tray:nil,lift:0)
                    Text(phase == "Loading" ? "Opening your garden":"Couldn’t open your trays").font(.title2)
                    Text(phase == "Loading" ? "Reading the saved schedule…" : "Your saved plans are untouched.")
                    if phase != "Loading" { Button("Try again") { Task { await garden.load() } } }
                    Spacer()
                } else if book.draft != nil || book.trays.isEmpty {
                    editor(book)
                } else if let t = book.current {
                    dashboard(book,t,now)
                }
                if !garden.warning.isEmpty || !garden.alarmError.isEmpty {
                    Button(garden.warning.isEmpty ? garden.alarmError : garden.warning + " Retry") { garden.save(); garden.sync() }.foregroundStyle(gold)
                }
            }.buttonStyle(TagStyle()).padding(16).foregroundStyle(cream)
            .frame(width:c.size.width,height:c.size.height,alignment:.top)
            .background(LinearGradient(colors:[Color(0x1e4140),ink,Color(0x0d2523)],startPoint:.topLeading,endPoint:.bottomTrailing))
        }.task { if !c.isPreview { await garden.load() } }
    }
    func draft(_ d:Draft?) {
        confirm = false
        garden.book.draft = d
        garden.save()
    }
    func editor(_ book:Journal)->some View {
        let d = book.draft ?? Draft()
        let original = book.trays.first{$0.id == d.edit}
        let name = Tray.clean(d.name)
        let blocked = name.isEmpty || book.trays.contains { $0.id != d.edit && $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
        return VStack(spacing:12) {
            Greenhouse(tray:original,lift:0).frame(maxHeight:176)
            Text(original == nil ? "Start a tray":"Edit tray").font(.system(size:21,weight:.bold,design:.serif))
            Text("From 2 hours outside to a full day and night.").foregroundStyle(mint)
            TextField("Tray name",text:Binding(get:{garden.book.draft?.name ?? ""},set:{ v in var e = d; e.name = v; draft(e) }))
                .textFieldStyle(.plain).foregroundStyle(ink).padding(11).background(cream,in:RoundedRectangle(cornerRadius:8))
                .environment(\.colorScheme,.light)
            HStack {
                Text(blocked && !name.isEmpty ? "Name already in use":"Schedule length").foregroundStyle(gold)
                Spacer()
                Button("−") { var e = d; e.days -= 1; draft(e) }.disabled(d.days <= max(7,(original?.dates.count ?? 0)+(original?.out == nil ? 0:1)))
                Text("\(d.days) days").frame(width:62)
                Button("+") { var e = d; e.days += 1; draft(e) }.disabled(d.days>=14)
            }
            HStack {
                if original != nil { Button(confirm ? "Confirm delete":"Delete") {
                    if confirm, let original { draft(nil); garden.change(original,delete:true) } else { confirm = true }
                } }
                Spacer()
                if !book.trays.isEmpty { Button("Cancel") { draft(nil) } }
                Button(original == nil ? "Add tray":"Save changes") {
                    var t = original ?? Tray(name:name,days:d.days)
                    t.name = name
                    t.days = d.days
                    garden.book.draft = nil
                    garden.change(t)
                }.buttonStyle(TagStyle(bright:true)).disabled(blocked)
            }
        }
    }
    func dashboard(_ book:Journal,_ t:Tray,_ now:Date)->some View {
        let pause = t.rested(now) || t.skipped(now)
        let late = (t.due ?? .distantFuture) <= now
        return VStack(spacing:10) {
            ScrollView(.horizontal,showsIndicators:false) {
                HStack {
                    ForEach(book.trays) { item in
                        Button((item.done ? "✓ " : item.out == nil ? "":"☀ ") + item.name) {
                            garden.book.selected = item.id
                            garden.save()
                        }.buttonStyle(TagStyle(bright:item.id == t.id))
                    }
                }
            }.frame(height:32)
            HStack(spacing:12) {
                Greenhouse(tray:t,lift:garden.lift,scene:.popup(c)).frame(width:180)
                VStack(alignment:.leading,spacing:5) {
                    Text(t.name).font(.system(size:17,weight:.bold,design:.serif))
                        .lineLimit(1).truncationMode(.tail).frame(height:23).help(t.name)
                    Text(t.done ? "Finished" : "\(pause ? "Next · " : "")Day \(t.dates.count+1) of \(t.days)").foregroundStyle(mint)
                    Text(t.done ? "All days ticked" : t.hours).font(.system(size:t.done ? 20:32,weight:.bold,design:.rounded))
                    Text(t.done ? "Schedule complete":t.status(now)).foregroundStyle(late ? cream:gold).bold()
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.frame(maxHeight:.infinity)
            .background(LinearGradient(colors:[pine.opacity(0.65),late ? Color(0x973e24):pine.opacity(0.2)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:16))
            HStack {
                if t.skipped(now) {
                    Button("Undo skip") { var v = t; _ = v.skips?.popLast(); garden.change(v) }
                } else if pause || t.done {
                    Button("Undo last tick") { var v = t; _ = v.dates.popLast(); garden.change(v) }
                } else {
                    Button(t.out == nil ? "Put out":"Cancel outing") { var v = t; v.out = t.out == nil ? Date():nil; garden.change(v) }.buttonStyle(TagStyle(bright:t.out == nil))
                    Button("✓ Tick day") { var v = t; v.tick(Date()); garden.change(v,tick:true) }.buttonStyle(TagStyle(bright:t.out != nil))
                    Button("Skip today") { var v = t; v.skip(Date()); garden.change(v) }
                }
                Spacer()
                Button("Edit") { draft(Draft(edit:t.id,name:t.name,days:t.days)) }
            }
            HStack {
                Text("Outdoor schedule").bold()
                Spacer()
                Text("\(t.skips?.count ?? 0) skipped").foregroundStyle(mint)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:7),spacing:5) {
                ForEach(0..<t.days,id:\.self) { i in
                    let done = i<t.dates.count
                    let current = i==t.dates.count
                    VStack(spacing:3) {
                        Text(stamp(t.planned(i,now))).font(.system(size:11))
                        Capsule().fill(done ? mint:Color.clear).frame(width:20,height:2)
                        Text(t.duration(i)).font(.system(size:12,weight:.bold,design:.rounded)).minimumScaleFactor(0.8).lineLimit(1)
                    }.frame(maxWidth:.infinity).frame(height:46)
                    .foregroundStyle(current ? ink:done ? mint:cream)
                    .background(current ? gold:pine.opacity(done ? 0.5:1),in:RoundedRectangle(cornerRadius:7))
                }
            }
            HStack {
                Text(t.done ? "All days complete" : t.out.map{"Put out at "+clock($0)} ?? "Cold or windy? Skip a day.").foregroundStyle(cream.opacity(0.85))
                Spacer()
                Button(book.alerts == false ? "Alerts off":garden.alarmError.isEmpty ? "Alerts on":"Alerts limited") {
                    garden.book.alerts = book.alerts == false
                    garden.save()
                    garden.sync()
                }
            }
        }
    }
}
