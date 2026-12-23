import DockMagicKit
import SwiftUI
import AppKit

struct PainAtlasPopup: View {
    let c: PopupContext
    @ObservedObject private var store = AtlasStore.shared
    var body: some View {
        let preview = c.isPreview
        let failed = preview ? c.previewState == .failed : store.failed
        let waiting = preview ? c.previewState == .loading : !store.ready
        let example = preview ? c.previewExample ?? "" : ""
        let sample = c.previewState == .empty || failed || waiting ? Journal() : Journal.example(store.today)
        Group {
            if waiting || failed {
                HStack(spacing:20) {
                    Figure(rear:true,marks:[]).frame(width:218,height:450)
                    VStack(spacing:18) {
                        Text("Pain Atlas").font(scriptFont(40)).foregroundStyle(teal)
                        Rule()
                        Text(failed ? "Journal unavailable" : "Opening your journal").font(type(22,true))
                        Text(failed ? "Your saved file has been left untouched. Try opening it again." : "Reading entries from this Mac.").multilineTextAlignment(.center)
                        if failed {
                            Button("Try again") { Task { await store.load() } }.buttonStyle(Press(active:true))
                        }
                    }.frame(width:255)
                }
            } else {
                OpenAtlas(store:store,book:preview ? sample : store.journal,preview:preview,example:example)
            }
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(ink).font(type(16)).background(Vellum(radius:15))
        .task { if !preview { await store.load() } }
    }
}
enum Page: String, CaseIterable { case diary = "Journal", heat = "Heat", region = "Regions", export = "Export" }

struct OpenAtlas: View {
    @ObservedObject var store: AtlasStore
    let book: Journal
    let preview: Bool
    @State var page: Page
    @State var rear: Bool
    @State var dayChoice: Int?
    @State var anchor: Int?
    @State var selected: Region?
    @State var hover: Region?
    @State var calendar: Bool
    @State var deleting = false
    @State var choosing = false
    @State var exported = ""
    @State var exporting = false
    let sampleDraft: Record?
    init(store: AtlasStore,book: Journal,preview: Bool,example: String) {
        self.store = store
        self.book = book
        self.preview = preview
        let draft = example == "Log" ? book.on(store.today).first : nil
        sampleDraft = draft
        let initial = book.on(store.today)
        let onlyBack = initial.first?.region?.back == true && !initial.contains { $0.region?.back == false && $0.score > 0 }
        let region = example == "Region" ? Region.find("B-Lower back") : nil
        _selected = State(initialValue:region)
        _rear = State(initialValue:example == "Heat" || region != nil || (!preview && (store.draft?.region?.back ?? onlyBack)))
        _calendar = State(initialValue:example == "Calendar")
        _page = State(initialValue:example == "Heat" ? .heat : example == "Region" ? .region : example == "Export" ? .export : .diary)
        _dayChoice = State(initialValue:preview ? nil : store.draft?.day)
    }
    var draft: Record? { preview ? sampleDraft : store.draft }
    var today: Int { store.today }
    var day: Int { min(today,dayChoice ?? today) }
    var end: Int { max(day,min(anchor ?? today,day+56,today)) }
    var rows: [Record] { book.on(day) }
    var monthly: [Summary] { Summary.list(book.month(day),end:day) }
    var period: String { Days.label(day-29,"d MMM yyyy")+" – "+Days.label(day) }
    var logged: Set<Int> { Set(book.records.map(\.day)) }
    var marks: [Mark] {
        if page != .diary { return monthly.map { Mark(region:$0.region,value:$0.count) } }
        var showing = rows
        if let draft {
            showing.removeAll { $0 == store.original || $0.id == draft.id }
            showing.append(draft)
        }
        return showing.compactMap { row in row.region.map { Mark(region:$0,value:row.score,pending:row.score == -1) } }
    }
    func move(_ n: Int) {
        let target = min(today,max(Days.range.lowerBound,n))
        if target < end-56 || target > end || target == today {
            anchor = target == today ? nil : min(today,target+28)
        }
        if page == .diary && draft == nil && day != target {
            let spots = book.on(target).filter { $0.score > 0 }
            if !spots.contains(where:{ $0.region?.back == rear }), let face = spots.first?.region?.back { rear = face }
        }
        dayChoice = target == today ? nil : target
        exported = ""
    }
    func edit(_ row: Record) {
        guard !preview else { return }
        store.issue = ""
        store.original = row
        store.draft = row
        page = .diary
        rear = row.region?.back ?? false
        move(row.day)
        selected = nil
    }
    func pick(_ r: Region) {
        guard !preview else { return }
        rear = r.back
        choosing = false
        if var entry = draft {
            entry.place = r.id
            store.draft = entry
            store.issue = ""
        } else if page == .diary {
            if let row = rows.first(where:{$0.place == r.id}) { edit(row) }
            else {
                store.original = nil
                store.issue = ""
                store.draft = Record(day:day,place:r.id,score:-1,feeling:nil)
            }
        } else {
            selected = r
            page = .region
        }
    }
    func save(_ row: Record?) {
        guard !preview else { return }
        deleting = false
        Task {
            if await store.commit(row,original:store.original) { move(row?.day ?? day) }
        }
    }
    var body: some View {
        VStack(spacing:8) {
            HStack(spacing:6) {
                Text("Pain Atlas").font(scriptFont(34)).foregroundStyle(teal)
                Spacer()
                ForEach(Page.allCases,id:\.self) { tab in
                    Button(tab.rawValue) {
                        page = tab
                        selected = nil
                        choosing = false
                        exported = ""
                    }.buttonStyle(Press(active:tab == page,bordered:false))
                }.disabled(draft != nil).opacity(draft != nil ? 0.5 : 1)
            }.frame(height:39)
            Rule()
            HStack(spacing:16) {
                plate.frame(width:228)
                Rectangle().fill(ochre.opacity(0.68)).frame(width:1)
                VStack(alignment:.leading,spacing:10) {
                    if choosing { chooser }
                    else if let draft { editor(draft) }
                    else {
                        switch page {
                        case .diary: diary
                        case .heat: frequency
                        case .region:
                            if let selected { details(selected) }
                            else { regions }
                        case .export: exportPage
                        }
                    }
                }.frame(width:288,alignment:.leading).frame(maxHeight:.infinity,alignment:.topLeading)
            }.frame(maxHeight:.infinity)
            Rule()
            Replay(end:end,day:day,today:today,logged:logged,move:move,calendar:{calendar = true})
                .disabled(draft != nil).opacity(draft == nil ? 1 : 0.48)
        }.padding(.horizontal,23).padding(.vertical,20)
        .disabled(calendar || deleting || store.saving || exporting)
        .overlay {
            if calendar || deleting {
                ZStack {
                    ink.opacity(0.32)
                    if calendar {
                        MonthPicker(selected:draft?.day ?? day,today:today,logged:logged,choose:{ n in
                            if draft != nil && !preview { store.draft?.day = n; store.issue = "" }
                            move(n)
                            calendar = false
                        },close:{ calendar = false })
                    } else if let old = store.original {
                        VStack(spacing:14) {
                            Text("Delete this entry?").font(type(23,true))
                            Text("\(old.region?.title ?? "Region") · \(old.region?.face ?? "") · \(Days.label(old.day))")
                            Rule()
                            HStack {
                                Button("Keep entry") { deleting = false }.buttonStyle(Press())
                                Button("Delete entry") { save(nil) }.buttonStyle(Press(active:true))
                            }
                        }.padding(24).frame(width:338).background(Vellum())
                    }
                }
            }
        }
        .onChange(of:today) { _,_ in
            if let draft { move(draft.day) }
        }
    }
    var plate: some View {
        VStack(spacing:3) {
            HStack {
                ForEach([false,true],id:\.self) { face in
                    Button { rear = face; hover = nil } label: {
                        let count = marks.filter { $0.region.back == face && $0.value > 0 }.count
                        Text((face ? "Back" : "Front") + (count == 0 ? "" : " · \(count)")).frame(width:76)
                    }.buttonStyle(Press(active:rear == face))
                }
            }
            ZStack {
                Canvas { g,s in
                    for left in [false,true] {
                        let x: CGFloat = left ? 6 : s.width-6
                        var p = Path()
                        p.move(to:CGPoint(x:x,y:36))
                        p.addLine(to:CGPoint(x:x,y:s.height-13))
                        for i in 0...32 {
                            let y = 36+CGFloat(i)*(s.height-49)/32
                            p.move(to:CGPoint(x:x,y:y))
                            p.addLine(to:CGPoint(x:x+(left ? 1 : -1)*(i%4 == 0 ? 8 : 3),y:y))
                        }
                        g.stroke(p,with:.color(ochre.opacity(0.85)),lineWidth:0.7)
                    }
                }
                VStack {
                    HStack {
                        Text(rear ? "Left" : "Right")
                        Spacer()
                        Text(rear ? "Right" : "Left")
                    }.font(scriptFont(14)).foregroundStyle(umber).padding(.top,10)
                    Spacer()
                }
                Figure(rear:rear,marks:marks,selection:hover ?? draft?.region ?? selected,heat:page != .diary,animate:!preview,
                       epoch:"\(day)-\(page.rawValue)-\(rear)",pick:pick,hover:{ if hover != $0 { hover = $0 } })
            }
            Text(hover?.title ?? (page == .diary ? "Select a spot on the figure" : "Select a region to inspect"))
                .font(scriptFont(16)).foregroundStyle(teal).frame(height:21)
        }
    }
    func title(_ text: String) -> some View {
        Text(text).font(type(24,true)).foregroundStyle(teal).lineLimit(1).minimumScaleFactor(0.85)
    }
    func small(_ text: String) -> some View {
        Text(text).font(type(15)).foregroundStyle(umber).fixedSize(horizontal:false,vertical:true)
    }
    func badge(_ score: Int) -> some View {
        ZStack {
            if score > 0 { Wash(pigment:.pain(score)).opacity(0.44) }
            Text("\(score)").font(type(22,true)).foregroundStyle(score > 0 ? rust : teal)
        }.frame(width:39,height:39)
    }
    func recordRow(_ row: Record, dated: Bool = false) -> some View {
        Button { edit(row) } label: {
            HStack(spacing:8) {
                badge(row.score)
                VStack(alignment:.leading,spacing:2) {
                    Text(dated ? Days.label(row.day) : row.region?.title ?? "Region").font(type(17,true))
                    Text([dated ? nil : row.region?.face,row.detail].compactMap{$0}.joined(separator:" · ")).font(scriptFont(15)).foregroundStyle(umber)
                }
                Spacer()
                Text("Edit").font(scriptFont(15)).foregroundStyle(teal)
            }.padding(.vertical,6).padding(.trailing,7).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    @ViewBuilder var diary: some View {
        HStack {
            title(day == today ? "Today" : Days.label(day,"d MMM"))
            Spacer()
            Button("Choose region") { choosing = true }.buttonStyle(Press())
        }
        if let peak = rows.first {
            HStack(alignment:.firstTextBaseline,spacing:3) {
                Text("\(peak.score)").font(type(44,true)).foregroundStyle(rust)
                Text("/ 10").font(scriptFont(21)).foregroundStyle(umber)
                Spacer()
                Text("Highest pain").font(scriptFont(19))
            }
            Rule()
            ScrollView {
                VStack(spacing:1) {
                    ForEach(rows) { row in
                        recordRow(row)
                        Rectangle().fill(ochre.opacity(0.45)).frame(height:0.7)
                    }
                }
            }
            small("Select a spot to add or edit a score.")
        } else {
            Spacer()
            title("No entries yet")
            Rule()
            Text("Choose Front or Back, then select where you feel pain.").font(scriptFont(21)).fixedSize(horizontal:false,vertical:true)
            small("Give the spot a score from 0 to 10. Record zero for a pain-free day in that region.")
            small("You can also choose a region by name.")
            Spacer()
            small("One score per region and side each day.")
        }
    }
    @ViewBuilder var chooser: some View {
        HStack {
            title(rear ? "Back regions" : "Front regions")
            Spacer()
            Button("Close") { choosing = false }.buttonStyle(Press())
        }
        ScrollView {
            VStack(spacing:4) {
                ForEach(Region.all.filter{$0.back == rear}) { r in
                    Button { pick(r) } label: { Text(r.title).frame(maxWidth:.infinity,alignment:.leading) }.buttonStyle(Press())
                }
            }.padding(.trailing,10)
        }
    }
    @ViewBuilder func editor(_ row: Record) -> some View {
        let editing = store.original != nil || sampleDraft != nil
        HStack {
            title(editing ? "Edit entry" : "New entry")
            Spacer()
            Button(Days.label(row.day)) { calendar = true }.buttonStyle(Press())
        }
        Button { choosing = true } label: {
            HStack {
                Text("\(row.region?.title ?? "") · \(row.region?.face ?? "")")
                Spacer()
                Image(systemName:"chevron.down").font(.system(size:11))
            }
        }.buttonStyle(Press())
        Rule()
        Text("Pain score").font(type(17,true))
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:6),spacing:6) {
            ForEach(0...10,id:\.self) { value in
                Button {
                    store.draft?.score = value
                    if value == 0 { store.draft?.feeling = nil }
                } label: { Text("\(value)").frame(maxWidth:.infinity) }.buttonStyle(Press(active:row.score == value))
            }
        }
        if row.score == 0 { small("No pain recorded for this spot.") }
        else {
            Text("How does it feel?").font(type(17,true))
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:6) {
                ForEach(Feeling.allCases,id:\.self) { f in
                    Button { store.draft?.feeling = f } label: {
                        Text(f.rawValue).frame(maxWidth:.infinity)
                    }.buttonStyle(Press(active:row.feeling == f))
                }
            }
        }
        Spacer(minLength:0)
        if !store.issue.isEmpty { Text(store.issue).font(type(14,true)).foregroundStyle(rust) }
        HStack {
            if editing { Button("Delete") { deleting = true }.buttonStyle(Press()) }
            Spacer()
            Button("Cancel") {
                store.draft = nil
                store.original = nil
                store.issue = ""
            }.buttonStyle(Press(bordered:false))
            Button("Save") { save(row) }.buttonStyle(Press(active:true)).disabled(!row.valid).opacity(row.valid ? 1 : 0.44)
        }
    }


