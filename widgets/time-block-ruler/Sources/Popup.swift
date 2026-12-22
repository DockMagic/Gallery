import SwiftUI
import DockMagicKit

enum Page: String, CaseIterable {
    case today = "Today", tomorrow = "Tomorrow", templates = "Templates", review = "Review"
}

struct RulerPopup: View {
    var c: PopupContext
    @ObservedObject var model: Notebook
    @State private var page = Page.today
    @State private var offset = 0
    @State private var selected: UUID?
    @State private var previewBlock: Block?
    @State private var confirm: UUID?
    @State private var deleting = false
    @FocusState private var naming: Bool
    @Environment(\.accessibilityReduceMotion) var reduce

    var body: some View {
        MinuteClock(preview:c.isPreview) { now in
            let day = c.isPreview && c.previewExample == "Tomorrow" ? 1 : offset
            let date = Scale.key(now, day)
            let blocks = model.book.days[date] ?? []
            let active = c.isPreview ? (Page(rawValue:c.previewExample ?? "") ?? .today) : page
            let marked = c.isPreview ? blocks.first(where: { $0.start == 12 })?.id : selected
            let target = previewBlock ?? blocks.first { $0.id == marked }
            VStack(spacing:12) {
                header(date)
                tabs(active)
                if !model.ready {
                    Spacer()
                    Text(model.storageIssue.isEmpty ? "Opening plans…" : model.storageIssue)
                    Spacer()
                } else {
                    switch active {
                    case .today, .tomorrow:
                        Scales(blocks:blocks,minute:day == 0 ? Scale.minute(now) : nil,
                               selected: c.isPreview ? .constant(marked) : $selected,
                               commit: { block, added in
                                   if !blocks.contains(block) { model.update { $0.set(block,on:date) } }
                                   selected = block.id
                                   naming = added
                               }, feedback: { previewBlock = $0 })
                            .id(date)
                        editor(target,blocks,date)
                    case .templates:
                        templates(blocks,date)
                    case .review:
                        review(blocks)
                    }
                }
                HStack(spacing:6) {
                    if !model.storageIssue.isEmpty || !model.alertIssue.isEmpty {
                        Image(systemName:"exclamationmark.triangle")
                        Text(model.storageIssue.isEmpty ? model.alertIssue : model.storageIssue)
                    } else {
                        Image(systemName:"ruler")
                        Text(active == .templates ? "Saved on this Mac" : (active == .review ? "Share of planned time by hatch" : "Drag to draw · Pull edges to resize · 15 min"))
                    }
                    Spacer()
                    Text(Scale.duration(Layout.total(blocks)) + " planned").fontWeight(.bold)
                }
                .font(lettering(11)).foregroundStyle(lead).frame(height:17)
            }
            .padding(20)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(Vellum())
            .foregroundStyle(graphite)
            .tint(vermilion)
            .environment(\.colorScheme,.light)
            .onChange(of: now) { old,new in
                model.refresh()
                if Scale.key(old) != Scale.key(new) {
                    if offset == 1 && Scale.key(old,1) == Scale.key(new) {
                        offset = 0
                        if page == .tomorrow { page = .today }
                    } else { selected = nil }
                    previewBlock = nil
                    confirm = nil
                }
            }
        }
        .task { await model.load(); model.refresh(force:true) }
    }

