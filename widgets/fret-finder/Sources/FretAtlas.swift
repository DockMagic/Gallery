import DockMagicKit
import SwiftUI

let pearl = Color(red:1,green:0.95,blue:0.84)
let gold = Color(red:1,green:0.74,blue:0.39)
let jade = Color(red:0.46,green:0.88,blue:0.79)
let coral = Color(red:1,green:0.52,blue:0.42)
let ink = Color(red:0.105,green:0.075,blue:0.072)
let rose = LinearGradient(colors:[Color(red:0.38,green:0.19,blue:0.13),Color(red:0.20,green:0.09,blue:0.07),Color(red:0.32,green:0.15,blue:0.1)],startPoint:.topLeading,endPoint:.bottomTrailing)

struct FretAtlas: DockWidget {
    let id = "fret-atlas"
    let name = "Fret Atlas"
    let symbol = "guitars"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:680,height:464)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Name","Reference","Accuracy","Speed","Answer"] }
    func tile(_ c: TileContext) -> some View {
        AtlasTile(c:c,store:c.isPreview ? AtlasStore(preview:true,face:c.previewState) : .shared)
    }
    func popup(_ c: PopupContext) -> some View {
        Practice(store:c.isPreview ? AtlasStore(preview:true,face:c.previewState) : .shared, example:c.previewExample ?? "",preview:c.isPreview)
    }
}
struct AtlasTile: View {
    let c: TileContext
    @ObservedObject var store: AtlasStore
    var body: some View {
        let h = c.size.height
        let w = c.size.width
        let ready = store.state.isEmpty
        let value = ready ? "\(store.book.mastery)%" : (w < 52 ? (store.state == "Loading" ? "Wait" : "Error") : store.state)
        let label = h >= 50 && w >= 58
        let shape = RoundedRectangle(cornerRadius:h*0.18)
        VStack(spacing:0) {
            VStack(spacing:0) {
                if label {
                    Text("Mastery").font(.system(size:min(15,max(10,h*0.18)),weight:.semibold))
                        .foregroundStyle(gold)
                }
                Text(value).font(.system(size:min(h*(label ? 0.38 : 0.52),w*0.39),weight:.bold,design:.rounded))
                    .minimumScaleFactor(0.45).lineLimit(1).foregroundStyle(pearl)
            }.padding(.horizontal,w < 40 ? 2 : 4).frame(maxWidth:.infinity,maxHeight:.infinity)
            NeckSlice().frame(height:h*0.32)
                .overlay(alignment:.top) { Rectangle().fill(.black.opacity(0.6)).frame(height:1) }
        }.background(rose).background(ink)
        .overlay(c.isPressed ? Color.black.opacity(0.35) : Color.clear)
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? gold : pearl.opacity(c.isHovered ? 0.9 : 0.25),lineWidth:c.isPopupOpen ? 2 : 1))
        .brightness(c.isPressed ? -0.14 : c.isHovered ? 0.08 : 0)
        .tileValue(ready ? value+" mastery" : store.state)
    }
}

