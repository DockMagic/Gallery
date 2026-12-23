import DockMagicKit
import SwiftUI

struct EpisodeClock: DockWidget {
    let id = "episode-clock"
    let name = "Episode Clock"
    let symbol = "stopwatch"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Timing","Notes","Delete confirmation"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:420,height:544)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View {
        TileHost(c:c)
    }
    func popup(_ c: PopupContext) -> some View {
        PanelHost(c:c)
    }
    @MainActor func model(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> Recorder {
        guard preview else { return .shared }
        let r = Recorder(preview:true)
        if state == .loading { r.loading = true }
        else if state == .failed { r.failed = true }
        else if state != .empty {
            let date = Calendar.current.date(byAdding:.day,value:example == "Notes" ? 0 : -3,to:Date()) ?? Date()
            var e = Entry(date,83)
            e.notes = "Quiet afterward"
            e.place = "Garden"
            r.book.entries = [e,Entry(date.addingTimeInterval(-90000),47)]
            if example == "Timing" { r.book.active = Date() }
            if example == "Notes" || example == "Delete confirmation" { r.book.editing = e.id }
        }
        return r
    }
}

let ink = Color(red:0.025,green:0.095,blue:0.16)
let ocean = Color(red:0.065,green:0.21,blue:0.29)
let ivory = Color(red:1,green:0.965,blue:0.85)
let gold = Color(red:0.95,green:0.77,blue:0.46)
let brass = LinearGradient(colors:[gold,ivory,Color(red:0.56,green:0.34,blue:0.13),gold,ivory,gold],startPoint:.topLeading,endPoint:.bottomTrailing)
let casePaint = LinearGradient(colors:[ocean,ink],startPoint:.top,endPoint:.bottom)

struct Dial: View {
    let d: CGFloat
    var body: some View {
        ZStack {
            Circle().fill(brass)
            Circle().fill(ink).padding(d*0.062)
            Circle().fill(RadialGradient(colors:[.white,ivory,gold],center:.center,startRadius:0,endRadius:d*0.53)).padding(d*0.079)
            Canvas { ctx,size in
                ctx.translateBy(x:d/2,y:d/2)
                if d >= 44 {
                    var rim = ctx
                    rim.rotate(by:.degrees(45))
                    for _ in 0..<4 {
                        let screw = CGRect(x:-d*0.022,y:-d*0.49,width:d*0.044,height:d*0.044)
                        rim.fill(Path(ellipseIn:screw),with:.color(ink))
                        rim.fill(Path(ellipseIn:screw.insetBy(dx:d*0.006,dy:d*0.006)),with:.color(gold))
                        rim.fill(Path(CGRect(x:-d*0.018,y:-d*0.472,width:d*0.036,height:d*0.008)),with:.color(ink))
                        rim.rotate(by:.degrees(90))
                    }
                }
                for i in 0..<60 {
                    let major = i%5 == 0
                    if major || d > 46 {
                        let w = major ? max(1,d*0.014) : max(0.55,d*0.005)
                        ctx.fill(Path(CGRect(x:-w/2,y:-d*0.411,width:w,height:d*(major ? 0.057 : 0.032))),with:.color(ink))
                    }
                    if major && d >= 106 {
                        var label = ctx
                        label.translateBy(x:0,y:-d*0.294)
                        label.rotate(by:.degrees(Double(-6*i)))
                        label.draw(Text(i == 0 ? "60" : "\(i)").font(.system(size:max(10,d*0.077),weight:.bold,design:.serif)).foregroundColor(ink),at:.zero)
                    }
                    ctx.rotate(by:.degrees(6))
                }
            }
            Circle().stroke(ink.opacity(0.4),lineWidth:0.6).padding(d*0.28)
        }.frame(width:d,height:d)
    }
}
struct Needle: View {
    let d:CGFloat
    let seconds:Double
    var body: some View {
        ZStack {
            Capsule().fill(ink).frame(width:max(1.7,d*0.022),height:d*(d >= 106 ? 0.34 : 0.5)).offset(y:-d*(d >= 106 ? 0.06 : 0.14))
            if d >= 106 { Capsule().fill(ink).frame(width:d*0.026,height:d*0.07).offset(y:-d*0.38) }
            Circle().stroke(ink,lineWidth:max(1,d*0.02)).frame(width:d*0.09).offset(y:d*0.12)
            Circle().fill(ink).frame(width:d*0.115)
            Circle().fill(brass).frame(width:d*0.072)
            Circle().fill(Color(red:0.73,green:0.18,blue:0.08)).frame(width:max(2,d*0.04))
        }.frame(width:d,height:d).rotationEffect(.degrees(seconds.truncatingRemainder(dividingBy:60)*6))
    }
}
struct Instrument: View {
    let d: CGFloat
    let seconds: Double
    let minutes: Double?
    var body: some View {
        ZStack {
            Needle(d:d,seconds:seconds)
            if d >= 48, let minutes {
                let large = d >= 106
                HStack(spacing:2) {
                    Text(minuteReading(minutes)).monospacedDigit()
                    if large { Text("MIN").font(.system(size:10,weight:.medium)) }
                }
                .font(.system(size:max(10,d*0.09),weight:.bold,design:.serif))
                .foregroundStyle(ivory)
                .padding(.horizontal,large ? 4 : 2)
                .background(ink,in:RoundedRectangle(cornerRadius:3))
                .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(gold,lineWidth:1))
                .offset(y:d*(large ? 0.149 : 0.21))
                .accessibilityLabel(minuteReading(minutes) + " minutes")
            }
        }.frame(width:d,height:d)
    }
}
extension Recorder {
    func since(compact:Bool) -> String {
        if unsaved { return "Unsaved" }
        guard let n = book.days(Date()) else { return compact ? "No log" : "No episodes" }
        return compact ? "\(n) d since" : days + " since"
    }
    var running:Bool { book.active != nil }
    var status:String? { loading ? "Loading" : failed ? "Retry" : clockError ? "Check clock" : nil }
    var action:String { running ? "Stop" : "Start" }
    var days:String {
        guard let n = book.days(Date()) else { return "No episodes" }
        return n == 1 ? "1 day" : "\(n) days"
    }
}

