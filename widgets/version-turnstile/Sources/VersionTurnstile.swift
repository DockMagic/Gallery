import DockMagicKit
import SwiftUI

struct VersionTurnstile: DockWidget {
    let id = "version-turnstile"
    let name = "Version Turnstile"
    let symbol = "figure.walk"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:620,height:600)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Choices","Invalid range","Saved ranges","Long list","In transit"] }
    func tile(_ c: TileContext) -> some View {
        TileRoot(c:c)
    }
    func popup(_ c: PopupContext) -> some View {
        PopupRoot(c:c)
    }
}

struct TileRoot: View {
    let c: TileContext
    var body: some View { StationTile(c:c,m:Station.model(c.isPreview,c.previewState,c.previewExample)) }
}
struct PopupRoot: View {
    let c: PopupContext
    var body: some View { StationPopup(c:c,m:Station.model(c.isPreview,c.previewState,c.previewExample)) }
}

extension Station {
    var status: String? {
        if phase == .loading { return "Loading" }
        if phase == .failed { return "Read error" }
        if unsaved { return "Save error" }
        if report.issue != nil { return "Fix range" }
        if report.rule == nil { return "Add range" }
        if report.tickets.isEmpty { return "Add versions" }
        return nil
    }
    var hasError: Bool { phase == .failed || unsaved || report.issue != nil }
    var active: String { book.range.split(whereSeparator: \.isWhitespace).joined(separator:" ") }
}

