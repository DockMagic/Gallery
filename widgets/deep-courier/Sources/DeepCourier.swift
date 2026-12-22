import DockMagicKit
import SwiftUI
import Combine

struct DeepCourier: DockWidget {
    let id = "deep-courier"
    let name = "Deep Courier"
    let symbol = "shippingbox.fill"
    var popupSizing: PopupSizing {
        let s = CGSize(width:680,height:488)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Piloting","Chart","Upgrades","Dark water","Delivered","Out of air"] }

    func tile(_ c:TileContext) -> some View { Porthole(c:c) }
    func popup(_ c:PopupContext) -> some View { Cabin(c:c) }
}

final class Logbook:ObservableObject {
    static let shared = Logbook()
    enum Phase { case loading, ready, failed }
    @Published var phase = Phase.loading
    @Published var delivered = 0
    @Published var unsaved = false
    private(set) var current = Voyage()
    private var writing = false
    private var pending:Voyage?
    private let key = "voyage-1"

    @MainActor func load() async {
        guard phase == .loading else { return }
        do {
            let raw = try await DM.storageGet(key)
            guard phase == .loading else { return }
            current = try Voyage.read(raw)
            delivered = current.count
            phase = .ready
        } catch {
            if phase == .loading { phase = .failed }
        }
    }
    @MainActor func save(_ v:Voyage) {
        guard phase == .ready else { return }
        current = v
        if delivered != v.count { delivered = v.count }
        pending = v
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while let next = pending {
                pending = nil
                do {
                    try await DM.storageSet(key,try next.encode())
                    if unsaved { unsaved = false }
                } catch { unsaved = true }
            }
            writing = false
        }
    }
}

func sampleDiveForTile(_ c:TileContext) -> Int {
    if c.previewState == .empty { return 0 }
    if c.previewExample == "Delivered" { return 10 }
    if c.previewExample == "Dark water" { return 6 }
    return 3
}

struct Porthole:View {
    let c:TileContext
    @ObservedObject var book = Logbook.shared
    var body:some View {
        let phase:Logbook.Phase = c.isPreview ? (c.previewState == .failed ? .failed:c.previewState == .loading ? .loading:.ready):book.phase
        let count = c.isPreview ? sampleDiveForTile(c):book.delivered
        let d = min(c.size.width,c.size.height)*0.94
        let big = d>=29
        let tint = c.isPopupOpen ? mint:c.isPressed ? rust:c.isHovered ? gold:redInk
        ZStack {
            Canvas { ctx,size in
                let a = Press(g:ctx).at(V(size.width/2,size.height/2),d/100)
                a.dot(0,0,49,night)
                a.dot(0,0,46,tint)
                a.bow(V(-34,-23),V(0,-61),V(34,-23),paper,3)
                a.dot(0,0,big ? 36:38,night)
                a.dot(0,0,big ? 32:36,c.isPopupOpen ? sea:navy,big ? 1.6:0,gold)
                for i in 0..<8 {
                    let p = polar(Double(i)*tau/8+tau/16,41)
                    a.dot(p.x,p.y,3,night)
                    a.dot(p.x-0.65,p.y-1,1.4,paper)
                }
                if phase == .ready && big { a.at(V(0,-17.8),1.04).envelope() }
                if phase == .loading { a.at(.zero,1.82,-0.16).envelope() }
            }
            if phase == .ready {
                Text(String(count))
                    .font(.system(size:max(11,d*(big ? (count==10 ? 0.33:0.394):(count==10 ? 0.43:0.54))),weight:.black,design:.rounded))
                    .foregroundStyle(paper).fixedSize().offset(y:big ? d*0.103:0)
            } else if phase == .failed {
                Image(systemName:"exclamationmark.triangle.fill").font(.system(size:max(11,d*0.38))).foregroundStyle(gold)
            }
        }
        .frame(width:c.size.width,height:c.size.height)
        .scaleEffect(c.isPressed ? 0.89:c.isHovered ? 1.035:1)
        .tileValue(phase == .ready ? "\(count) parcels delivered":phase == .loading ? "Opening logbook":"Logbook unavailable")
        .task { if !c.isPreview { await book.load() } }
    }
}

