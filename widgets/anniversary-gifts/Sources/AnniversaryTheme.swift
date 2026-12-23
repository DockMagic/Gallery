import DockMagicKit
import SwiftUI

let anniversaryTitle = "Anniversary Theme"

struct AnniversaryTheme: DockWidget {
    let id = "anniversary-theme"
    let name = anniversaryTitle
    let symbol = "gift"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:424,height:648)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["New couple","Number only"] }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Tray(c:c) }
}

struct Page {
    var book: Book
    var events:[Event]
    var status:String?
    @MainActor init(_ model: Ledger,_ preview:Bool,_ state:PreviewState?,_ example:String?) {
        if preview {
            status = state == .failed ? "Read error" : state == .loading ? "Loading" : nil
            let demo = [
                Couple(name:"June & Robin",date:example == "Number only" ? "2019-04-19":"1986-04-19",gift:"Garnet-red glass vase"),
                Couple(name:"Sam & Lee",date:"2001-05-08",gift:"Engraved photo frame"),
                Couple(name:"Alex & Jules",date:"1996-08-22"),
                Couple(name:"Kit & Lou",date:"2021-11-14",gift:"Olive wood bowl"),
                Couple(name:"Ari & Sky",date:"2019-12-10")]
            book = Book(pairs:state == .empty || status != nil ? []:demo,draft:example == "New couple" ? Couple(date:"2021-06-12"):nil)
            events = book.sorted(greg.date(from:DateComponents(year:2026,month:4,day:7)) ?? Date())
        } else {
            book = model.book
            status = model.ready ? nil : model.failure.isEmpty ? "Loading":"Read error"
            events = book.sorted(model.now)
        }
    }
}

struct Face:View {
    let c:TileContext
    @ObservedObject var model:Ledger
    init(c:TileContext) { self.c = c; model = c.isPreview ? Ledger.preview : Ledger.shared }
    var body:some View {
        let page = Page(model,c.isPreview,c.previewState,c.previewExample)
        let e = page.events.first
        let w = c.size.width, h = c.size.height
        let wide = w > h*1.65
        let full = c.tier == .full
        let title = page.status ?? e?.countdown ?? "Add couple"
        let year = e?.years ?? 0
        let detail = e.map { item in
            item.material.map { "\(item.years) · \($0)" } ?? "Year \(item.years)"
        } ?? "Anniversary"
        let value = Text(title).font(.system(size:e == nil ? 13:min(38,h*(wide ? 0.36:0.28)),weight:.bold,design:.rounded)).minimumScaleFactor(0.74)
        let label = Text(detail).font(.system(size:max(10,h*0.19),weight:.semibold,design:.serif)).foregroundStyle(brass).minimumScaleFactor(0.8)
        let names = Text(e?.pair.name ?? "").font(.system(size:max(11,h*0.18),weight:.medium)).foregroundStyle(ivory).minimumScaleFactor(0.9).truncationMode(.middle)
        Group {
            if wide {
                HStack(spacing:w*0.035) {
                    SampleStrip(year:year,size:h*(full ? 0.78:0.68)).id(e?.id)
                    VStack(alignment:.leading,spacing:0) {
                        if full && e != nil { names }
                        value
                        if c.tier == .glyph && e != nil {
                            Text("Year \(year)").font(.system(size:10,weight:.medium)).foregroundStyle(brass)
                        } else { label }
                    }
                }.padding(.horizontal,4)
            } else if full {
                VStack(spacing:1) {
                    if e != nil { names }
                    HStack(spacing:3) {
                        Well(year:year,size:h*0.39,raised:e != nil).id(e?.id)
                        if let e {
                            VStack(spacing:-2) {
                                Text(e.days == 0 ? "Today":String(e.days)).font(.system(size:h*0.29,weight:.bold,design:.rounded)).minimumScaleFactor(0.75)
                                if e.days > 0 { Text(e.days == 1 ? "day":"days").font(.system(size:10,weight:.medium)) }
                            }
                        } else { value }
                    }
                    label
                }.padding(.horizontal,4)
            } else if let e, e.days == 0 && w < 50 {
                VStack(spacing:0) {
                    HStack(spacing:2) {
                        Well(year:year,size:h-12,raised:true)
                        Text(String(year)).font(.system(size:10,weight:.medium)).foregroundStyle(brass)
                    }
                    Text("Today").font(.system(size:11,weight:.bold)).fontWidth(.condensed)
                }
            } else if let e {
                let small = min(h-12,w*0.4)
                HStack(spacing:1) {
                    VStack(spacing:0) {
                        Well(year:year,size:small,raised:true).id(e.id)
                        Text(String(year)).font(.system(size:10,weight:.semibold)).fontWidth(.condensed).foregroundStyle(velvet).minimumScaleFactor(0.8)
                            .frame(width:max(small,w*0.35),height:10)
                            .background(brass,in:RoundedRectangle(cornerRadius:2))
                    }.frame(width:max(small,w*0.35))
                    VStack(spacing:-1) {
                        Text(e.days == 0 ? "Today":String(e.days))
                            .font(.system(size:max(11,h*0.47),weight:.bold,design:.rounded))
                            .minimumScaleFactor(0.68)
                        if e.days > 0 { Text(e.days == 1 ? "day":"days").font(.system(size:max(10,h*0.27),weight:.medium)).fontWidth(.condensed) }
                    }
                }.padding(.horizontal,1)
            } else {
                VStack(spacing:0) {
                    Well(year:0,size:h-12)
                    Text(page.status == nil ? "Add":page.status == "Loading" ? "Wait":"Error").font(.system(size:10,weight:.medium))
                }
            }
        }
        .lineLimit(1).foregroundStyle(ivory)
        .frame(width:w,height:h)
        .background(lining)
        .clipShape(RoundedRectangle(cornerRadius:h*0.19))
        .overlay(RoundedRectangle(cornerRadius:h*0.19).strokeBorder(brass.opacity(c.isPopupOpen ? 1:c.isHovered ? 0.85:0.46),lineWidth:c.isPopupOpen ? 2.5:1))
        .brightness(c.isHovered ? 0.09:0)
        .scaleEffect(c.isPressed ? 0.91:1)
        .tileValue(e?.spoken ?? "Anniversary, \(title)")
    }
}

