import DockMagicKit
import SwiftUI
import Combine

struct FrostWatch: DockWidget {
    let id = "frost-watch"
    let name = "Frost Watch"
    let symbol = "snowflake"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var refreshInterval:TimeInterval? {10800}
    var popupSizing:PopupSizing {
        let s = CGSize(width:456,height:552)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["All clear","Frost risk","Offline","Offline without data"]}
    func tile(_ c:TileContext)->some View { WatchTile(c:c) }
    func popup(_ c:PopupContext)->some View { WatchPopup(c:c) }
}

struct Outlook {
    var g:Garden
    var now:Date
    var busy:Bool
    var error:String
    var ready:Bool
    var week:[Night?]
    var covers:[Bool] {
        guard let town = g.town else {return []}
        let day = town.night(now)
        return g.plants.map{$0.covered==day}
    }
    var risk:Night? {week.compactMap{$0}.first{$0.risk(g.line)}}
    var shown:Night? {risk ?? week.compactMap{$0}.min{$0.low<$1.low}}
    var partial:Bool {week.contains(nil)}
    var old:Bool { !error.isEmpty || partial || now.timeIntervalSince(g.fetched ?? now)>=21600 }
    var title:String {
        if !ready {return error.isEmpty ? "Loading":"Read error"}
        if g.town==nil {return "Set town"}
        if shown==nil {return busy ? "Loading": error=="Offline" ? "Offline": "No data"}
        if let risk {return risk.hard ? "Hard frost":"Frost risk"}
        return partial ? "Partial":"All clear"
    }
    var when:String {
        guard let n = risk,let t = g.town else {return ""}
        return n.day==t.night(now) ? "Tonight":t.format(n.day,"EEE")
    }
    var tint:Color {risk.map{$0.hard ? coral:gold} ?? (shown==nil || partial ? ice:mint)}
    var key:String {"\(g.town?.name ?? "")-\(shown?.low ?? 101)-\(g.line)"}
    @MainActor init(_ m:Plot,_ preview:Bool,_ state:PreviewState?,_ example:String?) {
        var garden = m.g
        let date = m.now
        busy = m.busy
        ready = m.ready
        error = ready ? m.error:m.storage
        if preview {
            garden = Garden()
            ready = true
            busy = state == .loading
            error = state == .failed ? "Update failed":example?.hasPrefix("Offline")==true ? "Offline":""
            if state != .empty {
                let t = Town(name:"York",latitude:53.96,longitude:-1.08,timezone:"Europe/London",admin1:"England",country:"United Kingdom")
                garden.town = t
                if !busy && state != .failed && example != "Offline without data" {
                    garden.fetched = date.addingTimeInterval(error.isEmpty ? -960:-28800)
                    let lows = example=="All clear" ? [6.0,7,5,4,6,8,9]:example=="Frost risk" ? [5,1,3,6,4,2,1]:[-3.4,0.5,3,6,4,2,1]
                    garden.nights = lows.enumerated().map{Night(day:t.night(date,offset:$0.offset),low:$0.element)}
                    garden.plants = [Plant(name:"Courgettes",covered:t.night(date)),Plant(name:"Runner beans"),Plant(name:"Basil")]
                }
            }
        }
        now = date
        g = garden
        week = garden.week(date)
    }
}
struct Surface:View {
    var radius:CGFloat = 12
    var body:some View {
        let r = RoundedRectangle(cornerRadius:radius,style:.continuous)
        r.fill(LinearGradient(colors:[teal,glass,Color(red:0.025,green:0.105,blue:0.16)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(r.strokeBorder(LinearGradient(colors:[ice.opacity(0.72),teal.opacity(0.3),ice.opacity(0.42)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1.2))
    }
}
struct WatchTile:View {
    let c:TileContext
    @ObservedObject var m = Plot.shared
    var body:some View {
        let o = Outlook(m,c.isPreview,c.previewState,c.previewExample)
        let w = c.size.width,h = c.size.height
        let wide = w>h*1.65
        let full = c.tier == .full

        let sidePic = !wide && h>=64
        let hasRisk = o.risk != nil
        let value = o.risk.map{degrees($0.low)} ?? o.title

        let pic = wide ? h-6 : sidePic ? h*0.38 : min(w*0.34,h-5)
        let radius = min(13,h*0.22)
        ZStack {
            Surface(radius:radius)
            let art = Pane(low:o.shown?.low,line:o.g.line,preview:c.isPreview,covers:o.covers).id(o.key)
            let state = o.old && o.shown != nil ? (o.partial ? "Partial":"Clear") : o.title
            if wide && full {
                HStack(spacing:5) {
                    art.frame(width:pic,height:pic)
                    VStack(alignment:.leading,spacing:1) {
                        Text(o.old && o.shown != nil ? "Saved · " + (o.g.town?.name ?? "") : o.g.town?.name ?? "Frost Watch")
                            .font(.system(size:min(15,h*0.21),weight:.medium)).foregroundStyle(ice)
                        Text(o.title).font(.system(size:min(22,h*(hasRisk ? 0.24:0.29)),weight:.bold)).foregroundStyle(o.tint)
                        if hasRisk {
                            if w>=245 {
                                Text(o.when).font(.system(size:14,weight:.medium)).foregroundStyle(ice)
                                Text(value+"C").font(.system(size:min(33,h*0.29),weight:.bold))
                            } else {
                                Text(o.when + " " + value).font(.system(size:min(22,h*0.32),weight:.bold).width(.condensed)).minimumScaleFactor(0.54)
                            }
                        } else if o.shown != nil {
                            Text(o.partial ? "Missing lows":"Seven nights").font(.system(size:11))
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    if o.shown != nil && w>=245 {
                        VStack(spacing:4) {
                            Image(systemName:hasRisk ? "snowflake":"leaf.fill").foregroundStyle(o.tint)
                            Text(o.g.age(o.now)).font(.system(size:11,weight:.medium))
                        }.frame(width:60)
                    }
                }.padding(.horizontal,6)
            } else if !wide && w<43 {
                VStack(spacing:0) {
                    HStack(spacing:0) {
                        art.frame(width:10,height:10)
                        Text(hasRisk ? (o.old ? "Old":o.when):"Frost")
                            .font(.system(size:10,weight:.medium).width(.compressed)).foregroundStyle(ice)
                    }.frame(height:10)
                    Text(hasRisk ? value : (o.shown != nil ? (o.old ? "Old":"Clear") : o.busy ? "Wait":o.g.town==nil ? "Set up":"Error"))
                        .font(.system(size:11,weight:.bold).width(.condensed)).foregroundStyle(o.tint).minimumScaleFactor(0.6)
                }.padding(.horizontal,2)
            } else {
                let layout = sidePic ? AnyLayout(VStackLayout(spacing:0)):AnyLayout(HStackLayout(spacing:wide ? 3:0))
                layout {
                    art.frame(width:pic,height:pic)
                    VStack(spacing:0) {
                        Text(hasRisk ? (o.old ? (wide || sidePic ? "Saved · "+o.when:"Saved"):o.when) : (o.old && o.shown != nil ? "Saved":"Frost")).font(.system(size:wide || sidePic ? 11:10,weight:.semibold).width(.condensed)).foregroundStyle(ice)
                        Text(!hasRisk && o.old && o.shown != nil ? state:value)
                            .font(.system(size:hasRisk ? min(23,h*0.42):min(14,h*0.35),weight:.bold).width(wide || sidePic ? .standard:.condensed)).foregroundStyle(o.tint)
                    }.frame(maxWidth:.infinity)
                }.padding(.horizontal,wide ? 5:2)
            }
            if c.isHovered || c.isPressed || c.isPopupOpen {
                let r = RoundedRectangle(cornerRadius:radius,style:.continuous)
                r.fill(c.isPressed ? .black.opacity(0.23):.white.opacity(c.isPopupOpen ? 0.12:0.06))
                    .overlay(r.strokeBorder(c.isPressed ? gold:c.isPopupOpen ? mint:ice,lineWidth:2))
            }
        }.foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.68)
        .frame(width:w,height:h)
        .tileValue([o.g.town?.name,o.title,o.when,o.risk.map{degrees($0.low)+"C"},o.g.age(o.now)].compactMap{$0}.joined(separator:" "))
        .dmRefresh {if !c.isPreview {await m.refresh()}}
        .task {if !c.isPreview {await m.start()}}
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){_ in m.now = Date()}
        .task(id:m.g.fetched) {
            guard !c.isPreview,let t = m.g.town else {return}
            while !Task.isCancelled {
                let rollover = t.calendar.nextDate(after:Date(),matching:DateComponents(hour:9),matchingPolicy:.nextTime) ?? Date().addingTimeInterval(86400)
                let ageStep:Double = m.g.fetched.map { fetched in
                    let elapsed = max(0,Date().timeIntervalSince(fetched))
                    let step:Double = elapsed<3600 ? 60 : elapsed<86400 ? 3600:86400
                    return step-elapsed.truncatingRemainder(dividingBy:step)
                } ?? 86400
                let next = min(rollover,Date().addingTimeInterval(ageStep))
                do {try await Task.sleep(for:.seconds(max(1,next.timeIntervalSinceNow)))} catch {return}
                m.now = Date()
            }
        }
    }
}
