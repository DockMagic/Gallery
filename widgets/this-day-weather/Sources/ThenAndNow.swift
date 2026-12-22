import DockMagicKit
import SwiftUI

struct ThenAndNow: DockWidget {
    let id = "then-and-now"
    let name = "Then and Now"
    let symbol = "thermometer.medium"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 86400 }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 504, height: 448)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Birth year", "Leap day", "Cold day", "City search", "Saved forecast", "Pinned year"] }
    func tile(_ c: TileContext) -> some View { ThenAndNowTile(c: c) }
    func popup(_ c: PopupContext) -> some View { ThenAndNowPopup(c: c) }
}

enum Ink {
    static let black = Color(red: 0.09, green: 0.10, blue: 0.13)
    static let muted = Color(red: 0.35, green: 0.37, blue: 0.41)
    static let rule = Color(white: 0.87)
    static let warm = Color(red: 0.83, green: 0.205, blue: 0.095)
    static let cold = Color(red: 0.10, green: 0.30, blue: 0.66)
    static func accent(_ delta: Double) -> Color { abs(delta) < 0.05 ? black : delta > 0 ? warm : cold }
    static let palette = [0x143574,0x2859AD,0x428CD1,0x85BCE1,0xBDDBEC,0xF1EADB,0xFFC89D,0xFF9564,0xF65A33,0xDC2D20,0x9A1226]
    static func color(_ x: Double) -> Color {
        let p = max(0,min(10,(x+1)*5))
        let i = min(9,Int(p))
        func channel(_ shift: Int) -> Double {
            let a = Double((palette[i] >> shift) & 255)
            let b = Double((palette[i+1] >> shift) & 255)
            return (a + (b-a)*(p-Double(i)))/255
        }
        return Color(red: channel(16), green: channel(8), blue: channel(0))
    }
}

extension Comparison {
    var colors: [Color] {
        let mean = average, range = span
        return highs.map { value in
            guard let value else { return Color(white: 0.95) }
            let x = (value - mean) / range
            return Ink.color((x < 0 ? -1 : 1) * pow(abs(x),0.72))
        }
    }
}

enum Exhibit {
    static let paris = City(id: 2988507, name: "Paris", admin1: nil, country: "France", latitude: 48.8534, longitude: 2.3488, timezone: "Europe/Paris")
    static func chart(_ example: String?) -> Comparison {
        let leap = example == "Leap day"
        let day = Day(year: leap ? 2024 : 2026, month: leap ? 2 : 7, day: leap ? 29 : 16)
        let temps = [22.1,20.8,26.3,24.1,28.0,23.4,19.6,17.2,21.6,27.4,
                     25.3,29.5,24.0,22.9,20.5,23.7,27.8,31.9,25.9,19.3,
                     30.4,22.4,25.1,23.7,26.1,21.7,24.6,29.2,27.3,31.1,
                     25.0,27.9,34.6,28.3,23.6,20.9,32.8,29.9,27.0,30.6]
        let highs: [Double?] = temps.enumerated().map { i,t in
            day.exists(in: day.year - 40 + i) ? t - (leap ? 16 : 0) : nil
        }
        return Comparison(date: day, forecast: leap ? 12.3 : example == "Cold day" ? 14.0 : 29.7, highs: highs)
    }
}

struct Ribbon: View {
    let colors: [Color]
    var body: some View {
        HStack(spacing: 0) {
            ForEach(colors.indices, id: \.self) { i in Rectangle().fill(colors[i]) }
        }.drawingGroup()
    }
}

