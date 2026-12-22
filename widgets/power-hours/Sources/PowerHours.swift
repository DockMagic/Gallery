import DockMagicKit
import SwiftUI

struct PowerHours: DockWidget {
    let id = "power-hours"
    let name = "Power Hours"
    let symbol = "bolt.batteryblock.fill"
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 3600 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Negative price · tomorrow pending", "Overnight · cached"] }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 620,height: 654),
                    min: CGSize(width: 570,height: 610), max: CGSize(width: 710,height: 700))
    }
    func tile(_ c: TileContext) -> some View { PowerHoursTile(c: c) }
    func popup(_ c: PopupContext) -> some View { PowerHoursPopup(c: c) }
}

enum Ink {
    static let black = Color(red: 0.065,green: 0.066,blue: 0.055)
    static let paper = Color(red: 0.97,green: 0.965,blue: 0.935)
    static let gray = Color(red: 0.34,green: 0.34,blue: 0.31)
    static let line = black.opacity(0.18)
    static let red = Color(red: 0.88,green: 0.17,blue: 0.065)
    static let green = Color(red: 0.02,green: 0.65,blue: 0.40)
    static func color(_ level: Double) -> Color {
        switch level {
        case ..<0.2: return green
        case ..<0.4: return Color(red: 0.48,green: 0.77,blue: 0.27)
        case ..<0.6: return Color(red: 0.99,green: 0.76,blue: 0.08)
        case ..<0.8: return Color(red: 1,green: 0.46,blue: 0.09)
        default: return Color(red: 0.96,green: 0.22,blue: 0.11)
        }
    }
    static func font(_ size: CGFloat, bold: Bool = true) -> Font {
        .custom(bold ? "HelveticaNeue-Bold" : "HelveticaNeue-Medium", size: size)
    }
}

struct BatteryBar: View {
    let level: Double?
    let ink: Color
    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            let cap = max(2,min(h*0.19,5))
            let line = h < 10 ? 1.2 : 1.8
            let w = g.size.width-cap-1
            let inset = line + (h < 10 ? 0.7 : 1.3)
            HStack(spacing: 1) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: h*0.2).strokeBorder(ink,lineWidth: line)
                    if let level {
                        let count = w < 40 ? 5 : 10
                        let gap = w < 40 ? 0.7 : 1.25
                        let n = min(count,max(1,Int(ceil(level*Double(count)))))
                        HStack(spacing: gap) {
                            ForEach(0..<count, id: \.self) { i in
                                Rectangle().fill(i < n ? Ink.color(level) : ink.opacity(0.12))
                            }
                        }.padding(inset)
                    } else {
                        Rectangle().fill(ink.opacity(0.32)).padding(inset)
                    }
                }.frame(width: w)
                RoundedRectangle(cornerRadius: 1).fill(ink).frame(width: cap,height: h*0.48)
            }
        }
    }
}

struct PowerHoursTile: View {
    let c: TileContext
    @ObservedObject private var model = PowerModel.shared
    var body: some View {
        TimelineView(.periodic(from: Date.minuteStart, by: 60)) { tick in
            let book = c.isPreview ? Book.sample(c.previewState,c.previewExample) : model.book
            let plan = Schedule(book,now: c.isPreview ? Book.sampleNow : tick.date)
            let waiting = c.isPreview ? c.previewState == .loading : model.loading
            let failed = c.isPreview ? c.previewState == .failed : model.issue != nil
            let age = plan.now.timeIntervalSince(book.fetched[book.market] ?? plan.now)
            face(plan, book.tariff.valid, waiting, failed, age >= 5400)
        }.dmRefresh { if !c.isPreview { await model.refresh() } }
    }

    private func face(_ plan: Schedule, _ valid: Bool, _ waiting: Bool, _ failed: Bool, _ old: Bool) -> some View {
        let price = valid ? plan.rates[plan.current] : nil
        let w = c.size.width, h = c.size.height
        let small = h < 36
        let full = h >= 50
        let wide = w >= 96 && full
        let inset = full ? max(7.0,h*0.11) : 4.0
        let inner = w-2*inset
        let inverted = c.isPopupOpen || c.isPressed
        let ink = inverted ? Ink.paper : Ink.black
        let state = !valid ? "Fees" : waiting ? (inner >= 55 ? "Loading" : "Wait") : failed ? "Retry" : (inner >= 55 ? "No price" : "Open")
        let stale = (failed || old) && price != nil
        let size = min(h * (small ? 0.44 : 0.43),inner * (wide ? 0.275 : 0.34))
        let value = price ?? 0
        let digits = inner >= 82 && abs(value) < 100 ? 2 : inner >= (value < 0 ? 49 : 40) && abs(value) < 100 ? 1 : 0
        let label = price == nil ? state : priceText(value,digits: digits)
        return VStack(spacing: full ? 4 : 1) {
            HStack(alignment: .firstTextBaseline,spacing: wide ? 3 : 0.5) {
                Text(label).font(Ink.font(max(11,size)))
                if price != nil {
                    Text(wide ? "¢/kWh" : "¢").font(Ink.font(wide ? max(11,size*0.46) : max(10,size*0.70))).fixedSize()
                }
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            .frame(width: inner)
            HStack(spacing: 3) {
                if stale && !small {
                    Image(systemName: "clock").font(.system(size: max(10,h*0.2),weight: .bold))
                }
                BatteryBar(level: price.map { plan.level($0) }, ink: stale ? Ink.red : ink)
            }.frame(width: inner,height: max(6,h*(small ? 0.225 : 0.26)))
        }
        .foregroundStyle(ink)
        .frame(width: w,height: h)
        .background(inverted ? Ink.black : c.isHovered ? Color.white : Ink.paper)
        .clipShape(RoundedRectangle(cornerRadius: h*0.18))
        .overlay(RoundedRectangle(cornerRadius: h*0.18).strokeBorder(stale || c.isHovered || inverted ? Ink.red : .clear,lineWidth: 2))
        .scaleEffect(c.isPressed ? 0.93 : 1)
        .tileValue(price.map { priceText($0) + " cents per kilowatt-hour" + (stale ? ", cached" : "") } ?? state)
    }
}