func sampleDive(_ c:PopupContext) -> Dive {
    var v = Voyage()
    if c.previewState != .empty {
        v.area = c.previewExample == "Dark water" ? 6:c.previewExample == "Delivered" ? 9:3
        v.collected = 0b111110011
        v.restartArea()
        v.air = 32
        if c.previewExample == "Delivered" {
            v.pos = v.cove.end-V(45,0)
            v.delivered = true
        }
        if c.previewExample == "Out of air" { v.air = 0 }
    }
    if c.previewExample == "Piloting" {
        var dive = Dive(state:v,steering:V(1,1),running:true)
        dive.advance(0.4)
        return dive
    }
    return Dive(state:v)
}

struct Cabin:View {
    let c:PopupContext
    @ObservedObject var book = Logbook.shared
    var body:some View {
        let phase:Logbook.Phase = c.isPreview ? (c.previewState == .failed ? .failed:c.previewState == .loading ? .loading:.ready):book.phase
        ZStack {
            night
            if phase == .ready {
                Helm(c:c,book:book)
            } else {
                Seabed(level:0).frame(width:648,height:320).opacity(0.58)
                    .clipShape(RoundedRectangle(cornerRadius:15))
                VStack(spacing:12) {
                    Canvas { g,s in Press(g:g).at(V(s.width/2,38),1.25).sub(0,true) }.frame(width:100,height:72)
                    Text("Deep Courier").font(.system(size:26,weight:.bold,design:.serif))
                    Text(phase == .loading ? "Opening your logbook…":"Couldn’t open your logbook.")
                    if phase == .failed {
                        Button("Try again") {
                            book.phase = .loading
                            Task { await book.load() }
                        }.buttonStyle(Brass())
                    }
                }.padding(24).background(night,in:RoundedRectangle(cornerRadius:18))
            }
        }
        .foregroundStyle(paper)
        .frame(width:680,height:488)
        .task { if !c.isPreview { await book.load() } }
    }
}

struct Brass:ButtonStyle {
    var filled = true
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.bold,design:.rounded))
            .padding(.horizontal,13).frame(height:32)
            .foregroundStyle(filled ? night:paper)
            .background(filled ? gold:navy,in:Capsule())
            .overlay(Capsule().strokeBorder(filled ? gold:teal,lineWidth:1))
            .opacity(configuration.isPressed ? 0.62:1)
    }
}

enum Sheet { case helm, chart, gear, reset }
struct Helm:View {
    let c:PopupContext
    @ObservedObject var book:Logbook
    @State private var dive:Dive
    @State private var sheet:Sheet
    @State private var held:Set<KeyEquivalent> = []
    @State private var last:Double?
    @State private var checkpoint = 0.0
    @State private var still = 0.0
    @FocusState private var focused:Bool
    @Environment(\.accessibilityReduceMotion) private var reduce

    init(c:PopupContext,book:Logbook) {
        self.c = c
        self.book = book
        _dive = State(initialValue:c.isPreview ? sampleDive(c):Dive(state:book.current))
        _sheet = State(initialValue:c.isPreview && c.previewExample == "Chart" ? .chart:c.isPreview && c.previewExample == "Upgrades" ? .gear:.helm)
    }
    var v:Voyage { dive.state }
    func save() {
        if !c.isPreview { book.save(v) }
        checkpoint = dive.time
    }
    func pause() {
        held.removeAll()
        dive.stop()
        still = 0
        last = nil
        save()
    }
    func show(_ page:Sheet) {
        pause()
        sheet = page
        focused = true
    }
    func replace(_ next:Voyage) {
        dive = Dive(state:next)
        show(.helm)
    }
    func drive(_ dt:Double) {
        let before = v.collected
        dive.advance(dt)
        if held.isEmpty { still += dt } else { still = 0 }
        if dive.finished || still>5 { pause() }
        else if before != v.collected || dive.time-checkpoint>2 { save() }
    }
    func frame(_ t:Double) {
        guard dive.running else { return }
        let dt = t-(last ?? (t-1/24))
        if dt > 0.44 { pause(); return }
        guard dt >= 0.022 else { return }
        last = t
        drive(dt)
    }
    func key(_ press:KeyPress) -> KeyPress.Result {
        guard !press.modifiers.contains(.command) else { return .ignored }
        let key = press.key
        if key == .space && press.phase == .down {
            if sheet != .helm { show(.helm) }
            else if dive.running { pause() }
            return .handled
        }
        guard sheet == .helm, !dive.finished,
              [KeyEquivalent.leftArrow,.rightArrow,.upArrow,.downArrow].contains(key) else { return .ignored }
        if press.phase == .up { held.remove(key) } else { held.insert(key) }
        func axis(_ plus:KeyEquivalent,_ minus:KeyEquivalent) -> Double {
            (held.contains(plus) ? 1:0)-(held.contains(minus) ? 1:0)
        }
        dive.steering = V(axis(.rightArrow,.leftArrow),axis(.downArrow,.upArrow))
        if press.phase != .up {
            if !dive.running { dive.running = true; last = nil }
            still = 0
            if reduce { drive(press.phase == .down ? 0.14:0.06) }
            else if press.phase == .down { drive(0.036) }
        } else if reduce && held.isEmpty { pause() }
        return .handled
    }