struct Gauge: View {
    let accent: Color
    let stale: Bool
    let height: CGFloat
    var body: some View {
        Canvas { context, size in
            let unit = size.height / 20
            context.scaleBy(x: unit, y: unit)
            let ink = GraphicsContext.Shading.color(accent)
            if stale {
                context.stroke(Path(ellipseIn: CGRect(x: 1, y: 1, width: 18, height: 18)), with: ink, lineWidth: 2)
                var hand = Path()
                hand.move(to: CGPoint(x: 10, y: 5))
                hand.addLine(to: CGPoint(x: 10, y: 10))
                hand.addLine(to: CGPoint(x: 14, y: 12))
                context.stroke(hand, with: ink, style: StrokeStyle(lineWidth: 2,lineCap: .round))
            } else {
                var outline = Path()
                outline.move(to: CGPoint(x: 2.8, y: 11.5))
                outline.addLine(to: CGPoint(x: 2.8, y: 3.7))
                outline.addArc(center: CGPoint(x: 5.5,y: 3.7),radius: 2.7,startAngle: .degrees(180),endAngle: .zero,clockwise: false)
                outline.addLine(to: CGPoint(x: 8.2, y: 11.5))
                outline.addArc(center: CGPoint(x: 5.5,y: 14.8),radius: 4.3,startAngle: .degrees(-51),endAngle: .degrees(231),clockwise: false)
                outline.closeSubpath()
                context.stroke(outline, with: ink, lineWidth: 1.8)
                context.fill(Path(ellipseIn: CGRect(x: 3.3,y: 12.6,width: 4.4,height: 4.4)),with: ink)
                context.fill(Path(roundedRect: CGRect(x: 4.6,y: 6,width: 1.8,height: 9),cornerRadius: 0.9),with: ink)
                for i in 0..<3 {
                    context.fill(Path(roundedRect: CGRect(x: 10.5,y: 2.6 + 3.4*CGFloat(i),width: 3.5,height: 1.7),cornerRadius: 0.8),with: ink)
                }
            }
        }.frame(width: height * (stale ? 1 : 0.7),height: height)
    }
}

struct ThenAndNowTile: View {
    let c: TileContext
    @ObservedObject private var model = WeatherStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            let demo = c.isPreview
            let chart = demo ? (c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? nil : Exhibit.chart(c.previewExample)) : model.saved?.chart
            let old = demo ? c.previewExample == "Saved forecast" : model.saved?.needsUpdate(clock.date) == true
            let failed = demo ? c.previewState == .failed : model.issue != nil
            let busy = demo ? c.previewState == .loading : model.busy
            face(chart, old: old, failed: failed, busy: busy)
        }
        .task { if !c.isPreview { await model.load() } }
    }

    private func face(_ chart: Comparison?, old: Bool, failed: Bool, busy: Bool) -> some View {
        let w = c.size.width, h = c.size.height, s = min(w,h)
        let shape = RoundedRectangle(cornerRadius: s*0.21, style: .continuous)
        let delta = chart?.delta ?? 0
        let value = Degrees.text(delta, signed: true, whole: true)
        let accent = chart == nil ? Ink.black : Ink.accent(delta)
        let glyph = c.tier == .glyph
        let side = w > h
        let band = h * (glyph ? 0.19 : 0.24)
        let symbol = failed ? "exclamationmark.triangle" : busy ? "hourglass" : "magnifyingglass"
        let colors = chart?.colors ?? (0..<15).map { Ink.color(Double($0)/7-1) }
        let label = chart == nil ? (failed ? "Weather unavailable" : busy ? "Loading" : "Find a city") : (old ? "Saved forecast, " : "") + value + " Celsius from average"
        return VStack(spacing: 0) {
            Group {
                if chart != nil {
                    let horizontal = side && !glyph
                    let layout = horizontal ? AnyLayout(HStackLayout(spacing: s*0.035)) : AnyLayout(VStackLayout(spacing: 0))
                    layout {
                        if !glyph || old {
                            Gauge(accent: accent, stale: old, height: s * (glyph ? 0.22 : horizontal ? 0.4 : 0.29))
                                .padding(.top, horizontal || glyph ? 0 : s*0.045)
                        }
                        Text(value)
                            .font(.system(size: s * (glyph ? (old ? 0.43 : 0.53) : horizontal ? 0.49 : 0.41), weight: .bold))
                            .tracking(-s*0.025)
                            .minimumScaleFactor(0.55)
                            .lineLimit(1)
                            .foregroundStyle(Ink.black)
                    }
                    .padding(.horizontal, glyph ? 1.5 : 3)
                } else {
                    Image(systemName: symbol)
                        .font(.system(size: s*0.44,weight: .medium))
                        .foregroundStyle(failed ? Ink.warm : Ink.black)
                }
            }.frame(width: w, height: h-band)
            Ribbon(colors: colors).frame(width: w,height: band)
        }
        .background(c.isPressed ? Color(white: 0.79) : c.isPopupOpen ? Color(white: 0.91) : .white)
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? accent : c.isHovered ? accent.opacity(0.7) : .clear, lineWidth: c.isPopupOpen ? 2.5 : 1.5))
        .scaleEffect(c.isPressed ? 0.91 : c.isHovered ? 0.99 : 0.96)
        .animation(reduce || c.isPreview ? nil : .easeOut(duration: 0.16), value: c.isHovered)
        .tileValue(label)
    }
}
