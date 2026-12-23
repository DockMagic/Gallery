import DockMagicKit
import SwiftUI

struct BreakerMap: DockWidget {
    let id = "breaker-map"
    let name = "Breaker Map"
    let symbol = "switch.2"
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var previewExamples: [String] { ["Large panel"] }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 532, height: 572)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { MapTile(c:c) }
    func popup(_ c: PopupContext) -> some View { MapPopup(c:c) }
}

let amber = Color(red:1,green:0.68,blue:0.13)
struct MapTile: View {
    let c: TileContext
    @ObservedObject var store = MapStore.shared
    var body: some View {
        let p = c.isPreview ? (c.previewState == .empty ? Panel() : Panel.sample(c.previewExample == "Large panel" || c.tier != .full)) : store.panel
        let failed = c.isPreview ? c.previewState == .failed : store.failed || store.unsaved
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        let index = failed || loading ? nil : p.selection
        let full = c.tier == .full
        let wide = full && c.edge == .bottom
        let tiny = c.tier == .glyph
        let title = failed ? "Check" : loading ? "Loading" : "Breaker"
        let number = index.map { String($0+1) }
        let height = c.size.height
        let count = tiny ? 2 : full ? 5 : 3
        let narrow = (number?.count ?? 0) >= 2 && c.edge != .bottom
        let aw: CGFloat = wide ? height*((number?.count ?? 0) >= 2 && height < 65 ? 0.78 : 1.13) : full ? height*1.1 : tiny ? (narrow ? 6 : 13) : (narrow ? 13 : 22)
        let ah: CGFloat = wide ? height*0.86 : full ? height*0.4 : tiny ? 14 : 20
        let slots = narrow && !full ? 1 : count
        let art = MiniPanel(slot:index.map { ($0 % p.columns) * slots / p.columns },count:slots)
            .frame(width:aw,height:ah)
        let value = Text(number ?? "Map").font(.system(size:number == nil ? 13 : min(36,height*0.32),weight:.bold,design:.rounded))
        Group {
            if wide, let i = index {
                let item = p[i]
                HStack(spacing:height*0.11) {
                    art
                    VStack(alignment:.leading,spacing:0) {
                        HStack(spacing:2) {
                            Text("Breaker").font(.system(size:max(10,height*0.18),weight:.semibold))
                            Text("\(i+1)").font(.system(size:height*0.36,weight:.bold,design:.rounded))
                            Image(systemName:item.tested == nil ? "questionmark.circle.fill" : "checkmark.circle.fill")
                                .font(.system(size:max(11,height*0.19))).foregroundStyle(amber)
                        }
                        Text(item.feeds.isEmpty ? "Unlabelled" : item.feeds)
                            .font(.system(size:max(11,height*0.21),weight:.medium)).lineLimit(2)
                            .fixedSize(horizontal:false,vertical:true)
                    }
                }
            } else if full {
                (wide ? AnyLayout(HStackLayout(spacing:6)) : AnyLayout(VStackLayout(spacing:1))) {
                    art
                    VStack(spacing:0) {
                        Text(title).font(.system(size: min(15,height*0.17),weight:.medium))
                        if !loading && !failed { value }
                    }
                }
            } else {
                HStack(spacing:tiny ? 1 : 2) {
                    art
                    if failed || loading { Image(systemName:failed ? "exclamationmark.triangle" : "hourglass").font(.system(size:11)) }
                    else if let number {
                        Text(number).font(.system(size:tiny ? 10.5 : narrow ? 13 : 16,weight:.bold,design:.rounded))
                    } else if !tiny && c.size.width >= 46 { Text("Map").font(.system(size:11,weight:.bold)) }
                }
            }
        }.foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.86)
        .tileValue(title + " " + (number ?? "Map"))
    }
}

struct MapPopup: View {
    let c: PopupContext
    @ObservedObject var store = MapStore.shared
    @State var query = ""
    @State var replay: Int?
    @State var glow = false
    @State var motion: Task<Void,Never>?
    @State var pageOverride: Int?
    @State var copyStatus = "Copy list"