struct Face: View {
    let c:TileContext
    @ObservedObject var r:Recorder
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var seconds:Double { c.isPreview ? 83 : r.elapsed }
    func dial(_ d:CGFloat) -> some View {
        Dial(d:d).overlay {
            if r.running && !r.clockError {
                DMAnimation(c,fps:10) { _ in
                    let value = seconds
                    Instrument(d:d,seconds:value,minutes:reduceMotion ? nil : value)
                }
            } else if let glide = r.parking, !reduceMotion {
                DMAnimation(c,fps:24) { _ in Instrument(d:d,seconds:glide.position,minutes:0) }
            } else { Instrument(d:d,seconds:0,minutes:0) }
        }
    }
    var body: some View {
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let d = min(h-4,w*0.38)
        ZStack {
            RoundedRectangle(cornerRadius:h*0.19).fill(casePaint)
            if side && !full {
                if tiny {
                    if r.running {
                        VStack(spacing:0) {
                            dial(h*0.43)
                            time(max(11,h*0.37))
                        }
                    } else { dial(min(h,w)-3) }
                } else {
                    VStack(spacing:1) {
                        if r.running {
                            HStack(spacing:1) {
                                dial(h*0.38)
                                time(max(10,h*0.31))
                            }
                        } else if r.status == nil {
                            HStack(spacing:1) {
                                dial(h*0.41)
                                Text(r.since(compact:true)).font(.system(size:max(10,h*0.24),weight:.semibold)).fontWidth(.compressed)
                            }.padding(.horizontal,2)
                        } else { dial(h*0.41) }
                        control(h*0.45)
                    }
                }
            } else if side {
                VStack(spacing:1) {
                    HStack(spacing:3) {
                        dial(min(h*0.35,w*0.32))
                        Text("Episode").font(.system(size:max(10,w*0.13),weight:.bold))
                    }
                    if r.running { time(h*0.248) }
                    else if r.status == nil { Text(r.since(compact:false)).font(.system(size:max(11,h*0.19),weight:.bold)).padding(.horizontal,5) }
                    control(h*0.29)
                }
            } else {
                HStack(spacing:3) {
                    dial(d)
                    VStack(spacing:1) {
                        if full { Text("Episode Clock").font(.system(size:h*0.18,weight:.semibold,design:.serif)) }
                        if r.running { time(h*(full ? 0.29 : 0.36)) }
                        else if !tiny && r.status == nil { Text(r.since(compact:!full)).font(.system(size:h*(full ? 0.26 : 0.345),weight:.bold)) }
                        if !tiny { control(max(16,h*0.32)) }
                        else if !r.running { Text(r.status ?? "Start").font(.system(size:11,weight:.bold)) }
                    }.frame(maxWidth:.infinity)
                }.padding(.horizontal,4)
            }
        }.foregroundStyle(ivory).lineLimit(1).minimumScaleFactor(0.65)
        .overlay(RoundedRectangle(cornerRadius:h*0.19).strokeBorder(c.isPopupOpen ? .white : gold,lineWidth:c.isPopupOpen ? 2.5 : 1))
        .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.1 : 0)
        .tileValue(r.status ?? (r.running ? elapsedText(seconds) : r.since(compact:false)))
    }
    func time(_ size:CGFloat) -> some View {
        Group {
            if reduceMotion && !c.isPreview {
                // The system timer text keeps counting when DockMagic suspends animation.
                Text(timerInterval: Date().addingTimeInterval(-seconds)...Date.distantFuture, countsDown: false)
            } else {
                DMAnimation(c, fps: 1) { _ in
                    Text(elapsedText(seconds))
                }
            }
        }.font(.system(size:size,weight:.bold)).monospacedDigit()
    }
    @ViewBuilder func control(_ height:CGFloat) -> some View {
        if let s = r.status { Text(s).font(.system(size:11,weight:.medium)) }
        else {
            Text(r.action).font(.system(size:max(11,height*0.76),weight:.bold))
                .frame(maxWidth:.infinity).frame(height:height).foregroundStyle(ink)
                .background(gold,in:Capsule()).tileAction(r.action.lowercased(),label:r.action + " episode timer").padding(.horizontal,4)
        }
    }
}
struct TileHost: View {
    let c:TileContext
    var body:some View { Face(c:c,r:EpisodeClock().model(c.isPreview,c.previewState,c.previewExample)) }
}
struct PanelHost: View {
    let c:PopupContext
    var body:some View { Panel(c:c,r:EpisodeClock().model(c.isPreview,c.previewState,c.previewExample)) }
}
