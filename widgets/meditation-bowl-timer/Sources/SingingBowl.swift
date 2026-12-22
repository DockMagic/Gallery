import SwiftUI
import DockMagicKit

struct SingingBowl: DockWidget {
    let id = "singing-bowl"
    let name = "Singing Bowl"
    let symbol = "bell"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Ringing","Paused"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:390,height:396)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { BowlTile(c:c) }
    func popup(_ c: PopupContext) -> some View { BowlPopup(c:c) }
}

func example(_ state: PreviewState, _ label: String?) -> Practice {
    if state == .empty || state == .loading || state == .failed { return Practice() }
    var p = Practice(minutes:15,interval:5,total:245,streak:6,last:Date())
    if label == "Ringing" { p.elapsed = 600; p.start(Date()) }
    if label == "Paused" { p.elapsed = 487 }
    return p
}
let surface = LinearGradient(colors:[pigment(0x39302d),pigment(0x201b20),pigment(0x191619)],startPoint:.topLeading,endPoint:.bottomTrailing)

struct BowlTile: View {
    let c: TileContext
    @ObservedObject var model = Sitting.shared
    var body: some View {
        let p = c.isPreview ? example(c.previewState,c.previewExample) : model.p
        let w = c.size.width, h = c.size.height
        let wide = w/h > 1.65
        let tiny = c.tier == .glyph
        let f = p.elapsed/p.duration
        let mini = tiny && !wide
        let size = mini ? 11 : wide ? min(h*0.36,w*0.135) : min(h*0.34,w*0.25)
        let value = mini ? String((p.remaining+59)/60) : p.active && wide ? p.clock : "\((p.remaining+59)/60) min"
        let shape = RoundedRectangle(cornerRadius:min(15,h*0.24))
        let layout = wide || mini ? AnyLayout(HStackLayout(spacing:0)) : AnyLayout(VStackLayout(spacing:0))
        layout {
            Group {
                ZStack {
                    Altar(fraction:f,small:true)
                    if p.running || model.rippling && !c.isPreview {
                        DMAnimation(c,fps:12) { t in
                            Air(fraction:f,phase:t*1.35,age:c.isPreview ? 1.7 : Date().timeIntervalSince(model.strike))
                        }
                    } else { Air(fraction:f,phase:0,age:10) }
                }
                .frame(width:mini ? w-20 : wide ? w*0.45 : w-4,height:wide || mini ? h-5 : h*0.53)
                .contentShape(Rectangle())
                .tileAction("strike",label:p.action)
            }
            VStack(spacing:0) {
                Text(value).font(.system(size:max(11,size),weight:.semibold,design:.rounded)).monospacedDigit()
                    .minimumScaleFactor(0.8)
                if wide && c.tier == .full {
                    Text(p.running ? "Meditating" : p.active ? "Paused" : "Singing Bowl")
                        .font(.system(size:max(11,size*0.48),weight:.medium)).foregroundStyle(honey)
                }
            }.frame(width:mini ? 15 : wide ? w*0.49 : w-8)
        }
        .foregroundStyle(cream)
        .frame(width:w,height:h)
        .background(surface,in:shape)
        .overlay(shape.fill(honey.opacity(c.isPressed ? 0.25 : c.isHovered ? 0.1 : 0)))
        .overlay(shape.strokeBorder(honey.opacity(c.isPopupOpen ? 1 : p.running ? 0.65 : 0.22),lineWidth:c.isPopupOpen ? 2 : 1))
        .tileValue(value + (mini ? " minutes" : "") + (p.running ? " remaining" : ""))
    }
}

