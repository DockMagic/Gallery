import SwiftUI
import DockMagicKit

struct BikeDockWatch: DockWidget {
    let id = "bike-dock-watch"
    let name = "Bike Dock Watch"
    let symbol = "bicycle"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 120 }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 424, height: 512)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Station map", "Low bikes", "Large station", "Last reading"] }
    func tile(_ c: TileContext) -> some View { BikeTile(c: c) }
    func popup(_ c: PopupContext) -> some View { WatchPopup(c: c) }
}

enum PrintInk {
    static let paper = Color(red: 1, green: 0.965, blue: 0.856)
    static let ink = Color(red: 0.015, green: 0.225, blue: 0.232)
    static let teal = Color(red: 0, green: 0.425, blue: 0.415)
    static let red = Color(red: 0.91, green: 0.235, blue: 0.12)
    static let rust = Color(red: 0.735, green: 0.16, blue: 0.065)
    static let pale = Color(red: 0.86, green: 0.905, blue: 0.807)
    static let white = Color(red: 1, green: 0.991, blue: 0.935)
    static func type(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight).width(.condensed)
    }

    static func wheel(_ g: inout GraphicsContext, _ p: CGPoint, _ radius: CGFloat, _ color: Color, accent: Color) {
        let width = max(1.5, radius * 0.165)
        let r = radius - width / 2
        let rim = CGRect(x: p.x-r, y: p.y-r, width: 2*r, height: 2*r)
        var spokes = Path()
        let count = radius > 14 ? 14 : 8
        for i in 0..<count {
            let angle = 2 * CGFloat.pi * CGFloat(i) / CGFloat(count) + 0.18
            spokes.move(to: p)
            spokes.addLine(to: CGPoint(x: p.x + r*cos(angle), y: p.y + r*sin(angle)))
        }
        g.stroke(spokes, with: .color(color), lineWidth: max(0.7, r*0.055))
        g.stroke(Path(ellipseIn: rim), with: .color(color), lineWidth: width)
        var band = Path()
        band.addArc(center: p, radius: r, startAngle: .degrees(-75), endAngle: .degrees(5), clockwise: false)
        g.stroke(band, with: .color(accent), lineWidth: width + 0.2)
        let hub = max(1.6, radius*0.22)
        g.fill(Path(ellipseIn: CGRect(x: p.x-hub, y: p.y-hub, width: hub*2, height: hub*2)), with: .color(accent))
    }
}

