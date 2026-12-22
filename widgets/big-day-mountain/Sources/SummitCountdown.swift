import SwiftUI
import DockMagicKit

struct SummitCountdown: DockWidget {
    let id = "summit-countdown"
    let name = "Summit Countdown"
    let symbol = "mountain.2.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading] }
    var previewExamples:[String] { ["Summit","Editor"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:500,height:520)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { Face(c:c) }
    func popup(_ c:PopupContext) -> some View { Panel(c:c) }
}

struct Face:View {
    let c:TileContext
    @ObservedObject var store = Store.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { time in
            let day = Day(time.date)
            let plan = c.isPreview ? Plans.sample(c.previewState,c.previewExample) : store.plan
            let waiting = c.isPreview ? c.previewState == .loading : !store.ready
            let peak = plan.range(day).first
            let n = day.until(peak?.end ?? day)
            let w = c.size.width
            let h = c.size.height
            let wide = w > h*1.7
            let full = h >= 50
            let tiny = h < 36
            let title = peak?.name ?? (waiting ? "Summit Countdown":"First climb")
            let word = peak == nil ? (waiting ? (store.error.isEmpty ? "Loading":"Retry") : "Add") : n == 0 ? "Today" : String(abs(n))
            let unit = peak == nil ? (waiting ? "events":"event") : (abs(n)==1 ? "day":"days") + (n<0 ? " ago":wide && h>=36 ? " left":"")
            let art = wide || (full && !waiting)
            let shape = RoundedRectangle(cornerRadius:min(13,h*0.22))
            HStack(spacing:0) {
                if art {
                    ZStack {
                        Horizon()
                        DMAnimation(c,fps:4) { Clouds(seconds:$0) }
                        Mountain(peak:peak ?? Peak(),day:day,small:true,empty:peak==nil).padding(.top,max(2,15-h*0.18))
                    }.frame(width:wide ? h*1.07:w*0.39,height:h-4).clipped()
                }
                VStack(spacing:0) {
                    if tiny && !wide && waiting {
                        Image(systemName:"sunrise.fill").font(.system(size:13))
                    } else if tiny && !wide && w >= 46 && n != 0 {
                        VStack(spacing:-1) {
                            Text(String(abs(n))).font(.system(size:13,weight:.bold,design:.rounded))
                            Text(unit).font(.system(size:10))
                        }
                    } else {
                    if wide && full {
                        Text(title).font(.system(size:max(10,min(15,h*0.18)),weight:.semibold))
                    }
                    Text(word).font(.system(size:max(13,h*(wide && full ? 0.38:0.43)),weight:.bold,design:.rounded)).monospacedDigit()
                        .minimumScaleFactor(0.55)
                    if (!tiny || wide) && n != 0 || (peak==nil && !tiny && !waiting) {
                        Text(unit).font(.system(size:max(10,min(14,h*0.2)),weight:.medium))
                    }
                }
                }.lineLimit(1).foregroundStyle(ink).padding(.horizontal,3).frame(maxWidth:.infinity)
            }
            .frame(width:w-4,height:h-4).background(cream).clipShape(shape)
            .overlay(shape.strokeBorder(c.isPopupOpen ? Color(0xff854e):.white.opacity(c.isHovered ? 1:0.22),lineWidth:c.isHovered || c.isPopupOpen ? 2:1))
            .brightness(c.isPressed ? -0.18:c.isHovered ? 0.055:0)
            .scaleEffect(c.isPressed ? 0.94:1)
            .tileValue(peak.map{$0.name+" "+$0.status(day)} ?? word)
            .onChange(of:day) { _,_ in if !c.isPreview { store.sync() } }
        }
        .task { if !c.isPreview { await store.load() } }
    }
}