struct BowlPopup: View {
    let c: PopupContext
    @ObservedObject var model = Sitting.shared
    var p: Practice { c.isPreview ? example(c.previewState,c.previewExample) : model.p }
    var failed: Bool { c.isPreview ? c.previewState == .failed : !model.ready && !model.notice.isEmpty }
    var loading: Bool { c.isPreview ? c.previewState == .loading : !model.ready && !failed }
    var status: String {
        if failed { return "Couldn’t load practice" }
        if loading { return "Loading practice" }
        if !c.isPreview && !model.notice.isEmpty { return model.notice }
        return p.running ? "Meditating" : p.active ? "Paused" : "Ready to begin"
    }
    func setting(_ length: Bool) -> some View {
        let n = length ? p.minutes : p.interval
        let low = length ? 1 : 0, high = length ? 60 : p.minutes-1
        return HStack(spacing:10) {
            Image(systemName:length ? "clock" : "bell").foregroundStyle(honey).frame(width:20)
            Text(length ? "Session length" : "Interval bell")
            Spacer()
            adjust(length,-1).disabled(n<=low)
            Text(n == 0 ? "Off" : length ? "\(n) min" : "Every \(n) min")
                .monospacedDigit().frame(width:96)
            adjust(length,1).disabled(n>=high)
        }.frame(height:40).disabled(p.active || failed || loading)
    }
    func adjust(_ length: Bool,_ step: Int) -> some View {
        Button {
            guard ((length ? 1 : 0)...(length ? 60 : model.p.minutes-1)).contains((length ? model.p.minutes : model.p.interval) + step) else { return }
            if length {
                model.p.minutes += step
                if model.p.interval >= model.p.minutes { model.p.interval = 0 }
            } else { model.p.interval += step }
            model.notice = ""
            model.save()
        } label: {
            Image(systemName:step>0 ? "plus" : "minus").frame(width:30,height:30)
                .background(cream.opacity(0.1),in:Circle())
        }.accessibilityLabel((step>0 ? "Increase " : "Decrease ") + (length ? "session length" : "bell interval"))
        .buttonRepeatBehavior(.enabled)
    }
    func stat(_ value:Int,_ title:String)->some View {
        VStack(spacing:2) {
            Text("\(value)").font(.system(size:21,weight:.medium,design:.rounded)).monospacedDigit()
            Text(title).font(.system(size:12)).foregroundStyle(sand)
        }.frame(maxWidth:.infinity)
    }
    var body: some View {
        let f = p.elapsed/p.duration
        VStack(spacing:10) {
            Text("Singing Bowl").font(.system(size:20,weight:.semibold,design:.serif))
                .frame(maxWidth:.infinity,alignment:.leading)
            HStack(spacing:4) {
                Button { model.toggle() } label: {
                    ZStack {
                        Altar(fraction:f,small:false)
                        DMAnimation(c,fps:16) { t in
                            Air(fraction:f,phase:t*1.35,age:c.isPreview ? (p.running ? 1.7 : 10) : Date().timeIntervalSince(model.strike))
                        }
                    }.frame(width:190,height:126).contentShape(Rectangle())
                }.accessibilityLabel(p.action).disabled(failed || loading)
                VStack(spacing:4) {
                    Text(p.clock).font(.system(size:42,weight:.medium,design:.rounded)).monospacedDigit()
                    Text(status).font(.system(size:13)).foregroundStyle(honey)
                }.frame(maxWidth:.infinity)
            }
            VStack(spacing:1) {
                setting(true)
                setting(false)
            }.padding(.horizontal,12).padding(.vertical,5).background(cream.opacity(0.055),in:RoundedRectangle(cornerRadius:14))
            HStack {
                Button {
                    if failed { Task { await model.load() } } else { model.toggle() }
                } label: {
                    Label(failed ? "Retry" : loading ? "Loading" : p.action,systemImage:failed ? "arrow.clockwise" : p.running ? "pause.fill" : "play.fill")
                        .font(.system(size:15,weight:.semibold)).foregroundStyle(pigment(0x321e17))
                        .frame(maxWidth:.infinity).frame(height:42).background(honey,in:Capsule())
                }.disabled(loading).keyboardShortcut(.defaultAction)
                if p.active {
                    Button("Reset") { model.reset() }.frame(width:80,height:42).background(cream.opacity(0.1),in:Capsule())
                }
            }
            TimelineView(.periodic(from:.now,by:60)) { time in
                HStack {
                    stat(p.total,"Total minutes")
                    Rectangle().fill(sand.opacity(0.3)).frame(width:1,height:30)
                    stat(p.days(time.date),"Days in a row")
                }
            }
        }
        .buttonStyle(.plain).font(.system(size:14,weight:.medium)).foregroundStyle(cream)
        .padding(16).frame(width:c.size.width,height:c.size.height).background(surface)
    }
}