    func header(_ key: String) -> some View {
        let date = Scale.instant(key,0) ?? Date()
        let label = date.formatted(Date.FormatStyle().weekday(.abbreviated).month(.abbreviated).day().year().locale(Locale(identifier:"en_US")))
        return HStack(spacing:10) {
            Tools().frame(width:43,height:43)
            Text("Block Ruler").font(serif(32)).tracking(-0.7)
            Spacer()
            Text(label.uppercased()).font(lettering(12,.semibold)).foregroundStyle(lead)
            Rectangle().fill(lead.opacity(0.6)).frame(width:1,height:22)
            Button {
                model.update { $0.alerts.toggle() }
            } label: {
                let on = model.book.alerts && model.alertIssue.isEmpty
                HStack(spacing:5) {
                    Image(systemName:on ? "bell.fill" : "bell.slash")
                    Text(on ? "Alerts on" : (model.book.alerts ? "Alerts limited" : "Alerts off"))
                }.foregroundStyle(on ? Kind.focus.ink : lead).font(.system(size:12,weight:.semibold))
                .frame(height:28).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Toggle notifications at the start of each block")
        }.frame(height:44)
    }

    func tabs(_ active: Page) -> some View {
        HStack(spacing:0) {
            ForEach(Page.allCases,id:\.self) { item in
                Button {
                    withAnimation(reduce ? nil : .easeOut(duration:0.18)) {
                        naming = false
                        confirm = nil
                        previewBlock = nil
                        if item == .today || item == .tomorrow {
                            offset = item == .today ? 0 : 1
                            selected = nil
                        }
                        page = item
                    }
                } label: {
                    HStack(spacing:6) {
                        if item == .templates { Image(systemName:"square.on.square") }
                        if item == .review { Image(systemName:"chart.bar.xaxis") }
                        Text(item.rawValue)
                    }
                    .font(.system(size:13,weight:.semibold))
                    .foregroundStyle(active == item ? paper : graphite)
                    .frame(maxWidth:.infinity).frame(height:34)
                    .background(active == item ? graphite : paper.opacity(0.55))
                    .overlay(alignment:.leading) { if item != .today { Rectangle().fill(graphite).frame(width:1) } }
                }.buttonStyle(.plain)
            }
        }.border(graphite)
    }

    func editor(_ b: Block?,_ blocks: [Block],_ date: String) -> some View {
        Group {
            if let b {
                VStack(spacing:10) {
                    HStack(spacing:10) {
                        TextEditor(text:Binding(get:{b.name},set:{ value in
                            if let current = model.book.days[date]?.first(where: { $0.id == b.id }) {
                                var updated = current
                                updated.name = String(value.prefix(72)).replacingOccurrences(of:"\n",with:" ")
                                model.update(typing:true) { $0.set(updated,on:date) }
                            }
                        }))
                        .scrollContentBackground(.hidden)
                        .font(.system(size:b.name.count > 30 ? 12 : 14,weight:.semibold))
                        .focused($naming)
                        .onKeyPress(.return) { naming = false; return .handled }
                        .padding(.horizontal,4).padding(.vertical,4)
                        .frame(height:40)
                        .overlay(alignment:.topLeading) {
                            if b.name.isEmpty {
                                Text("Block name").font(.system(size:14)).foregroundStyle(lead)
                                    .padding(.leading,9).padding(.top,4).allowsHitTesting(false)
                            }
                        }
                        .background(Color.white.opacity(0.48)).border(lead)
                        .accessibilityLabel("Block name")
                        stepper(b,.start,blocks,date)
                        Image(systemName:"arrow.right").font(.caption)
                        stepper(b,.end,blocks,date)
                        Button {
                            model.update { $0.days[date]?.removeAll { $0.id == b.id } }
                            selected = nil
                        } label: { Image(systemName:"trash").frame(width:27,height:30).foregroundStyle(vermilion) }
                        .buttonStyle(.plain).accessibilityLabel("Delete block").help("Delete block")
                    }
                    HStack(spacing:8) {
                        ForEach(Kind.allCases,id:\.self) { k in
                            Button {
                                var changed = b
                                changed.kind = k
                                model.update { $0.set(changed,on:date) }
                            } label: {
                                HStack(spacing:6) {
                                    Hatch(kind:k).frame(width:22,height:17).border(k.ink)
                                    Text(k.rawValue).font(.system(size:12,weight:.semibold))
                                }
                                .frame(maxWidth:.infinity).frame(height:32)
                                .foregroundStyle(b.kind == k ? paper : graphite)
                                .background(b.kind == k ? graphite : paper)
                                .border(b.kind == k ? graphite : lead.opacity(0.65))
                            }.buttonStyle(.plain)
                        }
                    }
                }
            } else {
                HStack(spacing:14) {
                    Tools().frame(width:54,height:54)
                    VStack(alignment:.leading,spacing:5) {
                        Text(blocks.isEmpty ? "Draw your first block" : "Shape your day").font(serif(21))
                        Text("Drag on a blank section or click for an hour.").font(.system(size:13))
                        Text("Select a block to name, move or hatch it.").font(.system(size:13))
                    }
                    Spacer()
                    Button("Templates") { page = .templates }.buttonStyle(DraftButton(dark:true))
                }
            }
        }
        .padding(.horizontal,13).frame(height:100)
        .background(paper.opacity(0.8)).border(graphite)
    }

    func stepper(_ b: Block,_ edge: Edit,_ list: [Block],_ date: String) -> some View {
        HStack(spacing:1) {
            ForEach([-1,1], id:\.self) { delta in
                let next = Layout.change(b,edge,by:delta,in:list)
                if delta == 1 {
                    Text(Scale.time(edge == .start ? b.start : b.end)).font(lettering(13,.bold))
                }
                Button {
                    model.update { $0.set(next,on:date) }
                } label: {
                    Image(systemName:delta == 1 ? "plus" : "minus").font(.system(size:11,weight:.bold)).frame(width:24,height:30).contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(next == b)
                .accessibilityLabel((edge == .start ? "Start " : "End ") + (delta == 1 ? "later" : "earlier"))
            }
        }.background(paper).border(lead.opacity(0.7))
    }

    func dayPicker(_ title: String) -> some View {
        HStack {
            Text(title).font(serif(23))
            Spacer()
            HStack(spacing:0) {
                ForEach(0...1,id:\.self) { i in
                    Button(i == 0 ? "Today" : "Tomorrow") {
                        offset = i
                        selected = nil
                        confirm = nil
                    }.buttonStyle(DraftButton(dark:offset == i))
                }
            }
        }
    }

    func templates(_ blocks: [Block],_ date: String) -> some View {
        VStack(spacing:12) {
            dayPicker("Day templates")
            HStack {
                TextField("Template name", text:Binding(get:{ model.book.draft },set:{ v in
                    model.update { $0.draft = String(v.prefix(40)) }
                })).textFieldStyle(.plain).padding(8).background(paper).border(lead)
                let name = model.book.draft.trimmingCharacters(in:.whitespaces)
                Button("Save \(offset == 0 ? "today" : "tomorrow") as template") {
                    model.update {
                        $0.sheets.insert(Sheet(name:name,blocks:blocks),at:0)
                        $0.draft = ""
                    }
                }.buttonStyle(DraftButton(dark:true))
                    .disabled(name.isEmpty || blocks.isEmpty || model.book.sheets.count >= 12)
            }
            if blocks.isEmpty || model.book.sheets.count >= 12 {
                Text(blocks.isEmpty ? "Draw a block on this day before saving it." : "12 templates saved. Remove one to save another.")
                    .font(.callout)
            }
            if model.book.sheets.isEmpty {
                Spacer()
                Tools().frame(width:70,height:70)
                Text("Keep a day to use again").font(serif(22))
                Text("Name a plan above to save a reusable copy.").font(.callout)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing:8) {
                        ForEach(model.book.sheets) { sheet in
                            templateRow(sheet,blocks,date)
                        }
                    }.padding(.trailing,10)
                }
            }
        }
        .frame(maxHeight:.infinity)
    }

