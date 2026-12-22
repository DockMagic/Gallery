import DockMagicKit
import SwiftUI

struct LiftoffBoard: DockWidget {
    let id = "liftoff-board"
    let name = "Liftoff Board"
    let symbol = "timer"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var refreshInterval:TimeInterval? { 3600 }
    var popupSizing:PopupSizing {
        PopupSizing(preferred:.init(width:460,height:562), min:.init(width:416,height:448), max:.init(width:540,height:668))
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Final hour","Liftoff","Pinned","Awaiting time","Cached"] }
    func tile(_ c:TileContext) -> some View { BoardTile(c:c) }
    func popup(_ c:PopupContext) -> some View { BoardPopup(c:c) }
}

struct Reading {
    let schedule:Schedule
    let choices:Choices
    let now:Date
    let loading:Bool
    let target:Flight?
    let interval:Double?
    let count:Countdown?
    var pinned:Bool { target != nil && target?.id == choices.pin }
    var stale:Bool { schedule.updated.map { now.timeIntervalSince($0) >= 3900 || (!loading && schedule.error != nil) } ?? false }
    var light:Color { stale || target?.firm != true ? amber : signal }
    var offline:String { loading ? "SYNC" : schedule.error == nil ? "IDLE" : "OFF" }
    var vent:Bool { if let interval { return interval > 0 && interval < 3600 }; return false }
    var lift:Double? { if let interval, interval <= 0 { return -interval }; return nil }
    @MainActor
    init(_ model:BoardModel, at date:Date, preview:Bool, state:PreviewState?, example:String?) {
        var feed = model.schedule, saved = model.choices, busy = model.loading || (model.schedule.attempted == nil && model.schedule.error == nil)
        let time = preview ? Date(timeIntervalSince1970:1797962372) : date
        if preview {
            saved = Choices()
            busy = state == .loading
            feed = Schedule(updated:time.addingTimeInterval(-480))
            if state == .failed {
                feed.error = "Schedule unavailable"
                feed.updated = nil
            } else if !busy && state != .empty {
                let delta:Double = example == "Final hour" ? 947 : example == "Liftoff" ? -1.32 : 11548
                feed.flights = [
                    Flight(id:"1",rocket:"Atlas V",site:"Cape Canaveral, Florida",brief:"Deploying a weather satellite · Geostationary transfer orbit",status:"GO",precision:"MIN",net:time.addingTimeInterval(delta)),
                    Flight(id:"2",rocket:"Electron",site:"Mahia Peninsula, New Zealand",brief:"Testing cryogenic fuel storage · Low Earth orbit",status:"TBC",precision:"MIN",net:time.addingTimeInterval(209305)),
                    Flight(id:"3",rocket:"Long March 2C",site:"Jiuquan Satellite Launch Center, China",brief:"Observing Earth from space · Sun-synchronous orbit",status:"GO",precision:"HR",net:time.addingTimeInterval(308020)),
                    Flight(id:"4",rocket:"Vega-C",site:"Guiana Space Centre, French Guiana",brief:"Satellite communications mission · Polar orbit",status:"TBD",precision:"DAY",net:time.addingTimeInterval(550000))
                ]
                if example == "Pinned" { saved.pin = "2" }
                if example == "Awaiting time" { saved.pin = "4" }
                if example == "Cached" {
                    feed.updated = time.addingTimeInterval(-8100)
                    feed.error = "Offline"
                }
                saved.alerts["2"] = time.addingTimeInterval(208705)
            }
        }
        schedule = feed
        choices = saved
        now = time
        loading = busy
        let active = feed.target(time,pin:saved.pin)
        target = active
        interval = active?.timed == true ? active?.net.timeIntervalSince(time) : nil
        count = interval.map(Countdown.init)
    }
}

struct TileClock:TimelineSchedule {
    let feed:Schedule
    let pin:String?
    func entries(from startDate:Date, mode:TimelineScheduleMode) -> AnySequence<Date> {
        AnySequence(sequence(first:startDate) { feed.nextTick(after:$0,pin:pin) })
    }
}

struct BoardTile: View {
    let c:TileContext
    @ObservedObject private var model = BoardModel.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        Group {
            if c.isPreview || !c.dockVisible {
                face(at:Date())
            } else {
                TimelineView(TileClock(feed:model.schedule,pin:model.choices.pin)) { _ in face(at:Date()) }
                    .id((model.schedule.updated?.description ?? "") + (model.choices.pin ?? ""))
            }
        }.dmRefresh { if !c.isPreview { await model.load() } }
    }
    func face(at date:Date) -> some View {
        let r = Reading(model,at:date,preview:c.isPreview,state:c.previewState,example:c.previewExample)
        let w = c.size.width, h = c.size.height
        let tiny = c.tier == .glyph || w < 50 || h < 32
        let side = c.edge != .bottom
        let compact = !side && !tiny && (c.tier == .compact || h < 44)
        let margin = max(2,min(w,h)*0.067)
        let p = w * (compact ? 0.25 : side ? 0.32 : 0.31)
        let available = w-p-3*margin
        let digits = (tiny || (side && w < 69)) ? r.count?.tiny : r.count?.short
        let label = digits ?? r.target?.label ?? r.offline
        let units = (r.count?.seconds ?? 0) >= 3600 ? "HR MIN" : "MIN SEC"
        let heading = r.stale ? "CACHED" : r.target?.shortName ?? "PAD"
        let caption = r.lift != nil ? "T ZERO" : label.contains(":") ? units : r.pinned ? "PINNED" : r.target?.label ?? "DATA"
        let narrow = side || compact || tiny
        // Reserve the prefix and flap strip as one line, including the narrow colon.
        let scale:CGFloat = narrow && label.count >= 3 ? 0.79 : 1
        let strip = (CGFloat(label.count)*0.714 - 0.054 - (label.contains(":") ? 0.52 : 0)) * scale
        let prefix:CGFloat = narrow ? 0.53 : 0.7
        let width = strip + (digits == nil ? 0 : prefix * 1.25 + 0.08)
        let dh = min(h*(tiny ? 0.53 : compact ? 0.52 : 0.39),available/width)
        let shape = RoundedRectangle(cornerRadius:min(w,h)*0.17,style:.continuous)
        return HStack(spacing:margin) {
            Group {
                if !c.isPreview && c.dockVisible && !reduced && (r.vent || r.lift != nil) {
                    DMAnimation(c,fps:r.vent ? 8 : 20) { phase in
                        let elapsed = r.target.map { Date().timeIntervalSince($0.net) } ?? 0
                        PadScene(phase:phase,steam:r.vent,lift:r.lift != nil ? elapsed : nil)
                    }
                } else { PadScene(phase:0.6,steam:r.vent,lift:r.lift) }
            }.frame(width:p,height:h-2*margin).clipShape(RoundedRectangle(cornerRadius:margin*2))
            VStack(spacing:h*0.04) {
                if !compact && narrow {
                    Lamp(color:r.light,size:h*0.15)
                } else if !narrow {
                    HStack(spacing:3) {
                        Lamp(color:r.light,size:h*0.127)
                        Text(heading)
                            .font(.system(size:h*0.195,weight:.bold,design:.monospaced))
                            .foregroundStyle(ivory).minimumScaleFactor(0.68).lineLimit(1)
                    }.frame(maxWidth:available)
                }
                HStack(spacing:dh*0.06) {
                    if digits != nil {
                        Text("T−").font(.system(size:dh*prefix,weight:.bold,design:.monospaced)).fixedSize().foregroundStyle(amber)
                    }
                    Digits(text:label,h:dh)
                        .scaleEffect(x:scale,y:1)
                        .frame(width:strip*dh)
                }
                if !tiny && (compact || h >= 44) {
                    HStack(spacing:3) {
                        if compact { Lamp(color:r.light,size:h*0.13) }
                        Text(r.stale && narrow ? "CACHED" : caption)
                            .font(.system(size:min(h*0.155,available/5),weight:.bold,design:.monospaced))
                            .tracking(0.45).foregroundStyle(Color(0xb0ccbf)).lineLimit(1)
                    }
                }
            }.frame(width:available,height:h-2*margin)
        }
        .frame(width:w-0.5*margin,height:h-0.5*margin)
        .background(LinearGradient(colors:[Color(0x233c3e),Color(0x0c181c)],startPoint:.top,endPoint:.bottom),in:shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? amber : c.isHovered ? ivory : Color(0x668181),lineWidth:c.isPopupOpen ? 2 : 1))
        .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.08 : 0)
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .frame(width:w,height:h)
        .tileValue("\(r.target?.rocket ?? "Launch schedule") \(label)")
    }
}
