import DockMagicKit
import SwiftUI
import Combine

struct MothPatience: DockWidget {
    let id = "moth-patience"
    let name = "Moth Patience"
    let symbol = "lamp.desk"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width:668,height:610),
                    min: CGSize(width:600,height:548), max: CGSize(width:720,height:692))
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["In play","All lit","Rules","Statistics"] }
    func tile(_ c: TileContext) -> some View {
        MothTile(c:c, model:c.isPreview ? Cabinet.sample : Cabinet.shared)
    }
    func popup(_ c: PopupContext) -> some View {
        GameView(c:c, model:c.isPreview ? Cabinet.sample : Cabinet.shared)
    }
}

final class Cabinet: ObservableObject {
    enum Phase { case loading, ready, failed }
    static let shared = Cabinet()
    static let sample = Cabinet(preview:true)
    static let opening = Journal(regular:Round(seed:136))
    static let example: Journal = {
        var j = opening
        j.played = 18
        j.wins = 12
        j.dailyWins = 5
        j.tally[Journal.day(.now)] = 3
        return j
    }()
    static let underway: Journal = {
        var j = example
        j.today(20261223)
        var b = j.current.replay()!
        let path = Deal(seed:j.current.seed).solution
        for step in path.prefix(14) { _ = j.push(step,board:&b,day:Journal.day(.now)) }
        _ = j.push(path[14]+7,board:&b,day:Journal.day(.now))
        return j
    }()
    static let complete: Journal = {
        var j = example
        j.today(20261223)
        var b = j.current.replay()!
        for step in Deal(seed:j.current.seed).solution { _ = j.push(step,board:&b,day:Journal.day(.now)) }
        return j
    }()
    @Published var journal = opening
    @Published var phase: Phase = .loading
    @Published var saveError = false
    private var revision = 0
    private var writing = false
    private let key = "patience-v1"

    init(preview: Bool = false) {
        if preview { phase = .ready }
        else { Task { await load() } }
    }
    @MainActor func load() async {
        phase = .loading
        do {
            if let json = try await DM.storageGet(key) { journal = try Journal.read(json) }
            else {
                journal = Journal(regular:Journal.fresh())
                save()
            }
            phase = .ready
        } catch { phase = .failed }
    }
    // Serialize writes and coalesce rapid moves while an earlier save is in flight.
    func save() {
        revision += 1
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while true {
                let rev = revision
                do {
                    try await DM.storageSet(key, journal.encoded())
                    saveError = false
                } catch { saveError = true }
                if rev == revision { break }
            }
        }
    }
    func shown(_ preview: Bool, _ state: PreviewState?, _ example: String?) -> Journal {
        guard preview else { return journal }
        if state == .empty { return Self.opening }
        if example == "In play" { return Self.underway }
        return example == "All lit" ? Self.complete : Self.example
    }
    func status(_ preview: Bool, _ state: PreviewState?) -> Phase {
        guard preview else { return phase }
        return state == .loading ? .loading : state == .failed ? .failed : .ready
    }
}

struct MothTile: View {
    let c: TileContext
    @ObservedObject var model: Cabinet
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { clock in
            let j = model.shown(c.isPreview,c.previewState,c.previewExample)
            let count = j.tally[Journal.day(clock.date)] ?? 0
            let phase = model.status(c.isPreview,c.previewState)
            Face(n:count,phase:phase,size:c.size,glyph:c.tier == .glyph,hover:c.isHovered,open:c.isPopupOpen,pressed:c.isPressed)
        }
    }
}

struct Face: View {
    let n: Int
    let phase: Cabinet.Phase
    let size: CGSize
    let glyph: Bool
    var hover = false
    var open = false
    var pressed = false

    var body: some View {
        let w = size.width, h = size.height
        let label = n == 1 ? "Lamp" : "Lamps"
        let active = hover || open
        let shape = RoundedRectangle(cornerRadius:min(w,h)*0.24,style:.continuous)
        let compact = !glyph && (h < 44 || w < 62)
        let wide = w/h > 1.55
        let font = max(10,min(16,h*0.195))
        let valueSize = glyph ? h*0.61 : compact ? min(19,h*0.48) : h*(wide ? 0.49:0.46)
        let art = !compact && w >= 45 && n < (glyph ? 10:100)
        let artWidth = min(h*0.94,w*(wide ? 0.44:0.41))
        let showSide = !wide && !glyph && !compact
        let rowWidth = w - 11
        let value = Text(String(n))
            .font(.system(size:valueSize,weight:.bold,design:.serif))
            .foregroundStyle(Color.vellum).minimumScaleFactor(0.65)
        let caption = Text(label).font(.system(size:font,weight:.medium,design:.serif))
            .foregroundStyle(Color.brass)
        let drawing = Specimen(kind:.amber,gilt:true)
            .frame(width:artWidth,height:h*(showSide ? 0.52:0.77))
            .rotationEffect(.degrees(active ? -10:0))
        return ZStack {
            shape.fill(LinearGradient(colors:[Color(ink:active ? 0x393365:0x242547),.night], startPoint:.topLeading,endPoint:.bottomTrailing))
            shape.strokeBorder(open ? Color.vellum : Color.brass.opacity(active ? 1:0.56),lineWidth:open ? 2:1)
                .padding(0.3)
            if phase == .ready {
                if compact && h < 37 && w >= 43 {
                    ZStack {
                        Text(String(n))
                            .font(.system(size:13,weight:.bold,design:.serif))
                            .foregroundStyle(Color.vellum).offset(y:-h*0.16)
                        caption.fixedSize().offset(y:h*0.18)
                    }.frame(width:w-8)
                } else if showSide {
                    VStack(spacing:-1) {
                        HStack(spacing:3) {
                            if art { drawing }
                            value
                        }.frame(height:h*0.53)
                        caption
                    }.frame(width:rowWidth)
                } else {
                    HStack(spacing:w*0.035) {
                        if art { drawing }
                        VStack(spacing:compact ? -2:-1) {
                            value
                            if !glyph && (h >= 35 || w > 54) { caption }
                        }
                    }.frame(width:rowWidth)
                }
            } else {
                VStack(spacing:1) {
                    if !glyph && h >= 46 { Specimen(kind:.amber,gilt:true).frame(height:h*0.44) }
                    if w >= 52 || (w >= 43 && phase == .failed) {
                        Text(phase == .loading ? "Loading" : "Retry")
                            .font(.system(size:min(14,max(10,w/6)),weight:.semibold,design:.serif))
                    } else {
                        Image(systemName:phase == .loading ? "hourglass" : "arrow.clockwise")
                            .font(.system(size:min(w,h)*0.5,weight:.medium))
                    }
                }.frame(width:rowWidth).foregroundStyle(Color.vellum)
            }
        }
        .lineLimit(1)
        .frame(width:w-3,height:h-3)
        .brightness(pressed ? 0.16:0)
        .scaleEffect(pressed ? 0.93:1)
        .frame(width:w,height:h)
        .tileValue(phase == .ready ? "\(n) \(label.lowercased()) lit today" : phase == .loading ? "Loading game" : "Open to retry")
    }
}