struct StationTile: View {
    let c: TileContext
    @ObservedObject var m: Station
    @State private var run = 0
    @State private var selected = 0
    var tall: Bool { c.size.height >= 46 }
    var bottom: Bool { c.edge == .bottom }
    var accent: Color {
        if m.status != nil { return m.hasError ? Rail.stop : Rail.gold }
        return m.report.passed > 0 ? Rail.go : Rail.stop
    }
    var range: String {
        if m.status != nil && m.status != "Add versions" { return "Versions" }
        let width = c.size.width
        let maxChars = max(4, Int((bottom ? width * (tall ? 0.53 : 0.58) - 11 : width - 8) / 6.12))
        let raw = m.active
        if raw.count <= maxChars { return raw }
        if let rule = m.report.rule, rule.choices.count > 1 {
            let first = raw.components(separatedBy:"||").first?.trimmingCharacters(in:.whitespaces) ?? ""
            let compact = first + " +\(rule.choices.count-1)"
            if compact.count <= maxChars { return compact }
        }
        return String(raw.prefix(maxChars-1)) + "…"
    }
    var short: String {
        if let status = m.status {
            if !bottom && c.size.width < 55 {
                if m.hasError { return m.report.issue != nil ? "Fix" : "Error" }
                if status == "Loading" { return "Wait" }
                return status == "Add versions" ? "List" : "Range"
            }
            return status
        }
        let n = m.report.passed
        if c.size.width < 100 && n >= 1000 { return "\((n+500) / 1000)k fit" }
        return "\(n) " + (n == 1 ? "fits" : "fit")
    }
    var full: String {
        if let status = m.status { return status }
        let n = m.report.passed
        return "\(n) of \(m.report.tickets.count) " + (n == 1 ? "fits" : "fit")
    }
    var scene: some View {
        let rows = m.report.tickets
        let pass = m.status == nil && rows.indices.contains(selected) ? rows[selected].pass : nil
        let limit = bottom && tall || (!bottom && c.size.width >= 76) ? 2 : 1
        let more = rows.count - min(limit,m.report.passed) - min(limit,rows.count-m.report.passed)
        return VStack(spacing:0) {
            Lane(pass:pass,run:run,miniature:true,preview:c.isPreview,still:c.previewExample == "In transit" ? 0.51 : 1,extraPass:m.report.passed - (pass == true ? 1 : 0),extraBlock:rows.count - m.report.passed - (pass == false ? 1 : 0))
            if bottom && tall && more > 0 && m.status == nil {
                sign("+\(more) more",min(12,c.size.height*0.2),Rail.mist)
            }
        }
    }
    func sign(_ text: String, _ font: CGFloat, _ color: Color, code: Bool = false) -> some View {
        Text(verbatim:text)
            .font(.system(size:font,weight:code ? .semibold : .bold,design:code ? .monospaced : .rounded))
            .monospacedDigit().foregroundStyle(color).lineLimit(1).minimumScaleFactor(min(1,10/font))
            .allowsTightening(true)
    }
    @ViewBuilder var face: some View {
        let w = c.size.width
        let h = c.size.height
        if bottom {
            HStack(spacing: 2) {
                scene.frame(width:w * (tall ? 0.47 : 0.42))
                VStack(alignment:.leading,spacing:tall ? 2 : 0) {
                    if h > 64 {
                        sign("VERSION TURNSTILE",min(12,h*0.13),Rail.mist)
                    }
                    if !tall, let status = m.status {
                        ForEach(status.split(separator:" "),id:\.self) { word in
                            sign(String(word),min(12,h*0.34),accent)
                        }
                    } else {
                        if m.status == nil || h <= 64 || m.status == "Add versions" {
                            sign(range, min(18,max(10,h*0.23)),Rail.gold,code:m.status == nil)
                        }
                        sign(w < 120 || full.count > Int((w*0.5-6)/5.7) ? short : full, m.status == nil ? min(29,max(11,h*0.34)) : min(15,h*0.3),accent)
                    }
                }
                .frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,4)
        } else if !tall && w >= 46 && h >= 29 && m.status == nil {
            VStack(spacing:0) {
                sign(range,10,Rail.gold,code:true)
                HStack(spacing:1) {
                    scene.frame(maxWidth:.infinity)
                    sign(short,13,accent).fontWidth(.condensed).layoutPriority(1)
                }
            }.padding(.horizontal,4).padding(.vertical,2)
        } else {
            VStack(spacing:0) {
                if tall {
                    sign(range,min(13,h*0.19),Rail.gold,code:m.status == nil)
                }
                scene.frame(maxHeight:.infinity)
                if !tall && c.isHovered && m.status == nil {
                    sign(m.active.count <= 6 ? m.active : range,10,Rail.gold).fontWidth(.condensed)
                } else {
                    sign(tall && full.count <= Int((w-8)/5.7) ? full : short,m.status == nil ? min(18,max(11,h*0.29)) : min(13,max(10,h*0.24)),accent)
                        .fontWidth(!tall ? .condensed : .standard)
                }
            }
            .padding(.horizontal,4).padding(.vertical,tall ? 4 : 1)
        }
    }
    func play() {
        guard m.status == nil, !m.report.tickets.isEmpty else { return }
        selected = run % m.report.tickets.count
        run &+= 1
    }
    var body: some View {
        let border = c.isPressed ? Rail.ice : c.isPopupOpen ? Rail.gold : c.isHovered ? accent : Rail.lip
        let shape = RoundedRectangle(cornerRadius:min(12,c.size.height*0.19),style:.continuous)
        face.frame(width:c.size.width,height:c.size.height)
            .background(shape.fill(LinearGradient(colors:[c.isPressed ? Rail.lip : c.isHovered ? Rail.slate : Rail.well,Rail.night],startPoint:.top,endPoint:.bottom)))
            .overlay(shape.strokeBorder(border,lineWidth:c.isPopupOpen || c.isPressed ? 2 : 1))
            .tileValue(m.status ?? "\(m.active), \(m.report.summary)")
            .task { await m.load() }
            .onChange(of:c.isHovered) { _,hover in if hover && !c.isPopupOpen { play() } }
            .onChange(of:c.isPopupOpen) { _,open in if !open { play() } }
            .onChange(of:m.book) { old,new in
                guard old.range != new.range || old.versions != new.versions else { return }
                selected = 0
                if !c.isPopupOpen { play() }
            }
    }
}
