import DockMagicKit
import SwiftUI

struct HeatFlag: DockWidget {
    let id = "heat-flag"
    let name = "Heat Flag"
    let symbol = "flag.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Today", "Reading time", "Below caution", "Extreme caution", "Edit reading"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 466, height: 564)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { HeatFlagTile(c:c) }
    func popup(_ c: PopupContext) -> some View { HeatFlagPopup(c:c) }
}

struct Face {
    var phase: Phase
    var book: Archive
    var issue: Bool = false
    var latest: Reading? { book.rows.first }
    var status: String {
        switch phase {
        case .ready: return issue ? "Unsaved" : "No readings"
        case .loading: return "Loading log"
        case .failed: return "Log unavailable"
        }
    }
    var prompt: String {
        switch phase {
        case .ready: "Add"
        case .loading: "Wait"
        case .failed: "Retry"
        }
    }
    @MainActor init(_ preview: Bool, _ state: PreviewState?, _ example: String?, _ log: HeatLog) {
        if !preview {
            phase = log.phase
            book = log.book
            issue = log.writeIssue != nil
            return
        }
        phase = state == .failed ? .failed : state == .loading ? .loading : .ready
        book = Archive()
        guard phase == .ready, state != .empty else { return }
        let now = Date()
        let base = Days.calendar.startOfDay(for:Days.calendar.date(byAdding:.day,value:-1,to:now) ?? now)
        let values: (Double,Double) = switch example {
        case "Below caution": (72,50)
        case "Reading time": (96,50)
        case "Extreme caution": (90,50)
        default: (96,70)
        }
        book.rows = [Reading(date:base.addingTimeInterval(45720),air:values.0,unit:.fahrenheit,humidity:values.1),
                     Reading(date:base.addingTimeInterval(38100),air:89,unit:.fahrenheit,humidity:54),
                     Reading(date:base.addingTimeInterval(30180),air:28,unit:.celsius,humidity:65)]
        if example == "Today" {
            book.rows = [Reading(date:now,air:82,unit:.fahrenheit,humidity:50)]
        }
        if example == "Edit reading", let row = book.rows.last { book.draft = Draft(row) }
    }
}

struct HeatFlagTile: View {
    let c: TileContext
    @ObservedObject private var model = HeatLog.shared
    @State private var now = Date()
    var body: some View {
        let f = Face(c.isPreview,c.previewState,c.previewExample,model)
        let w = c.size.width, h = c.size.height
        let bottom = c.edge == .bottom
        let r = f.latest
        let band = r?.band
        let title = f.issue ? "Unsaved" : band?.rawValue ?? (w < 128 && f.phase == .failed ? "Log error" : f.status)
        let date = r.flatMap { Days.oldStamp($0.date,now:now) }
        let stripe: CGFloat = h >= 51 ? max(6,h*0.135) : h >= 37 && bottom ? 4 : 0
        let stamp = date ?? r.map { Days.format($0.date,"HH:mm") } ?? ""
        ZStack {
            SitePlate(active:c.isHovered,pressed:c.isPressed,open:c.isPopupOpen,stripe:stripe)
            if bottom {
                let big = h >= 53 && w >= 135
                let long = title.count > 8
                let trim: CGFloat = min(13,max(4,h*0.12))
                let flagW = w * (h > 80 ? 0.505 : (h < 37 ? 0.49 : 0.46))
                let available = h-stripe
                HStack(spacing:h > 80 ? 7 : 2) {
                    Pennant(reading:r,prompt:f.prompt,fontSize:r == nil ? max(10,h*0.27) : h*0.48,
                            travel:0.4*h,preview:c.isPreview,now:now)
                        .frame(width:flagW,height:available-5)
                    VStack(alignment:.leading,spacing:h > 72 ? 2 : 0) {
                        Text(date.map { big ? "Heat · " + $0 : $0 } ?? (big ? "HEAT INDEX" : "Heat"))
                            .font(.system(size:max(10,h*0.16),weight:.heavy).width(big ? .condensed : .compressed))
                            .lineLimit(1).minimumScaleFactor(0.94)
                            .frame(height:max(9.5,h*0.18))
                        if long && h < 45 {
                            ForEach(title.components(separatedBy:" "),id:\.self) { word in
                                Text(word).lineLimit(1).minimumScaleFactor(0.92).frame(height:9.5)
                            }.font(.system(size:10,weight:.black).width(.compressed))
                        } else {
                            Text(title)
                                .font(.system(size:max(10,h*(long ? 0.215 : 0.25)),weight:.black).width(big ? .condensed : .compressed))
                                .lineLimit(2).minimumScaleFactor(0.9)
                        }
                        if let r, h > 80 || (big && !long) {
                            Text("At " + Days.format(r.date,"HH:mm"))
                                .font(.sign(max(10,h*0.15),.bold))
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,trim).padding(.top,stripe)
            } else {
                let big = h >= 58
                let mid = h >= 45
                let label = max(10,h*0.155)
                let padding: CGFloat = h < 28 ? 1 : 2
                let foot: CGFloat = mid ? max(10,h*0.18) : 0
                let head: CGFloat = h < 28 ? 9 : max(10,h*0.18)
                VStack(spacing:0) {
                    HStack(spacing:1) {
                        Text(date.map { mid ? "Heat · " + $0 : $0 } ?? (big ? "HEAT INDEX" : "Heat"))
                            .lineLimit(1).minimumScaleFactor(0.92)
                        if !mid && band?.urgent == true {
                            Text(band == .extreme ? "!!" : "!").fixedSize()
                        }
                    }
                    .font(.system(size:label,weight:.heavy).width(mid ? .condensed : .compressed))
                    .frame(width:w < 46 ? 40 : w-8,height:head)
                    .scaleEffect(x:w < 46 ? 0.68 : 1,y:1)
                    .frame(width:w-padding*2,height:head)
                    Pennant(reading:r,prompt:f.prompt,fontSize:r == nil ? max(10,h*0.23) : max(12,h*0.36),
                            travel:0.4*h,preview:c.isPreview,now:now)
                        .frame(width:w-padding*2-(w < 46 ? 5 : 2),height:max(10,h-stripe-head-foot-padding*2))
                    if mid {
                        let room = w - 2 * max(6,h*0.13)
                        let fit = title.count > 11 ? min(1,room/(label*6.65)) : 1
                        Text(title).font(.system(size:label,weight:.heavy).width(title.count > 8 ? .compressed : .condensed))
                            .lineLimit(1).minimumScaleFactor(0.94)
                            .frame(width:room/fit,height:foot)
                            .scaleEffect(x:fit,y:1)
                            .frame(width:room,height:foot)
                    }
                }.padding(.horizontal,padding).padding(.top,stripe)
            }
        }
        .foregroundStyle(Color.ink)
        .frame(width:w,height:h)
        .tileValue("Heat index " + (r?.display ?? "") + " " + title + " " + stamp)
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in now = Date() }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in now = Date() }
        .onChange(of:c.dockVisible) { _, visible in if visible { now = Date() } }
    }
}