enum Mode: String, CaseIterable { case find = "Find", name = "Name", map = "Heat map", reference = "Reference" }
struct Practice: View {
    @ObservedObject var store: AtlasStore
    let preview: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var mode: Mode
    @State var target: Int
    @State var chosen: Int?
    @State var root = 9
    @State var pattern = Pattern.minor
    @State var speed: Bool
    @State var focus: Int?
    @State var start = Date()
    @State var vibration = 0.0
    @State var pulse = 1.0
    @State var motion: Task<Void,Never>?
    init(store:AtlasStore,example:String,preview:Bool) {
        self.store = store
        self.preview = preview
        _mode = State(initialValue:Mode(rawValue:example) ?? (["Accuracy","Speed"].contains(example) ? .map : .find))
        _target = State(initialValue:preview ? 40 : 0)
        _speed = State(initialValue:example == "Speed")
        _chosen = State(initialValue:example == "Answer" ? 42 : nil)
    }
    var instrument: Instrument { store.book.instrument }
    var pitch: Int { instrument.pitch(target) ?? 0 }
    var drill: Bool { mode == .find || mode == .name }
    var correct: Bool { chosen == (mode == .find ? target : pitch) }
    var location: String { "string \(target/12+1)  ·  fret \(target%12+1)" }
    func stop() {
        motion?.cancel()
        vibration = 0
        pulse = 1
    }
    func next() {
        stop()
        target = store.book.draw(except:chosen == nil ? -1 : target)
        chosen = nil
        focus = nil
        start = Date()
    }
    func animate(_ i:Int) {
        stop()
        focus = i
        guard !reduced else { return }
        motion = Task { @MainActor in
            for frame in 1...14 {
                guard !Task.isCancelled else { return }
                let t = Double(frame)/14
                vibration = 3*sin(t*8*Double.pi)*(1-t)
                pulse = 1+0.25*sin(t*Double.pi)
                try? await Task.sleep(for:.milliseconds(25))
            }
            if !Task.isCancelled { vibration = 0; pulse = 1 }
        }
    }
    func answer(_ i:Int) {
        guard chosen == nil else { return }
        chosen = i
        let hit = i == (mode == .find ? target : pitch)
        store.book.answer(target,hit:hit,time:responseTime(start,Date()))
        if !preview { store.save() }
        animate(mode == .find ? i : target)
    }
    func chip(_ title:String,_ selected:Bool, tint:Color = gold, action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Text(title).font(.system(size:13,weight:.semibold))
                .padding(.horizontal,11).frame(height:30)
                .foregroundStyle(selected ? ink : pearl)
                .background(selected ? tint : pearl.opacity(0.09),in:RoundedRectangle(cornerRadius:8))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    var body: some View {
        VStack(spacing:12) {
            HStack {
                Image(systemName:"guitars.fill").foregroundStyle(gold).font(.title2)
                Text("Fret Atlas").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                if store.state.isEmpty || store.state == "Unsaved" {
                    ForEach(Instrument.allCases,id:\.self) { item in
                        chip(item.rawValue,item == instrument) {
                            guard item != instrument else { return }
                            store.book.instrument = item
                            next()
                            if !preview { store.save() }
                        }
                    }
                }
            }
            if store.state == "Loading" || store.state == "Error" {
                Spacer()
                Image(systemName:store.state == "Error" ? "exclamationmark.triangle" : "music.note.list").font(.largeTitle).foregroundStyle(gold)
                Text(store.state == "Error" ? "Couldn’t read your practice history" : "Loading your fretboard").font(.title3)
                if store.state == "Error" {
                    Text("Your saved data is unchanged.")
                    chip("Try again",true) { store.load() }
                }
                Spacer()
            } else {
                HStack {
                    ForEach(Mode.allCases,id:\.self) { item in
                        chip(item.rawValue,item == mode) { if item != mode { mode = item; next() } }
                    }
                    Spacer()
                    if store.state == "Unsaved" { chip("Unsaved · Retry",true,tint:coral) { store.save() } }
                    else { Text("\(store.book.mastery)% mastery").bold().foregroundStyle(jade) }
                }
                header.frame(height:36)
                board.frame(height:208)
                footer.frame(height:38)
                Text(hint).font(.system(size:12)).foregroundStyle(pearl.opacity(0.78)).frame(maxWidth:.infinity,alignment:.leading)
            }
        }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity).foregroundStyle(pearl)
        .background(LinearGradient(colors:[Color(red:0.20,green:0.12,blue:0.10),ink],startPoint:.topLeading,endPoint:.bottomTrailing))
        .onAppear { if !preview { next() } }
        .onChange(of:store.state) { old,new in if old == "Loading" && new.isEmpty { next() } }
        .onDisappear { stop() }
        .onChange(of:reduced) { _,_ in stop() }
    }
    var hint: String {
        if mode == .reference { return "Gold marks the root. Select a position to see its note and fret." }
        if mode == .map { return "Full credit per spot takes 3+ tries, 100% accuracy and a mean time of 3 seconds or less." }
        if !store.book.records.keys.contains(where:{$0.hasPrefix(instrument.rawValue)}) { return "Your first answer starts your heat map. String 1 is at the top." }
        return "Frets 1–12   ·   Weak positions come up more often. Open Heat map to review your progress."
    }
    @ViewBuilder var header: some View {
        HStack {
            if mode == .reference {
                ForEach(Pattern.allCases,id:\.self) { p in chip(p.rawValue,p == pattern) { pattern = p; focus = nil } }
                Spacer()
                if let i = focus { Text("\(notes[instrument.pitch(i) ?? 0]) · String \(i/12+1) · Fret \(i%12+1)") }
                else { Text("Root  \(notes[root])").foregroundStyle(gold) }
            } else if mode == .map {
                chip("Accuracy",!speed) { speed = false }
                chip("Speed",speed) { speed = true }
                Spacer()
                if let i = focus {
                    let r = store.book.record(i)
                    Text("String \(i/12+1) · Fret \(i%12+1)   " + (r.attempts == 0 ? "Unplayed" : "\(r.hits)/\(r.attempts) correct  ·  \(String(format:"%.1f",r.mean)) s"))
                } else { Text("Select a spot for details") }
            } else if chosen != nil {
                Text(correct ? "Correct" : "Incorrect").foregroundStyle(correct ? jade : coral).bold()
                Text("  \(notes[pitch])  ·  \(location)").font(.system(size:16,weight:.medium))
                Spacer()
                chip("Next →",true) { next() }
            } else {
                Text(mode == .find ? "Find  \(notes[pitch])  on string \(target/12+1)" : "Name the marked note").font(.system(size:21,weight:.semibold))
                Spacer()
                Text(mode == .find ? "Click the fret" : location.capitalized).foregroundStyle(gold)
            }
        }
    }
    @ViewBuilder var footer: some View {
        if mode == .name || mode == .reference {
            HStack(spacing:6) {
                ForEach(notes.indices,id:\.self) { i in
                    let active = mode == .reference ? root == i : chosen != nil && (chosen == i || i == pitch)
                    chip(notes[i],active,tint:mode == .reference ? gold : i == pitch ? jade : coral) {
                        if mode == .reference { root = i; focus = nil } else { answer(i) }
                    }.disabled(mode == .name && chosen != nil).frame(maxWidth:.infinity)
                }
            }
        } else if mode == .map {
            HStack(spacing:12) {
                Text("–  Unplayed")
                Spacer()
                Text(speed ? "Over 6 s" : "Below 60%").foregroundStyle(coral)
                Text(speed ? "Over 3 to 6 s" : "60–89%").foregroundStyle(gold)
                Text(speed ? "Up to 3 s" : "90–100%").foregroundStyle(jade)
                Text(speed ? "Mean seconds" : "Percent correct").bold()
            }
        } else {
            HStack {
                Circle().fill(gold).frame(width:9,height:9)
                Text("String \(target/12+1)   ·   Open \(notes[instrument.tuning.indices.contains(target/12) ? instrument.tuning[target/12] : 0])")
                Spacer()
                Text("Standard tuning   ·   " + instrument.tuning.reversed().map { notes[$0] }.joined(separator:"  ")).foregroundStyle(gold)
            }
        }
    }
}