    @Environment(\.accessibilityReduceMotion) var reduce
    var p: Panel { c.isPreview ? (c.previewState == .empty ? Panel() : Panel.sample(c.previewExample == "Large panel")) : store.panel }
    func change(_ update:(inout Panel)->Void) {
        var next = store.panel
        update(&next)
        store.commit(next)
        copyStatus = "Copy list"
    }
    func select(_ i:Int) {
        guard p.indices.contains(i) else { return }
        pageOverride = nil
        motion?.cancel()
        change { $0.last = $0.key(i) }
        store.snap()
        replay = nil
        glow = false
        guard !reduce else { return }
        motion = Task { @MainActor in
            do {
                try await Task.sleep(for:.milliseconds(25))
                replay = i
                glow = true
                try await Task.sleep(for:.milliseconds(170))
                replay = nil
                try await Task.sleep(for:.milliseconds(110))
                glow = false
            } catch { return }
        }
    }
    func field(_ i:Int,_ key:WritableKeyPath<Circuit,String>) -> Binding<String> {
        let address = p.key(i)
        return Binding(get:{ p.entries[address]?[keyPath:key] ?? "" },set:{ text in
            guard store.panel.indices.contains(i),store.panel.key(i) == address else { return }
            query = ""
            change {
                $0[i][keyPath:key] = text
                $0[i].tested = nil
            }
        })
    }
    var body: some View {
        let failed = c.isPreview ? c.previewState == .failed : store.failed
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        VStack(spacing:9) {
            HStack {
                Image(systemName:"bolt.fill").foregroundStyle(amber)
                Text("Breaker Map").font(.system(size:19,weight:.bold))
                Spacer()
                if !loading && !failed {
                    Button {
                        let list = p.list
                        Task {
                            do { try await DM.copy(list); copyStatus = "Copied" }
                            catch { copyStatus = "Retry copy" }
                        }
                    } label: { Label(copyStatus,systemImage:"doc.on.doc") }.disabled(p.entries.isEmpty)
                }
            }
            if failed || loading {
                Spacer()
                Image(systemName:failed ? "exclamationmark.triangle" : "hourglass")
                Text(failed ? "Couldn’t read the map. Saved data is untouched." : "Opening your map…")
                if failed { Button("Try again"){ Task { await store.load() } } }
                Spacer()
            } else { content }
            HStack {
                Image(systemName:"exclamationmark.triangle.fill")
                Text(Panel.warning).font(.system(size:13,weight:.semibold))
                Spacer()
            }.foregroundStyle(amber).padding(10).background(amber.opacity(0.1),in:RoundedRectangle(cornerRadius:8))
        }.padding(16).frame(width:532,height:572).background(Color(white:0.125))
        .foregroundStyle(.white).preferredColorScheme(.dark)
    }
    @ViewBuilder var content: some View {
        let hits = p.matches(query)
        let searching = !query.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
        HStack {
            Image(systemName:"magnifyingglass")
            TextField("Find a room or device",text:$query).textFieldStyle(.plain)
                .onChange(of:query) { old,q in
                    if let i = p.matches(q).first, i != p.selection || old.isEmpty { select(i) }
                }
                .onSubmit { advance(hits) }
            if searching {
                Text(hits.isEmpty ? "No matches" : "\(hits.count) found").font(.caption)
                if hits.count > 1 { Button("Next"){advance(hits)} }
            }
            if !query.isEmpty { Button { query = "" } label:{Image(systemName:"xmark.circle.fill")}.buttonStyle(.plain).help("Clear search") }
        }.padding(9).background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:8))
        HStack {
            Stepper("Rows  \(p.rows)",value:Binding(get:{p.rows},set:{ r in pageOverride = nil; change{$0.resize(r,$0.columns)} }),in:1...12).fixedSize()
            Spacer()
            Stepper("Switches per row  \(p.columns)",value:Binding(get:{p.columns},set:{ n in pageOverride = nil; change{$0.resize($0.rows,n)} }),in:1...24).fixedSize()
        }.monospacedDigit()
        board(hits, searching)
        if store.unsaved && !c.isPreview {
            HStack { Text("Unsaved. Shorten long labels or retry."); Button("Retry"){store.commit(p)} }
        } else if p.hidden > 0 {
            Text("\(p.hidden) hidden and excluded from copy. Expand to restore.").font(.caption)
        }
        if searching && !hits.contains(p.selection ?? -1) {
            Spacer()
            Text(hits.isEmpty ? "Try another room, device or rating." : "Choose a highlighted breaker.").font(.headline)
            Spacer()
        } else if let i = p.selection { editor(i) }
        else {
            Spacer()
            Text(p.entries.isEmpty ? "Set the size, then click a switch to label it." : "Click a switch to see what it feeds.").font(.headline)
            Text("Numbering runs left to right, starting at the top.").foregroundStyle(.secondary)
            Spacer()
        }
    }
    func advance(_ hits:[Int]) {
        guard let first = hits.first else { return }
        if let j = hits.firstIndex(of:p.selection ?? -1),j+1 < hits.count { select(hits[j+1]) }
        else { select(first) }
    }
    func rangeTitle(_ name:String,_ range:Range<Int>) -> String {
        range.count == 1 ? "\(name) \(range.upperBound)" : "\(name)s \(range.lowerBound+1)–\(range.upperBound)"
    }
    func board(_ hits:[Int],_ searching:Bool) -> some View {
        let map = p
        let page = min(pageOverride ?? map.page(for:map.selection ?? 0),map.pages-1)
        let bounds = map.window(page)
        let rows = bounds.rows
        let cols = bounds.columns
        let selected = map.selection.flatMap { !searching || hits.contains($0) ? $0 : nil }
        return VStack(spacing:6) {
            HStack {
                Text(rangeTitle("Row",rows) + "   ·   " + rangeTitle("Position",cols))
                    .font(.system(size:12,weight:.medium)).monospacedDigit()
                Spacer()
                if map.pages > 1 {
                    Button { pageOverride = page-1 } label:{ Image(systemName:"chevron.left") }.disabled(page == 0).help("Previous panel page")
                    Text("\(page+1) of \(map.pages)").font(.caption)
                    Button { pageOverride = page+1 } label:{ Image(systemName:"chevron.right") }.disabled(page+1 == map.pages).help("Next panel page")
                }
            }.frame(height:22)
            VStack(spacing:7) {
                ForEach(rows,id:\.self) { row in
                    let indices = (row*map.columns+cols.lowerBound)..<(row*map.columns+cols.upperBound)
                    let current = selected.flatMap { indices.contains($0) ? $0 : nil }
                    let label = current ?? indices.first(where:{map[$0].filled})
                    HStack(spacing:1) {
                        if row == 0 && cols.lowerBound == 0 {
                            Module(number:nil).help("Main switch illustration")
                        } else {
                            Text("Row\n\(row+1)").font(.system(size:13,weight:.bold)).multilineTextAlignment(.center)
                                .frame(width:58,height:81).background(Color(white:0.29))
                        }
                        ForEach(indices,id:\.self) { i in
                            let item = map[i]
                            Button { query = ""; select(i) } label: {
                                Module(number:i+1,item:item,lit:current == i,down:replay == i,match:hits.contains(i))
                            }.buttonStyle(.plain).help("Breaker \(i+1)  \(item.rating)  \(item.feeds)  \(item.status)")
                        }
                        if cols.count < 8 {
                            Rectangle().fill(Color(white:0.56)).frame(width:CGFloat(8-cols.count)*52-1,height:81)
                        }
                    }.padding(2).background(Color(white:0.15))
                    .padding(.bottom,-5)
                    strip(map,row,label,current != nil)
                }
            }.padding(.top,16).padding(.bottom,12).frame(maxWidth:.infinity)
            .background(Enclosure())
        }
    }

    func strip(_ map:Panel,_ row:Int,_ label:Int?,_ active:Bool) -> some View {
        let bright = active && glow && !reduce
        return HStack(spacing:12) {
            Text("ROW \(row+1)").font(.system(size:11,weight:.bold))
            if let i = label {
                Text("#\(i+1)   \(map[i].feeds.isEmpty ? "Unlabelled" : map[i].feeds)")
                    .font(.system(size:14,weight:.semibold,design:.rounded)).lineLimit(1)
            } else { Text("Unlabelled").font(.system(size:13)) }
            Spacer()
        }.foregroundStyle(.black).padding(.horizontal,9).frame(width:474,height:23)
        .background(bright ? Color(red:1,green:0.78,blue:0.27) : active ? Color(red:1,green:0.91,blue:0.66) : Color(red:0.98,green:0.97,blue:0.91))
        .shadow(color:bright ? amber : .black.opacity(0.32),radius:bright ? 9 : 1,y:1)
        .animation(reduce ? nil : .easeInOut(duration:bright ? 0.15 : 0.28),value:bright)
    }
    func editor(_ i:Int) -> some View {
        VStack(spacing:8) {
            HStack {
                Text("Breaker \(i+1)").font(.headline)
                Text("Row \(i/p.columns+1) · Position \(i%p.columns+1)").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Toggle(p[i].tested == nil ? "Guess · Mark verified after testing" : p[i].status,
                       isOn:Binding(get:{p[i].tested != nil},set:{ yes in change{$0[i].tested = yes ? Date() : nil} }))
                    .toggleStyle(.checkbox).disabled(!p[i].filled)
            }
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text("Printed rating").font(.caption).foregroundStyle(.secondary)
                    TextField("Rating",text:field(i,\.rating)).padding(7).frame(height:36).background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:6))
                }.frame(width:118)
                VStack(alignment:.leading,spacing:3) {
                    Text("Rooms and devices").font(.caption).foregroundStyle(.secondary)
                TextField("Everything it feeds",text:field(i,\.feeds),axis:.vertical).lineLimit(2...2).padding(7).frame(height:36).background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:6))
                }
            }.textFieldStyle(.plain)
        }.id(i).frame(maxHeight:.infinity,alignment:.bottom)
    }
}
