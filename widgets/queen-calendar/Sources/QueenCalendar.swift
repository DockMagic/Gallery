import DockMagicKit
import SwiftUI

struct QueenCalendar: DockWidget {
    let id = "queen-calendar"
    let name = "Queen Calendar"
    let symbol = "crown.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewExamples: [String] { ["Observation"] }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:484,height:688)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View {
        Face(c:c,m:c.isPreview ? Apiary(preview:c.previewState,demo:true,editing:c.previewExample == "Observation") : .shared)
    }
    func popup(_ c: PopupContext) -> some View {
        Panel(preview:c.isPreview,m:c.isPreview ? Apiary(preview:c.previewState,demo:true,editing:c.previewExample == "Observation") : .shared)
    }
}
let wax = Color(red:1,green:0.74,blue:0.22)
let cream = Color(red:1,green:0.94,blue:0.8)
let bark = Color(red:0.15,green:0.078,blue:0.035)
let caramel = Color(red:0.39,green:0.215,blue:0.075)
struct Hex: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        for i in 0..<6 {
            let a = Double(i)*Double.pi/3
            let point = CGPoint(x:r.midX+sin(a)*r.width/1.732,y:r.midY+cos(a)*r.height/2)
            if i == 0 { p.move(to:point) } else { p.addLine(to:point) }
        }
        p.closeSubpath()
        return p
    }
}
struct Face: View {
    let c: TileContext
    @ObservedObject var m: Apiary
    var body: some View {
        let h = m.book.upcoming
        let full = c.tier == .full
        let side = c.edge != .bottom
        let tiny = c.tier == .glyph
        let label = h?.clean ?? "Queen Calendar"
        let value = m.error ? "Error" : !m.ready ? "Loading" : h?.due.map { Days.remaining($0-m.today) } ?? (m.book.hives.isEmpty ? "Add hive" : "Done")
        let size = c.size.height
        let layout = side ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:5))
        layout {
            if full {
                if side {
                    HStack(spacing:3) {
                        Comb(days:m.today-(h?.start ?? m.today)).frame(width:size*0.3,height:size*0.29)
                        Text("Queen").font(.system(size:max(10,size*0.16),weight:.bold))
                    }
                } else {
                    Comb(days:m.today-(h?.start ?? m.today)).frame(width:size*0.74,height:size*0.74)
                }
            }
            VStack(spacing:0) {
                if !tiny && (h != nil || !side) {
                    Text(full && !side && h != nil ? "Queen · "+label : label)
                        .font(.system(size:max(10,size*0.2),weight:.semibold)).minimumScaleFactor(10/max(10,size*0.2))
                        .foregroundStyle(cream)
                }
                if side && tiny {
                    if let due = h?.due, due > m.today, !m.error {
                        VStack(spacing:-2) {
                            Text(String(due-m.today)).font(.system(size:12,weight:.bold))
                            Text(due-m.today == 1 ? "day" : "days").font(.system(size:10,weight:.medium))
                        }
                    } else {
                        Text(m.error ? "Error" : !m.ready ? "Wait" : value == "Add hive" ? "Add" : value == "Today" ? "Due" : value)
                            .font(.system(size:10,weight:.bold)).fontWidth(.condensed)
                    }
                } else {
                    Text(side && !full && value == "Add hive" ? "Add" : value)
                        .font(.system(size:max(13,size*(tiny ? 0.48 : side ? 0.30 : 0.40)),weight:.bold,design:.rounded))
                        .minimumScaleFactor(0.78)
                }
            }
        }
        .lineLimit(1).foregroundStyle(wax).padding(.horizontal,4)
        .frame(width:c.size.width,height:size)
        .background {
            if c.tier == .compact {
                Hex().fill(wax.opacity(0.13))
                    .frame(width:size*0.79,height:size*0.91)
            }
        }
        .background(RoundedRectangle(cornerRadius:size*0.22).fill((c.isPressed ? caramel : c.isHovered ? Color(red:0.29,green:0.15,blue:0.05) : bark).gradient))
        .overlay(RoundedRectangle(cornerRadius:size*0.22).strokeBorder(wax.opacity(c.isPopupOpen ? 1 : 0.35),lineWidth:c.isPopupOpen ? 2 : 1))
        .tileValue(label+" "+value)
    }
}
struct Panel: View {
    let preview: Bool
    @ObservedObject var m: Apiary
    @State var selection: UUID?
    @State var removing = false
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Image(systemName:"crown.fill").foregroundStyle(wax)
                Text("Queen Calendar").font(.system(size:21,weight:.bold,design:.serif))
                Spacer()
                if m.ready && m.book.draft == nil && !m.book.hives.isEmpty {
                    Button("Add hive") { removing = false; m.change { $0.draft = Hive() } }.buttonStyle(WaxButton(primary:true))
                }
            }
            if m.error {
                HStack {
                    Text(m.ready ? "Changes unsaved. Retry before quitting." : "Couldn’t read your calendar. Saved data is untouched.")
                    Button("Retry") { if m.ready { m.save() } else { Task { await m.load() } } }
                }.foregroundStyle(wax)
            }
            if !m.ready {
                Spacer()
                Comb(days: m.error ? 0 : 12).frame(height:100)
                Text(m.error ? "Calendar unavailable" : "Opening your hives…").frame(maxWidth:.infinity)
                Spacer()
            } else if let draft = m.book.draft {
                editor(draft)
            } else if let hive = m.book.hives.first(where:{$0.id == selection}) ?? m.book.upcoming ?? m.book.hives.first {
                detail(hive)
            } else {
                Spacer()
                Comb(days:0).frame(height:92)
                Text("Start with your first hive").font(.title2.bold()).frame(maxWidth:.infinity)
                Text("Record an egg, a capped cell or a newly emerged queen to see when to check back.").multilineTextAlignment(.center).padding(.horizontal,24)
                Button("Add first hive") { m.change { $0.draft = Hive() } }.buttonStyle(WaxButton(primary:true)).frame(maxWidth:.infinity)
                Spacer()
            }
            Text("Dates are typical, not exact. Egg laid = day 0.").font(.callout).foregroundStyle(cream.opacity(0.8))
        }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .background(HoneyPaper())
        .buttonStyle(WaxButton())
        .foregroundStyle(cream).tint(wax).environment(\.locale,Locale(identifier:"en_US")).environment(\.calendar,Calendar(identifier:.gregorian)).preferredColorScheme(.dark)
    }
    func editor(_ h: Hive) -> some View {
        let exists = m.book.hives.contains { $0.id == h.id }
        let issue = m.book.problem(h,today:m.today)
        return VStack(alignment:.leading,spacing:16) {
            Comb(days:m.today-h.start,strip:true,play:!preview).frame(height:58)
            Text(exists ? "Edit observation" : "New hive").font(.title2.bold())
            TextField("Hive name • up to 24 characters",text:Binding(get:{h.name},set:{ s in
                if s.utf8.count <= 128 && s.count <= 24 { m.change { $0.draft?.name = s } }
            }))
            HStack {
                ForEach(Stage.allCases,id:\.self) { stage in
                    Button(stage.name) { m.change { $0.draft?.stage = stage } }
                        .buttonStyle(WaxButton(primary:h.stage == stage))
                }
            }
            DatePicker("Observed on",selection:Binding(get:{ Days.date(h.day) },set:{ date in m.change { $0.draft?.day = Days.number(date) } }),in:Days.date(Days.range.lowerBound)...Calendar(identifier:.gregorian).startOfDay(for:Days.date(m.today+1)).addingTimeInterval(-1),displayedComponents:.date)
            Text(issue ?? (exists ? "Changing the stage or date resets reminders and keeps notes." : "Estimated egg date • "+Days.label(h.start,year:true))).foregroundStyle(wax)
            HStack {
                Button("Cancel") { m.change { $0.draft = nil } }
                Spacer()
                Button(exists ? "Save changes" : "Add hive") {
                    selection = h.id
                    m.change { $0.commit(today:m.today) }
                }.disabled(issue != nil).buttonStyle(WaxButton(primary:true))
            }
            Spacer()
        }.controlSize(.large)
    }
    func detail(_ h: Hive) -> some View {
        VStack(alignment:.leading,spacing:9) {
            if m.book.hives.count > 1 {
                ScrollView {
                    LazyVStack(spacing:4) {
                        ForEach(m.book.hives) { item in
                            Button {
                                selection = item.id
                                removing = false
                            } label: {
                                HiveRow(hive:item,today:m.today,selected:item.id == h.id)
                            }.buttonStyle(.plain)
                        }
                    }.padding(.trailing,5)
                }.frame(height:CGFloat(min(3,m.book.hives.count))*37-4)
            }
            HStack {
                Text(h.clean).font(.system(size:19,weight:.bold,design:.serif)).lineLimit(2)
                Spacer()
                Button("Edit") { removing = false; m.change { $0.draft = h } }
                Button("Remove") { removing.toggle() }
            }
            ScrollView {
                VStack(alignment:.leading,spacing:8) {
                    if removing {
                        HStack {
                            Text("Delete hive and notes?")
                            Button("Cancel") { removing = false }
                            Button("Delete",role:.destructive) {
                                removing = false
                                selection = nil
                                m.change { $0.hives.removeAll { $0.id == h.id } }
                            }
                        }
                    }
                    VStack(alignment:.leading,spacing:5) {
                        HStack {
                            Text("Day \(m.today-h.start)").font(.title.bold())
                            Spacer()
                            Text(h.stage.name+" · "+Days.label(h.day,year:true))
                        }
                        Comb(days:m.today-h.start,strip:true,play:!preview).frame(height:59).id(h.id)
                        HStack {
                            Label("8 Capped",systemImage:"seal.fill")
                            Spacer()
                            Label("16 Emerges",systemImage:"crown.fill")
                            Spacer()
                            Label("21–28 Mating",systemImage:"heart.fill")
                            Spacer()
                            Label("23–28 Laying",systemImage:"oval.portrait.fill")
                        }.font(.system(size:11,weight:.medium)).foregroundStyle(wax)
                        HStack {
                            Text("Egg · "+Days.label(h.start)).padding(3).overlay(Capsule().stroke(m.today == h.start ? Color.white : Color.clear,lineWidth:1.5))
                            Spacer()
                            Text("Day 28 · "+Days.label(h.start+28))
                        }.font(.callout)
                    }.padding(12).background(caramel.opacity(0.35),in:RoundedRectangle(cornerRadius:14))
                    Text("Reminders").font(.headline)
                    ForEach(Hive.checks,id:\.self) { n in
                        let checked = n <= h.stage.rawValue || (h.done ?? []).contains(n)
                        let end = n == 21 || n == 23 ? " – "+Days.label(h.start+28) : ""
                        Button {
                            update(h) { $0.toggle(n) }
                        } label: {
                            HStack {
                                Image(systemName:checked ? "checkmark.circle.fill" : "circle")
                                Text(n == 21 ? "Mating" : n == 23 ? "Laying" : Hive.title(n))
                                Spacer()
                                Text(Days.label(h.start+n)+end).monospacedDigit()
                            }.frame(height:22).contentShape(Rectangle())
                        }.buttonStyle(.plain).disabled(n <= h.stage.rawValue).foregroundStyle(h.next == n ? wax : cream)
                    }
                    if let n = h.next {
                        Text(Hive.title(n)+" · "+Days.remaining(h.start+n-m.today)).font(.headline).foregroundStyle(wax)
                    } else { Text("All reminders done").foregroundStyle(wax) }
                    Text("Inspection notes").font(.headline)
                    TextEditor(text:Binding(get:{h.notes ?? ""},set:{ s in
                        if s.utf8.count <= 2000 { update(h) { $0.notes = s } }
                    })).frame(height:64).padding(5).scrollContentBackground(.hidden).background(Color(red:0.29,green:0.18,blue:0.10),in:RoundedRectangle(cornerRadius:8))
                    Text("Notes · \((h.notes ?? "").utf8.count) / 2000 bytes").font(.caption)
                }.padding(.trailing,4)
            }.id(h.id)
        }
    }
    func update(_ h: Hive,_ edit:(inout Hive)->Void) {
        m.change { book in
            if let i = book.hives.firstIndex(where:{$0.id == h.id}) { edit(&book.hives[i]) }
        }
    }
}
