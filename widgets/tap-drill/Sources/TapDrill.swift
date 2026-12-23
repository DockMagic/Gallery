import SwiftUI
import Combine
import DockMagicKit

struct Screw: Equatable {
    let size, pitch, drill, close, medium: String
    static let chart = [
        Screw(size:"M3", pitch:"0.5", drill:"2.5", close:"3.2", medium:"3.4"),
        Screw(size:"M4", pitch:"0.7", drill:"3.3", close:"4.3", medium:"4.5"),
        Screw(size:"M5", pitch:"0.8", drill:"4.2", close:"5.3", medium:"5.5"),
        Screw(size:"M6", pitch:"1", drill:"5.0", close:"6.4", medium:"6.6"),
        Screw(size:"M8", pitch:"1.25", drill:"6.8", close:"8.4", medium:"9"),
        Screw(size:"M10", pitch:"1.5", drill:"8.5", close:"10.5", medium:"11"),
        Screw(size:"M12", pitch:"1.75", drill:"10.2", close:"13", medium:"13.5")
    ]
    var stored: String { "v1/" + size }
    static func read(_ raw: String?, from rows: [Screw] = chart) -> Screw? {
        guard let raw, raw.utf8.count <= 32 else { return nil }
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return rows.first { key == $0.stored.uppercased() || key == $0.size || key == String($0.size.dropFirst()) }
    }
}

enum Face: Equatable {
    case loading, failed, invalid, empty, chosen(Screw), unsaved(Screw)
    static func restore(_ raw: String?) -> Face {
        guard let raw, !raw.isEmpty else { return .empty }
        return Screw.read(raw).map(Face.chosen) ?? .invalid
    }
    var screw: Screw? {
        switch self { case .chosen(let s), .unsaved(let s): return s
        default: return nil }
    }
    var label: String {
        switch self {
        case .loading: return "Loading"
        case .failed: return "Retry"
        case .invalid: return "Reselect"
        default: return "Choose"
        }
    }
    var locked: Bool { self == .loading || self == .failed }
    static func display(_ live: Face, _ preview: Bool, _ state: PreviewState?, _ example: String?) -> Face {
        guard preview else { return live }
        switch state {
        case .empty: return .empty
        case .loading: return .loading
        case .failed: return .failed
        default: return restore(example ?? "M12")
        }
    }
}

@MainActor final class SelectionStore: ObservableObject {
    static let shared = SelectionStore()
    @Published private(set) var face = Face.loading
    private let key = "tap-drill.selection"
    private var writing = false
    private var pending: Screw?
    private init() { load() }
    func load() {
        face = .loading
        Task {
            do { face = .restore(try await DM.storageGet(key)) }
            catch { face = .failed }
        }
    }
    func select(_ screw: Screw) {
        guard !face.locked, Screw.chart.contains(screw) else { return }
        face = .chosen(screw)
        pending = screw
        guard !writing else { return }
        writing = true
        Task {
            while let next = pending {
                pending = nil
                do { try await DM.storageSet(key, next.stored) }
                catch { if pending == nil { face = .unsaved(next) } }
            }
            writing = false
        }
    }
}

struct TapDrill: DockWidget {
    let id = "tap-drill"
    let name = "Tap Drill"
    let symbol = "wrench.adjustable"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["M8"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 422, height: 486)
        return PopupSizing(preferred:size, min:size, max:size)
    }
    func tile(_ c: TileContext) -> some View { DrillTile(c:c) }
    func popup(_ c: PopupContext) -> some View { DrillPopup(c:c) }
}

let brass = Color(red:1, green:0.76, blue:0.29)
let ink = Color(red:0.055, green:0.09, blue:0.13)

struct DrillTile: View {
    let c: TileContext
    @ObservedObject var store = SelectionStore.shared
    var body: some View {
        let f = Face.display(store.face,c.isPreview,c.previewState,c.previewExample)
        let h = c.size.height
        let full = c.tier == .full
        let side = c.edge != .bottom
        let row = VStack(spacing:0) {
            if let s = f.screw {
                Text((f == .unsaved(s) ? "! " : "") + s.size + (full ? " tap" : ""))
                    .font(.system(size:max(10,h * (full ? (side ? 0.17 : 0.20) : 0.30)),weight:.semibold))
                HStack(alignment:.firstTextBaseline,spacing:1) {
                    Text(s.drill).font(.system(size:max(13,h * (full ? (side ? 0.28 : 0.32) : 0.44)),weight:.bold)).monospacedDigit()
                    Text("mm").font(.system(size:max(10,h * 0.17),weight:.medium))
                }.fontWidth(.condensed).foregroundStyle(brass)
            } else {
                Text("Tap Drill").font(.system(size:max(10,h * (full ? 0.21 : 0.33)),weight:.bold).width(.condensed))
                Text(f.label).font(.system(size:max(10,h * 0.2),weight:.medium)).foregroundStyle(brass)
            }
        }.minimumScaleFactor(0.65)
        Group {
            if side && c.tier == .glyph {
                if f == .loading {
                    Image(systemName:"hourglass").foregroundStyle(brass)
                } else {
                    Text(f.screw?.drill ?? (f == .failed ? "Retry" : "Pick"))
                    .font(.system(size:12,weight:.bold).width(.condensed))
                    .foregroundStyle(brass).minimumScaleFactor(0.8)
                }
            } else if full && side {
                VStack(spacing:1) { Rack(selected:f.screw,mini:true).frame(width:h*0.76,height:h*0.47); row }
            } else if full {
                HStack(spacing:4) { Rack(selected:f.screw,mini:true).frame(width:c.size.width*0.45,height:h*0.98); row.frame(maxWidth:.infinity) }
            } else { row }
        }.foregroundStyle(.white).tileValue(f.screw.map { "\($0.size), tapping drill \($0.drill) millimeters" } ?? f.label)
    }
}