    func templateRow(_ sheet: Sheet,_ blocks: [Block],_ date: String) -> some View {
        HStack(spacing:12) {
            VStack(alignment:.leading,spacing:6) {
                Text(sheet.name).font(.system(size:14,weight:.bold)).lineLimit(2)
                if confirm == sheet.id {
                    Text(deleting ? "Delete this template?" : "Replace all blocks for \(offset == 0 ? "today" : "tomorrow")?")
                        .font(.callout).foregroundStyle(vermilion)
                } else {
                    strip(sheet.blocks).frame(height:24)
                    HStack {
                        Text("\(sheet.blocks.count) " + (sheet.blocks.count == 1 ? "block" : "blocks"))
                        Spacer()
                        if let a = sheet.blocks.first, let b = sheet.blocks.last {
                            Text(Scale.time(a.start) + " – " + Scale.time(b.end))
                        }
                    }.font(lettering()).foregroundStyle(lead)
                }
            }
            if confirm == sheet.id {
                Button("Cancel") { confirm = nil }.buttonStyle(DraftButton())
                Button(deleting ? "Delete" : "Replace") {
                    if deleting { model.update { $0.sheets.removeAll { $0.id == sheet.id } } }
                    else { use(sheet,date) }
                    confirm = nil
                }.buttonStyle(DraftButton(danger:true))
            } else {
                Text(Scale.duration(Layout.total(sheet.blocks))).font(lettering(12))
                Button("Use") {
                    if blocks.isEmpty { use(sheet,date) }
                    else { deleting = false; confirm = sheet.id }
                }.buttonStyle(DraftButton(dark:true))
                Button { deleting = true; confirm = sheet.id } label: {
                    Image(systemName:"trash").frame(width:24,height:29)
                }.buttonStyle(.plain).accessibilityLabel("Delete template")
            }
        }.padding(12).background(paper).border(lead)
    }
    func use(_ sheet: Sheet,_ date: String) {
        model.update { $0.apply(sheet,to:date) }
        selected = nil
        page = offset == 0 ? .today : .tomorrow
    }

    func strip(_ blocks: [Block]) -> some View {
        GeometryReader { g in
            let unit = g.size.width / 64
            ForEach(blocks) { b in
                Hatch(kind:b.kind).frame(width:CGFloat(b.length)*unit)
                    .border(b.kind.ink).offset(x:CGFloat(b.start)*unit)
            }
        }.background(paper).border(lead)
    }

    func review(_ blocks: [Block]) -> some View {
        let total = Layout.total(blocks)
        return VStack(spacing:12) {
            dayPicker("Planned time")
            HStack {
                Text(Scale.duration(total)).font(serif(32))
                Text("planned").font(.callout)
                Spacer()
                Text(Scale.duration(960-total) + " open").font(lettering(13))
            }
            strip(blocks).frame(height:32)
            HStack {
                ForEach(0..<5,id:\.self) { i in
                    if i > 0 { Spacer() }
                    Text(Scale.time(i*16)).font(lettering())
                }
            }
            Divider()
            ForEach(Kind.allCases,id:\.self) { k in
                let amount = Layout.total(blocks,k)
                HStack(spacing:12) {
                    Text(k.rawValue).font(.system(size:14,weight:.semibold)).frame(width:74,alignment:.leading)
                    GeometryReader { g in
                        Hatch(kind:k)
                            .frame(width:g.size.width*CGFloat(amount)/CGFloat(max(1,total)))
                            .border(k.ink)
                    }.frame(height:24).background(lead.opacity(0.09))
                    Text(Scale.duration(amount)).font(lettering(13,.bold)).frame(width:75,alignment:.trailing)
                    Text("\(Int((Double(amount)*100/Double(max(1,total))).rounded()))%")
                        .font(lettering(12)).frame(width:38,alignment:.trailing)
                }.frame(maxHeight:.infinity)
            }
        }.padding(14).background(paper.opacity(0.68)).border(graphite)
    }
}