    @ViewBuilder var frequency: some View {
        title("Pain days")
        small(period)
        Rule()
        small("Larger, darker washes mean more pain days.")
        HeatKey()
        summaryList(heat:true)
    }
    @ViewBuilder var regions: some View {
        title("Regions")
        small(period)
        Rule()
        small("Average scores include recorded zeros. Choose a region for its trend.")
        summaryList(heat:false)
    }
    @ViewBuilder func summaryList(heat: Bool) -> some View {
        if monthly.isEmpty {
            Spacer()
            Text("No entries in this period").font(scriptFont(21))
            small("Add a score in Journal or slide to another day.")
            Spacer()
        } else {
            ScrollView {
                VStack(spacing:2) {
                    ForEach(monthly) { summary in
                        Button { pick(summary.region) } label: {
                            HStack {
                                VStack(alignment:.leading) {
                                    Text(summary.region.title).font(type(17,true))
                                    Text(summary.region.face).font(scriptFont(14)).foregroundStyle(umber)
                                }
                                Spacer()
                                if heat {
                                    Text("\(summary.count) \(summary.count == 1 ? "day" : "days")").foregroundStyle(rust)
                                } else { Text("\(summary.average) / 10").foregroundStyle(teal) }
                            }.padding(.trailing,9).padding(.vertical,5).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Rectangle().fill(ochre.opacity(0.5)).frame(height:0.6)
                    }
                }
            }
        }
    }
    @ViewBuilder func details(_ region: Region) -> some View {
        let stats = monthly.first { $0.id == region.id } ?? Summary(region:region,entries:[],end:day)
        HStack {
            Button("All regions") { selected = nil }.buttonStyle(Press())
            Spacer()
            Text(region.face).font(scriptFont(17))
        }
        title(region.title)
        small(period)
        Rule()
        HStack {
            Text("Average score")
            Spacer()
            Text("\(stats.average) / 10").font(type(18,true)).foregroundStyle(rust)
        }
        HStack {
            Text("Trend")
            Spacer()
            Text(stats.trend).font(type(17,true)).foregroundStyle(teal)
        }
        small("Last 15 days compared with the first 15. Only logged scores count.")
        Rule()
        if stats.entries.isEmpty { small("No scores here during these 30 days.") }
        ScrollView {
            VStack(spacing:1) {
                ForEach(stats.entries) { row in recordRow(row,dated:true) }
            }
        }
    }
    @ViewBuilder var exportPage: some View {
        title("Save a summary")
        small(period)
        Rule()
        if monthly.isEmpty {
            Text("No entries in this period").font(scriptFont(20))
            small("Use the slider to find a logged day.")
        } else {
            Text("Your 30-day record").font(scriptFont(21)).fixedSize(horizontal:false,vertical:true)
            small("Both figures with pain days, mean scores and trends by region.")
            Button { export(image:true) } label: {
                Text("Save picture · PNG").frame(maxWidth:.infinity)
            }.buttonStyle(Press(active:true))
            small("The text includes the region summary and each daily score and description.")
            Button { export(image:false) } label: {
                Text("Save text · TXT").frame(maxWidth:.infinity)
            }.buttonStyle(Press())
            if !exported.isEmpty { small(exported) }
            Spacer(minLength:0)
            small("Choose where to save. Nothing is sent.")
        }
    }
    func export(image: Bool) {
        guard !preview && !exporting else { return }
        exporting = true
        exported = ""
        let n = day
        Task { @MainActor in
            defer { exporting = false }
            do {
                let data: Data
                if image { data = try ReportPicture.png(book,ending:n) }
                else { data = Data(Summary.report(book,ending:n).utf8) }
                try await DM.saveFile(name:"Pain Atlas " + Days.label(n) + (image ? ".png" : ".txt"),data:data)
                exported = "Summary saved."
            } catch DMError.cancelled { exported = "" }
              catch DMError.permissionDenied { exported = "Allow file saving to export." }
              catch { exported = "Couldn’t save. Try another destination." }
        }
    }
}

struct ReportPicture: View {
    let stats: [Summary]
    let end: Int
    @MainActor static func png(_ book: Journal,ending day: Int) throws -> Data {
        let content = ReportPicture(stats:Summary.list(book.month(day),end:day),end:day)
        let renderer = ImageRenderer(content:content)
        renderer.scale = 2
        guard let cg = renderer.cgImage, let png = NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:]) else { throw AtlasError.invalid }
        return png
    }
    var body: some View {
        VStack(spacing:10) {
            Text("Pain Atlas").font(scriptFont(36)).foregroundStyle(teal)
            Text(Days.label(end-29)+" – "+Days.label(end)).font(type(20))
            Rule()
            HStack(spacing:58) {
                ForEach([false,true],id:\.self) { face in
                    VStack {
                        Figure(rear:face,marks:stats.map { Mark(region:$0.region,value:$0.count) },heat:true).frame(width:208,height:412)
                        Text(face ? "Back" : "Front").font(scriptFont(19))
                    }
                }
            }
            HeatKey().frame(width:320)
            Text("Larger washes show more days with pain. Averages include recorded zeros.")
            Text("Trend compares the last 15 days with the first 15, excluding unlogged days.")
            Rule()
            HStack {
                Text("Region").frame(width:175,alignment:.leading)
                Text("Side").frame(width:68)
                Text("Pain days").frame(width:86)
                Text("Mean / 10").frame(width:96)
                Text("Trend").frame(width:165)
            }.font(type(17,true)).foregroundStyle(teal)
            ForEach(stats) { stat in
                HStack {
                    Text(stat.region.title).frame(width:175,alignment:.leading)
                    Text(stat.region.face).frame(width:68)
                    Text("\(stat.count)").frame(width:86)
                    Text(stat.average).frame(width:96)
                    Text(stat.trend).frame(width:165)
                }
            }
        }.font(type(16)).foregroundStyle(ink).padding(28).frame(width:700).fixedSize(horizontal:false,vertical:true).background(Vellum())
    }
}