struct DrillPopup: View {
    let c: PopupContext
    @ObservedObject var store = SelectionStore.shared
    var body: some View {
        let f = Face.display(store.face,c.isPreview,c.previewState,c.previewExample)
        VStack(spacing:0) {
            HStack {
                Text("Tap Drill").font(.system(size:19,weight:.bold))
                Spacer()
                Text("METRIC COARSE").tracking(1.5).font(.system(size:11,weight:.bold)).foregroundStyle(brass)
            }.frame(height:28)
            Rack(selected:f.screw,mini:false).frame(height:194)
            HStack(spacing:0) {
                ForEach(Screw.chart,id:\.size) { s in
                    Button { if !c.isPreview { store.select(s) } } label: {
                        Text(s.size).font(.system(size:14,weight:.bold))
                            .foregroundStyle(f.screw == s ? ink : .white)
                            .frame(maxWidth:.infinity).frame(height:32)
                            .background(f.screw == s ? brass : .white.opacity(0.10),in:RoundedRectangle(cornerRadius:6))
                            .padding(.horizontal,2).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(f.locked)
                }
            }.padding(.top,7)
            Spacer()
            if let s = f.screw {
                HStack {
                    VStack(alignment:.leading,spacing:3) {
                        Text(s.size + " tapping drill").font(.headline)
                        if f == .unsaved(s) {
                            Button("Not saved · Retry") { store.select(s) }
                        } else { Text("≈ diameter − pitch").foregroundStyle(.white.opacity(0.7)) }
                    }
                    Spacer()
                    Text(s.drill + " mm").font(.system(size:34,weight:.bold)).foregroundStyle(brass)
                }.padding(.horizontal,6).frame(height:66)
                HStack(spacing:0) {
                    measure("Thread pitch",s.pitch,0)
                    Divider()
                    measure("Close clearance",s.close,3)
                    Divider()
                    measure("Medium clearance",s.medium,6)
                }.frame(height:98).padding(.vertical,9)
                .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:10))
            } else {
                VStack(spacing:8) {
                    switch f {
                    case .failed:
                        Text("Couldn’t read your saved size").font(.headline)
                        Button("Try again") { store.load() }
                    case .loading: Text("Reading your saved screw size…").font(.headline)
                    default:
                        Text(f == .invalid ? "Saved size unavailable" : "Choose a screw size above").font(.headline).foregroundStyle(brass)
                        Text("See the tapping drill, thread pitch and both clearance diameters in millimeters.").multilineTextAlignment(.center).frame(width:280)
                    }
                }.frame(maxWidth:.infinity).frame(height:182).background(.white.opacity(0.05),in:RoundedRectangle(cornerRadius:10))
            }
        }.monospacedDigit().padding(16).foregroundStyle(.white).background(ink)
    }
    func measure(_ title:String,_ value:String,_ gap: CGFloat) -> some View {
        VStack(spacing:5) {
            HoleSection(gap:gap).frame(width:86,height:46)
            Text(title).font(.system(size:12)).foregroundStyle(.white.opacity(0.76))
            Text(value + " mm").font(.system(size:17,weight:.semibold))
        }.frame(maxWidth:.infinity)
    }
}

private struct HoleSection: View {
    let gap: CGFloat
    var body: some View {
        Canvas { ctx,_ in
            let metal = GraphicsContext.Shading.linearGradient(
                Gradient(colors:[.white,.gray,Color(white:0.66)]),
                startPoint:.init(x:0,y:14),endPoint:.init(x:0,y:38))
            for sign:CGFloat in [-1,1] {
                func point(_ x:CGFloat,_ y:CGFloat) -> CGPoint { .init(x:43+sign*x,y:y) }
                var plate = Path()
                plate.move(to:point(40,14))
                plate.addLine(to:point(10+gap,14))
                if gap == 0 {
                    for y in stride(from:14, to:38, by:6) {
                        plate.addLine(to:point(7,CGFloat(y+3)))
                        plate.addLine(to:point(10,CGFloat(y+6)))
                    }
                }
                plate.addLine(to:point(10+gap,38))
                plate.addLine(to:point(40,38))
                plate.closeSubpath()
                ctx.fill(plate,with:metal)
                var hatch = Path()
                for x in stride(from:18,through:38,by:5) {
                    hatch.move(to:point(CGFloat(x),15))
                    hatch.addLine(to:point(CGFloat(x-12),37))
                }
                var clipped = ctx
                clipped.clip(to:plate)
                clipped.stroke(hatch,with:.color(ink.opacity(0.44)),lineWidth:1)
            }
            ctx.fill(Path(roundedRect:CGRect(x:24,y:2,width:38,height:11),cornerRadius:2),with:.color(brass))
            ctx.fill(Path(CGRect(x:39,y:2,width:8,height:5)),with:.color(ink))
            ctx.fill(Path(CGRect(x:36,y:12,width:14,height:32)),with:.color(brass))
            for y in stride(from:14,through:44,by:6) {
                var thread = Path()
                thread.move(to:.init(x:33,y:y))
                thread.addLine(to:.init(x:36,y:y-3))
                thread.addLine(to:.init(x:50,y:y-3))
                thread.addLine(to:.init(x:53,y:y))
                thread.addLine(to:.init(x:50,y:y+3))
                thread.addLine(to:.init(x:36,y:y+3))
                thread.closeSubpath()
                ctx.fill(thread,with:.color(brass))
                ctx.fill(Path(CGRect(x:36,y:CGFloat(y)+2,width:14,height:1)),with:.color(ink.opacity(0.5)))
            }
        }.accessibilityHidden(true)
    }
}