struct BikePrint: View {
    var body: some View {
        Canvas { g, _ in
            let cream = PrintInk.paper
            let red = PrintInk.red
            g.fill(Path(ellipseIn: CGRect(x: 43, y: 0, width: 30, height: 30)), with: .color(red))
            func line(_ points: [CGPoint], _ color: Color, _ width: CGFloat) {
                var p = Path()
                p.addLines(points)
                g.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            let back = CGPoint(x: 27,y: 29), front = CGPoint(x: 68,y: 29)
            for p in [back,front] { PrintInk.wheel(&g, p, 13, cream, accent: PrintInk.pale) }
            let crank = CGPoint(x: 44,y: 29), head = CGPoint(x: 60,y: 13)
            line([back, CGPoint(x:38,y:13),head,crank,back], red, 3)
            line([crank, CGPoint(x:36,y:8)], red, 3)
            line([front,head,CGPoint(x:57,y:6),CGPoint(x:65,y:6)], cream, 2.5)
            line([CGPoint(x:31,y:7),CGPoint(x:41,y:7)], cream, 3)
            for i in 0..<3 {
                let y = CGFloat(11 + i*5)
                line([CGPoint(x: 3+CGFloat(i%2)*6,y:y),CGPoint(x: 21-CGFloat(i)*4,y:y)], PrintInk.pale, 1.5)
            }
        }.frame(width: 84, height: 44).accessibilityHidden(true)
    }
}

struct BikeTile: View {
    let c: TileContext
    @ObservedObject var model: Transit
    init(c: TileContext) {
        self.c = c
        model = c.isPreview ? Transit(preview: true) : .shared
    }
    var body: some View {
        let watch = model.watch
        let sample = c.isPreview && c.previewState != .empty && c.previewState != .loading && c.previewState != .failed
        let stage = c.isPreview ? (c.previewState == .loading ? "Loading" : c.previewState == .failed ? "Retry" : c.previewExample == "Station map" ? "Add stops" : "Pick a city") :
            (model.storageError && !model.ready ? "Retry" : !model.ready || (model.loading && watch.main == nil) ? "Loading" : model.error != nil ? "Retry" : watch.network == nil ? "Pick a city" : "Add stops")
        let row = c.isPreview ? (sample && c.previewExample != "Station map" ? Demo.watch(c.previewExample).main : nil) : watch.main
        TimelineView(.periodic(from: .now, by: 60)) { tick in
            let old = c.previewExample == "Last reading" || !c.isPreview && (model.error != nil || row.map { watch.old($0, at: tick.date) } == true)
            let face = c.isPressed ? PrintInk.pale : c.isHovered ? PrintInk.white : PrintInk.paper
            let radius = min(14, c.size.height * 0.22)
            ZStack {
                RoundedRectangle(cornerRadius: radius).fill(face)
                RoundedRectangle(cornerRadius: radius).strokeBorder(c.isPopupOpen || old ? PrintInk.red : PrintInk.teal, lineWidth: c.isPopupOpen || c.isHovered || c.isPressed ? 2.5 : 1)
                TileArt(row: row, old: old, stage: stage)
            }.scaleEffect(c.isPressed ? 0.94 : 1)
            .tileValue(row.map { "\($0.name), \($0.counts)" + (old ? ", old reading" : "") } ?? stage)
        }
    }
}

struct TileArt: View {
    let row: Station?
    let old: Bool
    let stage: String
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height, mid = h/2
            func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ font: CGFloat, _ color: Color, _ width: CGFloat) {
                let resolved = g.resolve(Text(text).font(PrintInk.type(font, .black)).foregroundColor(color))
                let measured = resolved.measure(in: CGSize(width: 500, height: 200))
                var copy = g
                copy.translateBy(x: x, y: y)
                copy.scaleBy(x: min(1, width/max(1,measured.width)), y: 1)
                copy.draw(resolved, at: .zero)
            }
            if let row, !row.closed {
                let bikes = row.bikes.map(String.init) ?? "–"
                let slots = row.slots.map(String.init) ?? "–"
                if w < 46 {
                    let d = min(14, w*0.37, h-9)
                    if old { label("!",4+d/2,mid,14,PrintInk.rust,d) }
                    else { PrintInk.wheel(&g, CGPoint(x: 4+d/2,y: mid), d/2, PrintInk.ink, accent: PrintInk.red) }
                    label(bikes,(w+d)/2+1,mid,min(17,h*0.59),PrintInk.ink,w-d-10)
                } else {
                    let labels = h >= 38 && w >= 76
                    let d = min(h*0.69, w*0.29)
                    let room = (w-d)/2-6
                    let cap = labels ? min(h*0.52, w*0.345) : h*0.64
                    let big = min(cap, w*0.38)
                    let y = labels ? mid-h*0.105 : mid
                    let x = (w-d)/4+1
                    let small = max(10,min(h*0.205,room*0.4))
                    label(bikes,x,y,big,PrintInk.ink,room)
                    label(slots,w-x,y,big*0.92,PrintInk.rust,room)
                    if labels {
                        label("Bikes",x,mid+h*0.265,small,PrintInk.ink,room)
                        label("Slots",w-x,mid+h*0.265,small,PrintInk.rust,room)
                    }
                    if old {
                        label("Old",w/2,mid, max(10,min(14,d*0.58)),PrintInk.rust,d)
                    } else {
                        PrintInk.wheel(&g, CGPoint(x:w/2,y:mid),d/2,PrintInk.ink,accent:PrintInk.red)
                    }
                }
            } else {
                let message = row?.closed == true ? "Closed" : stage
                let d = min(h*0.7,w*0.32)
                if w < 46 {
                    PrintInk.wheel(&g, CGPoint(x:w*0.39,y:mid),min(w*0.28,h*0.34),PrintInk.ink,accent:PrintInk.red)
                    label(message == "Retry" || message == "Closed" ? "!" : message == "Loading" ? "↻" : "›",w*0.76,mid,15,PrintInk.rust,w*0.20)
                } else {
                    let stacked = (w < 74 && h >= 29) || (w < 98 && h >= 40)
                    let title = w < 74 && message == "Pick a city" ? "City" : w < 74 && message == "Add stops" ? "Stops" : message
                    if stacked {
                        let r = min(h < 40 ? h*0.188 : h*0.23,w*0.24)
                        PrintInk.wheel(&g, CGPoint(x:w/2,y: h < 40 ? h*0.315 : h*0.34),r,PrintInk.ink,accent:PrintInk.red)
                        label(title,w/2,h < 40 ? h*0.719 : h*0.744,min(17,max(10,h*0.26)),PrintInk.ink,w-10)
                    } else {
                        PrintInk.wheel(&g, CGPoint(x: 6+d/2,y:mid),d/2,PrintInk.ink,accent:PrintInk.red)
                        label(title,(w+d)/2+2,mid,max(10,min(h*0.42, w*0.143)),PrintInk.ink,w-d-13)
                    }
                }
            }
        }
    }
}
