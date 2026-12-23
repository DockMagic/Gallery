import DockMagicKit
import SwiftUI

struct BackupWatts: DockWidget {
    let id = "backup-watts"
    let name = "Backup Watts"
    let symbol = "battery.100.bolt"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["High load", "Minutes gained", "Zero health"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 454,height: 530)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { Panel(tile:c,popup:nil) }
    func popup(_ c: PopupContext) -> some View { Panel(tile:nil,popup:c) }
}

let mint = Color(red:0.48,green:1,blue:0.77)
let amber = Color(red:1,green:0.72,blue:0.31)
let ink = Color(red:0.035,green:0.07,blue:0.08)
let steel = Color(red:0.23,green:0.27,blue:0.29)

// One interpolated level keeps the leading edge in just one cell at a time.
struct Cells: Shape {
    var level: Double
    var animatableData: Double {
        get { level }
        set { level = newValue }
    }
    func path(in rect: CGRect) -> Path {
        let gap = min(2, rect.width * 0.033)
        let pitch = (rect.width + gap) / CGFloat(RuntimeGauge.cells)
        let radius = min(1.5, pitch * 0.13)
        var path = Path()
        for i in 0..<RuntimeGauge.cells {
            let fill = RuntimeGauge.fraction(i, at: level)
            guard fill > 0 else { continue }
            let width = (pitch-gap)*fill
            let cell = CGRect(x:rect.minX + CGFloat(i)*pitch,y:rect.minY,width:width,height:rect.height)
            path.addRoundedRect(in:cell,cornerSize:CGSize(width:min(radius,width/2),height:radius))
        }
        return path
    }
}

struct Battery: View {
    let runtime: Double?
    let tint: Color
    @Environment(\.accessibilityReduceMotion) var still
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let r = min(5,h*0.19)
            let level = RuntimeGauge.level(runtime)
            let rim = tint.opacity(level > 0 ? 1 : 0.6)
            HStack(spacing:w*0.025) {
                ZStack {
                    RoundedRectangle(cornerRadius:r).fill(ink)
                    RoundedRectangle(cornerRadius:r).strokeBorder(rim,lineWidth:min(2,h*0.11))
                    ZStack {
                        Cells(level:Double(RuntimeGauge.cells)).fill(tint.opacity(0.17))
                        Cells(level:level)
                            .fill(LinearGradient(colors:[tint,tint.opacity(0.77)],startPoint:.top,endPoint:.bottom))
                            .animation(still ? nil : .easeInOut(duration:0.8),value:level)
                    }.padding(min(4,h*0.2))
                }
                RoundedRectangle(cornerRadius:r/2).fill(rim).frame(width:w*0.085,height:h*0.48)
            }
        }
    }
}

struct GainBadge: View {
    let text: String
    let size: CGFloat
    var body: some View {
        Text(text).font(.system(size:size,weight:.bold,design:.rounded))
            .lineLimit(1).minimumScaleFactor(0.65)
            .foregroundStyle(ink).padding(.horizontal,size * 0.35).padding(.vertical,size * 0.08)
            .background(mint.gradient,in:RoundedRectangle(cornerRadius:size*0.35))
            .accessibilityLabel(text + " gained")
    }
}

struct Case: View {
    var radius: CGFloat
    var body: some View {
        RoundedRectangle(cornerRadius:radius)
            .fill(LinearGradient(colors:[steel,Color(white:0.115),ink],startPoint:.top,endPoint:.bottom))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(.white.opacity(0.24)))
    }
}

struct Panel: View {
    let tile: TileContext?
    let popup: PopupContext?
    @ObservedObject var store = Store.shared
    var preview: Bool { tile?.isPreview ?? popup?.isPreview ?? false }
    var state: PreviewState? { tile?.previewState ?? popup?.previewState }
    var example: String? { tile?.previewExample ?? popup?.previewExample }
    var gain: String? {
        if preview { return example == "Minutes gained" ? "+22 min" : nil }
        return tile == nil ? store.gain : store.tileGain
    }
    var p: Plan {
        if !preview { return store.plan }
        if state == .empty || status != nil { return Plan() }
        var sample = Plan.sample
        if example == "Zero health" { sample.health = "0" }
        if example == "High load" { sample.rating = "110" }
        return sample
    }
    var status: String? {
        if preview { return state == .failed ? "Error" : state == .loading ? "Loading" : nil }
        return store.failed ? "Error" : store.ready ? nil : "Loading"
    }
    var body: some View {
        Group {
            if let c = tile { face(c) }
            else { Console(p:p,status:status,store:store,gain:gain) }
        }.foregroundStyle(.white).task { if !preview { await store.load() } }
    }
    func face(_ c: TileContext) -> some View {
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let small = h < 37
        let color = p.high || status == "Error" ? amber : mint
        let title = (small && side && status == "Loading" ? "Wait" : status) ?? p.runtime.map { minutes($0)+" min" } ?? (p.usable == nil ? "Set up" : "Idle")
        let load = status != nil ? "Backup" : (p.high ? "⚠ " : "") + display(p.load)+" W"
        let size = side ? min(w*0.23,h*0.31) : h*0.38
        return Group {
            if side {
                VStack(spacing:0) {
                    Battery(runtime:p.runtime,tint:color).frame(width:w*0.60,height:h*(small ? 0.34 : 0.29))
                    if small, let gain {
                        GainBadge(text:gain,size:11)
                    } else {
                        Text(title).font(.system(size:max(11,status == nil ? size : min(12,size)),weight:.bold,design:.rounded))
                        if let gain {
                            GainBadge(text:gain,size:max(10,h*0.185))
                        } else if !small && status == nil {
                            Text(load).font(.system(size:max(10,h*0.185),weight:.semibold)).foregroundStyle(color)
                        }
                    }
                }
            } else {
                HStack(spacing:w*0.04) {
                    VStack(spacing:h*0.05) {
                        Battery(runtime:p.runtime,tint:color).frame(width:w*0.29,height:h*0.40)
                        if h >= 52 { Text("BACKUP").font(.system(size:h*0.16,weight:.bold,design:.monospaced)).foregroundStyle(color) }
                    }
                    VStack(alignment:.leading,spacing:0) {
                        Text(title).font(.system(size:status == nil ? max(12,size) : min(14,max(11,size)),weight:.bold,design:.rounded))
                        if let gain { GainBadge(text:gain,size:max(10,h*0.21)) }
                        else if h >= 30 && status == nil { Text((h >= 52 && status == nil ? "Load  " : "")+load).font(.system(size:max(10,h*0.21),weight:.semibold,design:.monospaced)).foregroundStyle(color) }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            }
        }.lineLimit(1).minimumScaleFactor(0.55).monospacedDigit()
        .fontWidth(side && small ? .condensed : .standard)
        .padding(.horizontal,side ? 3 : w*0.065)
        .frame(width:w,height:h)
        .background(Case(radius:min(h*0.2,13)))
        .overlay(RoundedRectangle(cornerRadius:min(h*0.2,13)).strokeBorder(c.isPressed ? .white : c.isPopupOpen ? color : c.isHovered ? color.opacity(0.65) : .clear,lineWidth:2))
        .scaleEffect(c.isPressed ? 0.95 : 1)
        .tileValue("Battery backup, "+title+", "+load+(gain.map { ", "+$0+" gained" } ?? ""))
    }
}
