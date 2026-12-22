import DockMagicKit
import SwiftUI

struct CronGears: DockWidget {
    let id = "cron-gears"
    let name = "Cron Gears"
    let symbol = "gearshape.2"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 564, height: 652)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Saved schedules","Invalid day","Minute choices"] }
    func tile(_ c: TileContext) -> some View { CronGearsTile(c:c) }
    func popup(_ c: PopupContext) -> some View { CronGearsPopup(c:c) }
}

func displayFace(_ preview: Bool, _ state: PreviewState?, _ live: Face) -> Face {
    if !preview { return live }
    if state == .loading { return .loading }
    if state == .failed { return .failed }
    return .ready
}

let minuteTicks = PeriodicTimelineSchedule(from: Date(timeIntervalSince1970:floor(Date().timeIntervalSince1970/60)*60), by:60)

struct CronGearsTile: View {
    let c: TileContext
    @ObservedObject private var model = Mechanism.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var engaged: Bool { c.isHovered || c.isPopupOpen }
    var body: some View {
        let face = displayFace(c.isPreview,c.previewState,model.face)
        let book = c.isPreview ? (c.previewState == .empty ? Journal() : Demo.book) : model.book
        let h = c.size.height, w = c.size.width
        let frame = RoundedRectangle(cornerRadius: min(h,w)*0.22,style:.continuous)
        ZStack {
            frame.fill(enamel)
            frame.fill(Color.peach.opacity(c.isPressed ? 0.26 : c.isPopupOpen ? 0.14 : c.isHovered ? 0.09 : 0))
            frame.strokeBorder(metal,lineWidth:engaged ? 2 : 1.1)
            if c.isPopupOpen { frame.strokeBorder(Color.patina,lineWidth:1.6) }
            if face == .ready, let e = book.pin, let schedule = try? Schedule(e.expression) {
                if c.isPreview {
                    readout(Countdown(1440),name:e.name)
                } else {
                    TimelineView(minuteTicks) { tick in
                        let now = max(tick.date,Date())
                        if let due = schedule.next(after:now,count:1).first {
                            if due.timeIntervalSince(now) <= 60 && c.dockVisible {
                                TimelineView(.periodic(from:.now,by:1)) { sec in
                                    readout(Countdown(due.timeIntervalSince(sec.date)),name:e.name)
                                }
                            } else {
                                readout(Countdown(due.timeIntervalSince(now)),name:e.name)
                            }
                        }
                    }
                }
            } else {
                idle(face,hasSaved: !book.saved.isEmpty)
            }
        }
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .animation(reduce ? nil : .easeOut(duration:0.19),value:engaged)
        .animation(reduce ? nil : .easeOut(duration:0.1),value:c.isPressed)
    }

    func gears(_ side: CGFloat) -> some View {
        GearPair(engaged:engaged).frame(width:side,height:side)
    }
    func idle(_ face: Face, hasSaved: Bool) -> some View {
        let h = c.size.height, w = c.size.width
        let title = face == .loading ? "Loading" : face == .failed ? "Retry" : hasSaved ? "Pin" : "Cron"
        let hint = face == .loading ? "Loading schedules" : face == .failed ? "Open to retry" : hasSaved ? "Schedule" : "Set up"
        return Group {
            if w < 44 || h < 28 || (face == .loading && w < 58) {
                gears(min(w,h)-8)
            } else if w >= 95 && h >= 48 {
                HStack(spacing:4) {
                    gears(min(h*0.75,w*(face == .loading ? 0.28 : 0.36)))
                    VStack(spacing:0) {
                        Text(title).font(.system(size:min(face == .loading ? 13 : 24,h*0.35),weight:.bold,design:.serif))
                            .minimumScaleFactor(0.78)
                        if face == .ready {
                            Text(hint).font(.system(size:11,weight:.medium)).foregroundStyle(Color.patina)
                        }
                    }
                }.padding(.horizontal,5)
            } else if w >= 64 && h >= 51 {
                VStack(spacing:2) {
                    gears(h*0.46)
                    Text(face == .ready ? (hasSaved ? "Pin one" : "Set up") : title)
                        .font(.system(size:14,weight:.bold,design:.serif))
                }
            } else {
                HStack(spacing:3) {
                    if w >= 65 && face == .ready { gears(min(h*0.65,w*0.30)) }
                    Text(title).font(.system(size:min(15,h*0.38),weight:.bold,design:.serif)).minimumScaleFactor(0.78)
                }.padding(.horizontal,4)
            }
        }.foregroundStyle(Color.cream).lineLimit(1).tileValue(title + " " + hint)
    }

    func readout(_ time: Countdown,name:String) -> some View {
        let w = c.size.width, h = c.size.height
        let wide = w >= 99 && h >= 48
        let large = time.number >= 100
        let digits = String(time.number).count
        let label = time.unit == "hours" && w < 55 ? "hrs" : time.unit
        let narrow = w < 46 || h < 28
        let stack = (h >= 35 && (large || w < 70)) || (!narrow && large && w < 62)
        let dial = wide && (!large || w >= 138)
        let space = w - 10 - (dial ? min(w*0.31,h*0.7)+3 : 0)
        let size = min(h*0.43,space / (Double(digits)*0.65 + (stack ? 0 : label == "hours" ? 1.66 : 1.24)))
        return Group {
            if narrow {
                let n = time.number
                let unit = ["days":"d","hours":"h","min":"m","sec":"s"][time.unit] ?? ""
                let tiny = n > 693 ? "\(Int(ceil(Double(n)/365)))y" : n > 99 ? "\(Int(ceil(Double(n)/7)))w" : "\(n)\(unit)"
                Text(tiny).font(.system(size:min(14,h*0.52),weight:.bold,design:.rounded))
                    .minimumScaleFactor(0.89).padding(.horizontal,4)
            } else {
                HStack(spacing:3) {
                    if dial { gears(min(w*0.31,h*0.7)) }
                    VStack(spacing:0) {
                        if h >= 50 && (!stack || h >= 70) {
                            HStack(spacing:3) {
                                if !wide && w >= 80 && h >= 56 && !large { gears(15) }
                                ViewThatFits(in:.horizontal) {
                                    Text(name).fixedSize()
                                    Text("Next run")
                                }
                            }.font(.system(size:min(!wide ? 12 : 16,h*0.205),weight:.semibold)).foregroundStyle(Color.patina)
                        }
                        if stack {
                            Text(String(time.number)).font(.system(size:min(size,h*0.38),weight:.bold,design:.rounded))
                            Text(label).font(.system(size:10,weight:.semibold)).foregroundStyle(Color.peach)
                        } else {
                            HStack(alignment:.firstTextBaseline,spacing:2) {
                                Text(String(time.number)).font(.system(size:max(13,size),weight:.bold,design:.rounded))
                                Text(label).font(.system(size:max(10,min(size*0.49,space*0.18)),weight:.semibold))
                                    .foregroundStyle(Color.peach)
                            }.fontWidth(space < 53 ? .condensed : .standard)
                        }
                    }.frame(width:space)
                }
            }
        }.lineLimit(1).monospacedDigit().foregroundStyle(Color.cream)
            .tileValue("\(name) in \(time.number) \(time.unit)")
    }
}
