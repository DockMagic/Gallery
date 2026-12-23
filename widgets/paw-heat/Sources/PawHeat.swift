import DockMagicKit
import SwiftUI

struct PawHeat: DockWidget {
    let id = "paw-heat"
    let name = "Paw Heat"
    let symbol = "pawprint.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 3600 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Evening","Night","Saved forecast","Edit town"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 500,height: 622)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View {
        TileHost(c:c)
    }
    func popup(_ c: PopupContext) -> some View {
        PopupHost(c:c)
    }
}

extension Walk {
    func scene(showCache: Bool = false) -> Street {
        let hour = old && !showCache && selection == nil ? nil : chosen
        let phase: Double
        if let hour, let forecast {
            phase = forecast.phase(hour, on: forecast.day(hour.date))
        } else { phase = -0.45 }
        return Street(phase:phase, sun:hour?.sun ?? 0,night:hour?.daylight == false,neutral:hour == nil,hot:hour.map(prefs.limits.careful) ?? false)
    }
    func coolerLabel() -> String {
        guard let next, let forecast else { return "No cooler hour found" }
        let day = forecast.calendar.isDate(next.date,inSameDayAs:now) ? "" : "tomorrow "
        return "Cooler " + day + forecast.clock(next.date)
    }

}

struct PawHeatTile: View {
    let c: TileContext
    @ObservedObject var m: Walk
    var hot: Bool { m.current.map(m.prefs.limits.careful) ?? false }
    var status: String? { m.storageIssue && !m.ready ? "Retry" : m.status }
    var accent: Color { status != nil ? .paper : (hot ? .coral : Color(0x90ead4)) }
    var tiny: String {
        switch status {
        case "Loading": return "Wait"
        case "Set town": return "Set"
        case "Old data": return "Old"
        case .some: return "Retry"
        default: return hot ? "Hot?" : "Test"
        }
    }
    func line(_ value: String,_ size: CGFloat,_ color: Color,_ weight: Font.Weight = .bold) -> some View {
        Text(value).font(.system(size:size,weight:weight,design:.rounded)).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(min(1,10/size)).foregroundStyle(color)
    }
    @ViewBuilder func coolerLine(_ width: CGFloat, _ height: CGFloat) -> some View {
        if let next = m.next, let report = m.forecast {
            let time = report.clock(next.date)
            let tomorrow = !report.calendar.isDate(next.date,inSameDayAs:m.now)
            let size = min(15,max(10,height*0.21))
            ViewThatFits(in:.horizontal) {
                if tomorrow {
                    line(m.coolerLabel(),size,.paper,.semibold).fixedSize()
                }
                HStack(spacing:3) {
                    line("Cooler " + time,size,.paper,.semibold)
                    if tomorrow { line("+1",10,.honey,.bold) }
                }.fixedSize()
                line("Cooler " + time + (tomorrow ? " +1" : ""),10,.paper,.semibold).fixedSize()
                line("Cooler " + time.prefix(2) + "h" + (tomorrow ? " +1" : ""),10,.paper,.semibold).fixedSize()
                line((tomorrow ? "Tmrw " : "At ") + time,10,.paper,.semibold)
            }
        } else {
            line(width >= 124 ? m.coolerLabel() : "None cooler",min(15,max(10,height*0.21)),.paper,.semibold)
        }
    }
    func caption(_ width: CGFloat,_ height: CGFloat,_ wide: Bool) -> some View {
        let full = height >= 53 && wide
        let two = height >= 27
        let showNext = status == nil && two && width >= 60
        let title = width >= 64 ? (status ?? (hot ? "Likely hot" : (width >= 112 ? "Heat less likely" : "Less heat"))) :
            (width >= 46 ? (status ?? (hot ? "Hot?" : "Test")) : tiny)
        let size = status != nil ? min(14,max(10,height*0.34)) : min(26,max(11,min(width*(width < 60 ? 0.36 : 0.248),height*0.46)))
        return VStack(alignment:wide ? .leading : .center,spacing:0) {
            if full || (status != nil && two && width > 53) {
                line("Paw Heat",min(14,height*0.19),.mist,.semibold)
            }
            HStack(spacing:2) {
                if title == "Test" && width >= 40 {
                    Image(systemName:"hand.raised.fill")
                        .font(.system(size:10,weight:.medium)).foregroundStyle(accent)
                }
                line(title,size,accent,.heavy)
            }
            if width >= 130 && height >= 90 && status == nil, let current = m.current {
                line("Air " + current.temperature,14,.mist,.semibold)
            }
            if showNext {
                coolerLine(width,height)
            }
        }.frame(width:width,height:height,alignment:wide ? .leading : .center)
    }
    var body: some View {
        let w = c.size.width, h = c.size.height
        let wide = w/h > 1.7
        let sideFull = !wide && h >= 48 && w >= 66 && status == nil
        let typeH = sideFull ? min(max(h*0.49,27),43) : min(h*0.48,18)
        let tomorrow = m.next.map { m.forecast?.calendar.isDate($0.date,inSameDayAs:m.now) == false } ?? false
        let words = min(w*(tomorrow && w >= 140 ? 0.62 : 0.54),149)
        let shape = RoundedRectangle(cornerRadius:min(13,h*0.19),style:.continuous)
        Group {
            if wide {
                HStack(spacing:0) {
                    m.scene().frame(width:w-words,height:h)
                    caption(words-9,h,true).padding(.leading,5).padding(.trailing,4)
                }
            } else {
                VStack(spacing:0) {
                    m.scene().frame(width:w,height:h-typeH)
                    caption(w-6,typeH,false)
                }
            }
        }
        .frame(width:w,height:h)
        .background(status == nil && hot ? Color(0x432532) : .harbor)
        .clipShape(shape)
        .overlay(shape.fill(c.isPressed ? Color.black.opacity(0.23) : .clear))
        .overlay(shape.strokeBorder(c.isPopupOpen ? Color.honey : Color.paper.opacity(c.isHovered ? 0.92 : 0.18),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 0.8))
        .tileValue(status ?? ((hot ? "Pavement likely hot. " : "Heat less likely. ") + m.coolerLabel()))
        .task { await m.load() }
        .onChange(of:c.dockVisible) { _, visible in if visible { m.clockChanged() } }
        .onChange(of:c.isPopupOpen) { _, open in if !open { m.selection = nil } }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemClockDidChange)) { _ in m.clockChanged() }
        .task(id:m.boundary) {
            // Only wake at the next forecast boundary, even with automatic requests off.
            guard !c.isPreview, let end = m.boundary else { return }
            let wait = max(0,end.timeIntervalSinceNow)
            try? await Task.sleep(for:.seconds(wait + 0.1))
            if !Task.isCancelled { m.clockChanged() }
        }
    }
}
struct TileHost: View {
    let c: TileContext
    var body: some View { PawHeatTile(c:c,m:c.isPreview ? Walk.preview(c.previewState,c.previewExample) : .shared) }
}
struct PopupHost: View {
    let c: PopupContext
    var body: some View { PawHeatPopup(c:c,m:c.isPreview ? Walk.preview(c.previewState,c.previewExample) : .shared) }
}
