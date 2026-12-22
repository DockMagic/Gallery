import SwiftUI
import DockMagicKit

struct BeadPopup: View {
    let c: PopupContext
    @ObservedObject var store = BeadStore.shared
    @State private var selection: UUID?
    @State private var offset = 0
    @State private var confirm = false
    @Environment(\.accessibilityReduceMotion) var reduce
    let week = ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"]
    let colors = ["Clay","Sea","Honey","Moss","Slate","Berry"]
    func icon(_ s:String,_ label:String,_ action:@escaping ()->Void) -> some View {
        Button(action:action) { Image(systemName:s).frame(width:26,height:26).contentShape(Rectangle()) }.accessibilityLabel(label).help(label)
    }
    func pill(_ text:String,_ action:@escaping ()->Void) -> some View {
        Button(action:action) { Text(text).bold().padding(.horizontal,14).padding(.vertical,8).foregroundStyle(.white).background(glaze[1],in:Capsule()) }
    }
    func previewJournal(_ t:Int) -> Journal {
        guard c.isPreview else { return store.journal }
        if c.previewState == .empty { return Journal() }
        var sample = Journal.sample(t)
        if c.previewExample == "Rest" {
            for i in sample.cords.indices {
                sample.cords[i].days.remove(Day.weekday(t))
                sample.cords[i].done = sample.cords[i].done.filter { Day.weekday($0) != Day.weekday(t) }
            }
        }
        return sample
    }
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { _ in
            let t = Day.number()
            let j = previewJournal(t)
            let loading = c.isPreview ? c.previewState == .loading : !store.ready
            VStack(spacing:10) {
                HStack {
                    Text("Habit Beads").font(.system(size:26,weight:.bold,design:.serif))
                    Spacer()
                    if !loading && j.draft == nil && c.previewExample != "Edit" {
                        icon(j.sound ? "speaker.wave.1" : "speaker.slash",j.sound ? "Mute clicks" : "Enable clicks"){ store.journal.sound.toggle() }
                        if !j.cords.isEmpty {
                            pill("Add habit"){ store.journal.draft = Cord(color:j.cords.count%6) }
                        }
                    }
                }
                if store.error && !c.isPreview {
                    Button(store.ready ? "Changes unsaved · Retry" : "Couldn’t load habits · Retry") {
                        if store.ready { store.save() } else { Task { await store.load() } }
                    }
                }
                if !loading, let draft = j.draft ?? (c.previewExample == "Edit" ? j.cords.first : nil) {
                    editor(draft,j,t)
                } else if loading || j.cords.isEmpty {
                    Spacer()
                    Strand(count:7,diameter:42).frame(height:98).padding(.bottom,22)
                    Text(loading ? "Gathering your cords" : "Your first cord").font(.system(size:23,weight:.semibold,design:.serif))
                    if !loading {
                        Text("Choose a habit and its weekdays.\nTap a bead each day you do it.").multilineTextAlignment(.center).lineSpacing(4)
                        pill("Add a habit"){ store.journal.draft = Cord() }.padding(.top,8)
                    }
                    Spacer()
                    Spacer()
                } else if let selected = j.cords.first(where:{$0.id == selection}) ?? j.cords.first {
                    HStack {
                        Text(Day.label(t,"EEEE, MMMM d")).bold()
                        Spacer()
                        Text("Tap a bead to thread or undo").font(.system(size:12))
                    }
                    ScrollView {
                        VStack(spacing:6) {
                            ForEach(j.cords) { item in
                                row(item,t,item.id == selected.id)
                            }
                        }.padding(.vertical,2)
                    }.frame(maxHeight:230)
                    calendar(selected,t)
                }
            }.font(.system(size:14)).foregroundStyle(ink).buttonStyle(.plain)
             .padding(16).frame(width:c.size.width,height:c.size.height,alignment:.top)
             .background(Linen()).environment(\.colorScheme,.light)
        }.task { if !c.isPreview { await store.load() } }
    }
    func row(_ item:Cord,_ t:Int,_ active:Bool) -> some View {
        let runs = item.runs(t)
        return HStack(spacing:8) {
            Button {
                selection = item.id
                offset = 0
            } label: {
                VStack(alignment:.leading,spacing:4) {
                    HStack(spacing:5) {
                        Text(item.name).font(.system(size:16,weight:.bold,design:.serif)).lineLimit(1)
                        Spacer(minLength:0)
                        Text("Current \(runs.0)   Best \(runs.1)").font(.system(size:12,weight:.medium)).monospacedDigit()
                    }
                    Strand(cord:item,today:t).frame(height:28)
                        .animation(reduce ? nil : .easeOut(duration:0.28),value:item.done)
                }.contentShape(Rectangle())
            }
            if item.due(t) {
                Button { store.tap(item.id,t) } label: { ThreadButton(cord:item,today:t,size:40) }
                    .accessibilityLabel(item.done.contains(t) ? "Undo today" : "Thread today")
            } else { Text("Rest").font(.system(size:12)).frame(width:40) }
            icon("pencil","Edit "+item.name){ store.journal.draft = item }
        }.padding(.horizontal,10).frame(height:70)
         .background(.white.opacity(active ? 0.58 : 0.26),in:RoundedRectangle(cornerRadius:13))
         .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(active ? glaze[item.color] : .clear,lineWidth:1.4))
    }
    func calendar(_ item:Cord,_ t:Int) -> some View {
        let first = Day.month(t,offset)
        let next = Day.month(t,offset+1)
        return VStack(spacing:4) {
            HStack(spacing:4) {
                Text(item.name).lineLimit(1).font(.system(size:16,weight:.bold,design:.serif))
                Spacer(minLength:0)
                icon("chevron.left","Previous month"){ offset -= 1 }.disabled(first <= item.first)
                Text(Day.label(first,"MMMM yyyy")).font(.system(size:14,weight:.semibold)).fixedSize()
                icon("chevron.right","Next month"){ offset += 1 }.disabled(offset == 0)
            }
            HStack(spacing:0) {
                ForEach(week,id:\.self) { day in Text(day).bold().frame(maxWidth:.infinity) }
            }
            Grid(horizontalSpacing:0,verticalSpacing:0) {
                ForEach(0..<6,id:\.self) { r in
                    GridRow {
                        ForEach(0..<7,id:\.self) { col in
                            let d = first-Day.weekday(first)+7*r+col
                            if d >= first && d < next {
                                cell(item,d,t,first)
                            } else { Color.clear.frame(height:31) }
                        }
                    }
                }
            }
            HStack {
                Gem(index:item.color,size:11)
                Text("Done")
                Knot()
                Text("Missed")
                Spacer()
                Text("Tap a date to edit")
            }
        }.font(.system(size:12)).padding(.horizontal,8)
    }
    func cell(_ item:Cord,_ d:Int,_ t:Int,_ first:Int) -> some View {
        let due = item.due(d)
        return Button { store.tap(item.id,d) } label: {
            VStack(spacing:1) {
                Text(String(d-first+1)).font(.system(size:12,weight:d == t ? .heavy : .medium)).foregroundStyle(ink.opacity(due ? 1 : 0.5))
                Group {
                    if item.done.contains(d) { Gem(index:item.color,size:11) }
                    else if due && d < t { Knot() }
                    else if due { Circle().strokeBorder(ink.opacity(0.65)).frame(width:9,height:9) }
                    else { Color.clear }
                }.frame(height:11)
            }.frame(maxWidth:.infinity).frame(height:31)
                .background(d == t ? Color.white.opacity(0.75) : .clear,in:RoundedRectangle(cornerRadius:8)).contentShape(Rectangle())
        }.disabled(!due || d > t)
    }
    func editor(_ draft:Cord,_ j:Journal,_ t:Int) -> some View {
        let existing = j.cords.firstIndex{$0.id == draft.id}
        let valid = !draft.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && !draft.days.isEmpty
        return VStack(alignment:.leading,spacing:18) {
            Text(existing == nil ? "New habit" : "Edit habit").font(.system(size:20,weight:.bold,design:.serif))
            TextField("Habit name",text:Binding(get:{store.journal.draft?.name ?? draft.name},set:{store.journal.draft?.name = String($0.prefix(40))})).textFieldStyle(.plain).padding(10).background(.white.opacity(0.6),in:RoundedRectangle(cornerRadius:9))
            Text("Choose your glaze").bold()
            HStack {
                ForEach(0..<6,id:\.self) { i in
                    Button { store.journal.draft?.color = i } label: {
                        Gem(index:i,size:34).padding(5).overlay(Circle().strokeBorder(i == draft.color ? ink : .clear,lineWidth:2))
                    }.accessibilityLabel(colors[i])
                    if i != 5 { Spacer(minLength:0) }
                }
            }
            Text("Repeat on").bold()
            HStack(spacing:4) {
                ForEach(0..<7,id:\.self) { i in
                    let on = draft.days.contains(i)
                    Button {
                        if on { store.journal.draft?.days.remove(i) } else { store.journal.draft?.days.insert(i) }
                    } label: {
                        Text(week[i]).font(.system(size:13,weight:.semibold)).frame(maxWidth:.infinity).frame(height:34).foregroundStyle(on ? .white : ink).background(on ? glaze[1] : .white.opacity(0.55),in:Capsule())
                    }
                }
            }
            Text(draft.days.isEmpty ? "Choose at least one day." : "Rest days leave your run intact. Changes start today.").font(.system(size:13))
            Spacer()
            if existing != nil {
                if confirm {
                    HStack {
                        Text("Delete this cord and its history?")
                        Spacer()
                        Button("Keep"){ confirm = false }
                        Button("Delete"){
                            store.journal.cords.removeAll{$0.id == draft.id}
                            store.journal.draft = nil
                            offset = 0
                            confirm = false
                        }.bold()
                    }.font(.system(size:13))
                } else { Button("Delete habit"){ confirm = true } }
            }
            HStack {
                Button("Cancel"){ store.journal.draft = nil; confirm = false }
                Spacer()
                pill("Save habit"){
                    var updated = j
                    var item = draft
                    if let i = existing { item = j.cords[i] } else { item.start = t }
                    item.change(draft,today:t)
                    if let i = existing { updated.cords[i] = item } else { updated.cords.insert(item,at:0) }
                    updated.draft = nil
                    selection = item.id
                    offset = 0
                    confirm = false
                    store.journal = updated
                }.disabled(!valid).opacity(valid ? 1 : 0.45).keyboardShortcut(.defaultAction)
            }
        }.padding(.vertical,14)
    }
}