    var body:some View {
        VStack(spacing:0) {
            header.frame(height:60)
            ZStack {
                if sheet == .helm && v.count == 10 {
                    Homecoming()
                } else if sheet == .helm {
                    Seabed(level:v.area).equatable()
                    DMAnimation(c,fps:dive.running ? 24:9) { seconds in
                        Canvas { g,_ in Press(g:g).action(dive,seconds) }
                            .onChange(of:seconds) { _,t in frame(t) }
                    }
                } else if sheet == .chart {
                    Chart(v:v)
                } else if sheet == .gear {
                    shop
                } else {
                    VStack(spacing:16) {
                        Text("Start another voyage?").font(.system(size:23,weight:.bold,design:.serif))
                        Text("This replaces your ten deliveries, pearls and upgrades.")
                        HStack {
                            Button("Keep logbook") { show(.helm) }.buttonStyle(Brass(filled:false))
                            Button("Start fresh") { replace(Voyage()) }.buttonStyle(Brass())
                        }
                    }
                }
            }
            .frame(width:648,height:320)
            .background(navy)
            .clipShape(RoundedRectangle(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(mint.opacity(0.45),lineWidth:1.25))
            footer.frame(height:108)
        }
        .frame(width:648)
        .focusable().focusEffectDisabled().focused($focused)
        .onKeyPress(phases:[.down,.repeat,.up],action:key)
        .onAppear { focused = true }
        .onDisappear { if !c.isPreview { pause() } }
        .onChange(of:c.isKey) { _,active in if active { focused = true } else { pause() } }
        .onChange(of:reduce) { _,_ in pause() }
        .onChange(of:focused) { _,f in if !f && dive.running { pause() } }
    }
    var header:some View {
        HStack(spacing:10) {
            Canvas { g,_ in
                let a = Press(g:g)
                for i in 0...2 {
                    let y = Double(i)*4+12
                    a.line([V(3*Double(i)+1,y),V(15,y)],gold,1.8)
                }
                a.at(V(25,15),1.22,-0.19).envelope()
            }.frame(width:42,height:32)
            Text("Deep Courier").font(.system(size:25,weight:.bold,design:.serif))
            Spacer()
            if book.unsaved && !c.isPreview {
                Button("Retry save") { save(); focused = true }.buttonStyle(Brass())
            }
            HStack(spacing:4) {
                Canvas { g,_ in Press(g:g).at(V(12,12)).pearl(0,glow:11) }.frame(width:24,height:24)
                Text(String(v.wallet)).font(.system(size:17,weight:.bold,design:.rounded))
            }.padding(.trailing,6).accessibilityLabel("\(v.wallet) pearls")
            Button { show(sheet == .chart ? .helm:.chart) } label: {
                Label(sheet == .chart ? "Back":"Map",systemImage:sheet == .chart ? "arrow.left":"map")
            }.buttonStyle(Brass(filled:sheet == .chart))
            Button { show(sheet == .gear ? .helm:.gear) } label: {
                Label(sheet == .gear ? "Back":"Upgrades",systemImage:sheet == .gear ? "arrow.left":"wrench.and.screwdriver")
            }.buttonStyle(Brass(filled:sheet == .gear))
        }
    }
    var footer:some View {
        HStack(spacing:12) {
            VStack(alignment:.leading,spacing:4) {
                Text(v.delivered ? (v.count==10 ? "ALL TEN DELIVERED":"DELIVERED    +2 PEARLS") : String(format:"AREA %02d  /  10",v.area+1)+(v.cove.dark ? "     •     LAMP ON":""))
                    .font(.system(size:11,weight:.bold)).tracking(1.6).foregroundStyle(redInk)
                Text(v.delivered ? "\(v.cove.friend)’s reply":v.cove.name)
                    .font(.system(size:23,weight:.bold,design:.serif))
                Text(v.delivered ? "“\(v.cove.thanks)”":"Bring \(v.cove.parcel) to \(v.cove.friend).")
                    .font(.system(size:14,weight:.medium)).foregroundStyle(foam)
            }
            Spacer()
            if sheet != .helm {
                if sheet != .reset {
                    Text("Dive paused").foregroundStyle(mint)
                    Button("Return to sub") { show(.helm) }.buttonStyle(Brass())
                }
            } else if v.delivered {
                Button(v.count == 10 ? "New voyage":"Next area  →") {
                    if v.count == 10 { show(.reset) }
                    else { var next = v; next.next(); replace(next) }
                }.buttonStyle(Brass()).keyboardShortcut(.defaultAction)
            } else if v.air <= 0 {
                Text("Out of air").foregroundStyle(redInk)
                Button("Retry area") { var next = v; next.restartArea(); replace(next) }
                    .buttonStyle(Brass()).keyboardShortcut(.defaultAction)
            } else {
                instruments.frame(width:260)
            }
        }.padding(.horizontal,5)
    }
    var instruments:some View {
        VStack(spacing:12) {
            HStack(spacing:8) {
                Text("Air")
                HStack(spacing:3) {
                    ForEach(0..<14,id:\.self) { i in
                        RoundedRectangle(cornerRadius:2)
                            .fill(v.air/v.capacity*14>Double(i) ? (v.air<10 ? redInk:mint):sea)
                            .frame(height:12)
                    }
                }
                Text("\(Int(ceil(v.air))) s").monospacedDigit().frame(width:37,alignment:.trailing)
            }.font(.system(size:14,weight:.bold,design:.rounded))
            HStack(spacing:8) {
                if dive.immunity>0 {
                    Text("Stung! −6 seconds").foregroundStyle(redInk)
                } else if dive.sparkle>0 {
                    Text("Pearl collected!").foregroundStyle(gold)
                } else {
                    ForEach(["←","↑","↓","→"],id:\.self) { a in
                        Text(a).font(.system(size:16,weight:.bold)).frame(width:23,height:23)
                            .background(sea,in:RoundedRectangle(cornerRadius:5))
                    }
                    Text("to steer").foregroundStyle(foam)
                }
                Spacer(minLength:0)
                if dive.running {
                    Button { pause(); focused = true } label: {
                        Image(systemName:"pause.fill")
                    }.buttonStyle(Brass(filled:false)).accessibilityLabel("Pause").help("Pause (Space)")
                }
            }.font(.system(size:13,weight:.semibold)).frame(height:32)
        }
    }
    var shop:some View {
        VStack(spacing:12) {
            HStack {
                Text("Pearl workshop").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                Text("Find pearls or earn two per delivery.").foregroundStyle(foam)
            }.padding(.bottom,6)
            ForEach(Gear.allCases,id:\.rawValue) { part in
                let price = v.cost(part)
                HStack(spacing:14) {
                    Image(systemName:part.icon).font(.system(size:23)).frame(width:32).foregroundStyle(mint)
                    VStack(alignment:.leading,spacing:3) {
                        Text(part.title).font(.system(size:16,weight:.bold))
                        Text(part.effect).foregroundStyle(foam)
                    }
                    Spacer()
                    Text("Level \(v.paid[part.rawValue]) / 2").foregroundStyle(mint)
                    Button(price==0 ? "Max level":"\(price) pearls") {
                        dive.state.buy(part)
                        save()
                        focused = true
                    }.buttonStyle(Brass(filled:price>0 && v.wallet>=price))
                        .disabled(price==0 || v.wallet<price).frame(width:95)
                }.padding(.horizontal,14).frame(height:63)
                    .background(night,in:RoundedRectangle(cornerRadius:10))
            }
        }.font(.system(size:13)).padding(.horizontal,26)
    }
}