struct Tray:View {
    let c:PopupContext
    @ObservedObject var m:Ledger
    init(c:PopupContext) { self.c = c; m = c.isPreview ? Ledger.preview : Ledger.shared }
    @State var selected:Int?
    @State var deleting = false
    var body:some View {
        let page = Page(m,c.isPreview,c.previewState,c.previewExample)
        let first = page.events.first
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(anniversaryTitle).font(.system(size:23,weight:.semibold,design:.serif))
                Spacer()
                if page.status == nil && page.book.draft == nil {
                    Button("Add couple") { deleting = false; m.change{$0.draft = Couple(date:Couple.dateString(Date()))} }.buttonStyle(.borderedProminent).tint(ink(0x32716c))
                }
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:6),spacing:7) {
                ForEach(samples.keys.sorted(),id:\.self) { year in
                    Button {
                        selected = selected == year ? nil:year
                    } label:{
                        VStack(spacing:3) {
                            Well(year:year,size:52,raised:year == first?.years)
                            Text(String(year)).font(.system(size:12,weight:.bold,design:.serif))
                                .frame(width:34,height:16)
                                .foregroundStyle(selected == year ? velvet:brass)
                                .background(selected == year ? brass:.clear,in:Capsule())
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).help("Year \(year) · \(samples[year] ?? "")")
                }
            }.padding(9).background(.black.opacity(0.32),in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(rim,lineWidth:2))
            HStack {
                Text(selected.map{"Year \($0) · \(samples[$0] ?? "")"} ?? "Select a sample").bold()
                Spacer()
                Text("Traditions vary by country")
            }.font(.system(size:12)).foregroundStyle(brass)
            if !c.isPreview && !m.failure.isEmpty { notice(m.failure) }
            if let state = page.status {
                center(state == "Loading" ? "Opening your tray":"Couldn’t open your tray",state == "Loading" ? "Reading saved dates locally.":"Your saved data is unchanged.")
            } else if let draft = page.book.draft {
                editor(draft,page.book)
            } else {
                if page.events.isEmpty {
                    center("Your tray is ready","Add a couple and their wedding date to start your countdown.")
                } else {
                    Text("The year ahead").font(.system(size:17,weight:.medium,design:.serif))
                    GeometryReader { area in
                        let count: CGFloat = area.size.height >= 274 ? 4 : 3
                        let height = max(64, floor((area.size.height + 6) / count) - 6)
                        ScrollView {
                            LazyVStack(spacing:6) {
                                ForEach(page.events) { event in
                                    row(event,event.id == first?.id,height)
                                }
                            }.padding(.trailing,5)
                        }
                    }
                }
                if !c.isPreview && !m.reminderIssue.isEmpty { notice(m.reminderIssue) }
                Toggle("Remind me 14 days before at 9 AM",isOn:Binding(get:{page.book.alerts ?? true},set:{ v in m.change{$0.alerts = v} })).toggleStyle(.switch).controlSize(.small)
            }
        }.font(.system(size:14)).foregroundStyle(ivory).padding(18)
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).background(lining)
        .environment(\.colorScheme,.dark)
        .onAppear { if !c.isPreview { m.refresh() } }
    }
    func center(_ title:String,_ subtitle:String)->some View {
        VStack(spacing:10) {
            Well(year:0,size:67)
            Text(title).font(.system(size:20,design:.serif))
            Text(subtitle).foregroundStyle(brass).frame(maxWidth:270).multilineTextAlignment(.center)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    func notice(_ message:String)->some View {
        HStack { Text(message).foregroundStyle(brass); Spacer(); Button("Retry"){m.retry()} }.font(.system(size:12))
    }
    func row(_ e:Event,_ next:Bool,_ height:CGFloat)->some View {
        Button {
            deleting = false
            m.change{$0.draft = e.pair}
        } label:{
            HStack(spacing:12) {
                Well(year:e.years,size:52,raised:next)
                VStack(alignment:.leading,spacing:2) {
                    HStack {
                        Text(e.pair.name).font(.system(size:16,weight:.semibold,design:.serif))
                        Spacer()
                        Text(e.countdown).bold().foregroundStyle(brass).fixedSize()
                    }
                    Text("\(e.stamp)   ·   Year \(e.years)" + (e.material.map{"   ·   "+$0} ?? "")).foregroundStyle(ivory.opacity(0.85))
                    Label(e.pair.gift.flatMap{$0.isEmpty ? nil:$0} ?? "Add gift idea",systemImage:"gift").foregroundStyle(brass)
                }.font(.system(size:12)).lineLimit(1)
                Image(systemName:"chevron.right").font(.caption)
            }.padding(.horizontal,11).frame(height:height).background(.white.opacity(next ? 0.095:0.045),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(brass.opacity(next ? 0.65:0.14)))
        }.buttonStyle(.plain)
    }
    func field(_ path:WritableKeyPath<Couple,String>)->Binding<String> {
        Binding(get:{m.book.draft?[keyPath:path] ?? ""},set:{v in m.change{$0.draft?[keyPath:path] = v}})
    }
    func editor(_ d:Couple,_ b:Book)->some View {
        let edit = b.pairs.contains{$0.id == d.id}
        let now = Date()
        let earliest = greg.date(from:DateComponents(year:1583,month:1,day:1)) ?? now
        let selection = Binding<Date>(
            get: { d.wedding(now) ?? greg.startOfDay(for:now) },
            set: { value in m.change { $0.draft?.date = Couple.dateString(min(value,now)) } }
        )
        return VStack(alignment:.leading,spacing:9) {
            Text(edit ? "Edit couple":"New couple").font(.system(size:19,design:.serif))
            Text("Couple")
            TextField("Names",text:field(\.name))
            DatePicker("Wedding date",selection:selection,in:min(earliest,now)...now,displayedComponents:.date)
                .datePickerStyle(.compact)
                .environment(\.locale,Locale(identifier:"en_US"))
                .environment(\.calendar,greg)
            if d.wedding(now) == nil {
                Button("Use today") { selection.wrappedValue = now }
            }
            if let event = d.next(Date()) {
                Text("\(event.stamp) · Year \(event.years) · \(event.countdown)").foregroundStyle(brass)
            } else if !d.date.isEmpty { Text("Enter a valid date from 1583 through today.").foregroundStyle(brass) }
            Text("Gift idea")
            TextField("Optional",text:Binding(get:{d.gift ?? ""},set:{v in m.change{$0.draft?.gift = v}}),axis:.vertical).lineLimit(2...4)
            Spacer()
            HStack {
                if edit {
                    Button(deleting ? "Confirm removal":"Remove",role:.destructive) {
                        if deleting { m.change{$0.pairs.removeAll{$0.id == d.id}; $0.draft = nil} }
                        deleting.toggle()
                    }
                }
                Spacer()
                Button("Cancel"){ m.change{$0.draft = nil} }
                Button("Save") { m.change{try? $0.commit(Date())} }.keyboardShortcut(.defaultAction)
                    .disabled(d.wedding(Date()) == nil || d.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
        }.textFieldStyle(.roundedBorder)
    }
}
