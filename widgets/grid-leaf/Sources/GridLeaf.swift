import SwiftUI
import DockMagicKit

struct GridLeaf: DockWidget {
    let id = "grid-leaf"
    let name = "Grid Leaf"
    let symbol = "leaf"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var refreshInterval:TimeInterval? { 1800 }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:520,height:622)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Sheet(c:c) }
}
func word(_ band:String)->String {
    switch band {
    case "Very Low": return "Lowest"
    case "Very High": return "Peak"
    case "Moderate": return "Mid"
    case "Unknown": return "Open"
    default:return band
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var m = Garden.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let now = c.isPreview ? Grid.demo.fetched : tick.date
            let grid = c.isPreview ? (c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? nil : Grid.demo) : m.state.grid
            let slot = grid?.current(now) ?? grid.flatMap { $0.current($0.fetched) }
            let stale = grid.map { now.timeIntervalSince($0.fetched)>2100 || !m.failure.isEmpty } ?? false
            let status = c.isPreview ? (c.previewState == .failed ? "Retry" : c.previewState == .empty ? "Open" : "Wait") : (m.failure.isEmpty ? "Wait" : "Retry")
            let label = stale ? "Old" : slot.map { word($0.band) } ?? status
            let w = c.size.width, h = c.size.height
            let glyph = c.tier == .glyph
            let row = w >= h*1.6
            let d = min(w,h)
            let shape = RoundedRectangle(cornerRadius:d*0.24,style:.continuous)
            let leaf = Sprig(band:stale && glyph ? "" : slot?.band ?? "").frame(width:d*(glyph ? 0.82 : row ? 0.65 : 0.44),height:d*(glyph ? 0.82 : row ? 0.65 : 0.44))
            let title = Text(label).font(.system(size:max(10,min(d*(row ? 0.39 : 0.34),(row ? w-d*0.65-12 : w-11)/(label.count > 5 ? 3.65 : label.count > 3 ? 2.84 : 2.25))),weight:.bold,design:.serif)).foregroundStyle(ink).fixedSize()
            ZStack {
                shape.fill(c.isPressed ? moss : c.isPopupOpen ? Color(red:0.81,green:0.9,blue:0.71) : paper)
                if glyph { leaf }
                else if row { HStack(spacing:1) { leaf; title } }
                else { VStack(spacing:0) { leaf; title } }
                shape.strokeBorder(c.isHovered || c.isPopupOpen ? fern : ink.opacity(0.24),lineWidth:c.isHovered ? 2.5 : 1)
            }.padding(2).frame(width:w,height:h).tileValue(label)
        }.dmRefresh { if !c.isPreview { await m.load() } }
    }
}
struct Sheet:View {
    let c:PopupContext
    @ObservedObject var m = Garden.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let now = c.isPreview ? Grid.demo.fetched : tick.date
            let failed = c.isPreview ? c.previewState == .failed : !m.failure.isEmpty
            let empty = c.isPreview ? c.previewState == .empty : !m.ready
            let grid = c.isPreview ? (failed || empty || c.previewState == .loading ? nil : Grid.demo) : m.state.grid
            let alarm = m.state.alarm.flatMap { $0 > now ? $0 : nil }
            VStack(spacing:10) {
                HStack {
                    Text("Grid Leaf").font(.system(size:24,weight:.bold,design:.serif))
                    Spacer()
                    Menu {
                        ForEach(1...18,id:\.self) { i in
                            Button(regions[i-1]) { Task { await m.load(i) } }
                        }
                    } label: {
                        HStack { Image(systemName:"mappin"); Text(regions[m.state.region-1]); Image(systemName:"chevron.down") }
                    }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().disabled(m.busy)
                }
                Divider()
                if let grid, let slot = grid.current(now) ?? grid.current(grid.fetched) {
                    let age = max(0,Int(now.timeIntervalSince(grid.fetched)/60))
                    let stale = failed || age >= 35
                    let best = grid.best(now)
                    HStack(alignment:.firstTextBaseline,spacing:6) {
                        Text("\(slot.value)").font(.system(size:36,weight:.bold,design:.serif))
                        Text("g CO₂/kWh").font(.system(size:13))
                        Spacer()
                        Text(stale ? "Last · "+slot.band : slot.band).bold().foregroundStyle(stale ? clay : fern)
                    }
                    heading("Generation mix",stale ? "Old · \(age) min ago" : "Updated \(stamp(grid.fetched))")
                    if slot.mix.isEmpty { Text("Mix unavailable").frame(maxHeight:.infinity) }
                    else { Plant(c:c,mix:slot.mix).id(grid.region).frame(maxHeight:.infinity) }
                    Divider()
                    heading("Next 24 hours","g CO₂/kWh  ·  UK time")
                    if let best {
                        Curve(slots:grid.day(now),now:now,window:best).frame(height:91)
                    } else { Text("Waiting for a complete forecast").frame(height:91) }
                    footer(best,alarm,now,stale)
                } else {
                    Spacer()
                    Sprig(band:"").frame(width:90,height:90)
                    Text(failed ? "Grid unavailable" : empty ? "Choose your region" : "Checking the grid")
                        .font(.system(size:23,weight:.semibold,design:.serif))
                    Text(failed ? "Check your connection and network access." : "Find the cleanest three hours for your wash.")
                    if failed { Button("Try again") { Task { await m.load() } }.buttonStyle(.plain).bold() }
                    Spacer()
                    if alarm != nil { footer(nil,alarm,now,true) }
                }
                HStack {
                    Text(m.notice.isEmpty ? alarmCaption(alarm) : m.notice)
                    Spacer()
                    Button { Task { await m.load() } } label: {
                        Label(m.busy ? "Updating" : "Refresh",systemImage:"arrow.clockwise").frame(height:20)
                    }.buttonStyle(.plain).disabled(m.busy)
                }.font(.system(size:12))
            }.padding(20).frame(width:c.size.width,height:c.size.height)
            .foregroundStyle(ink).background(Paper()).environment(\.colorScheme,.light)
        }
    }
    func alarmCaption(_ date:Date?) -> String {
        if date != nil, let id = m.state.alarmRegion, (1...18).contains(id) { return "Reminder · "+regions[id-1] }
        return "Carbon Intensity  ·  Great Britain"
    }
    func heading(_ title:String,_ detail:String)->some View {
        HStack {
            Text(title).font(.system(size:17,weight:.semibold,design:.serif))
            Spacer()
            Text(detail).font(.system(size:12,weight:.medium))
        }
    }
    func footer(_ best:Window?,_ alarm:Date?,_ now:Date,_ stale:Bool)->some View {
        HStack {
            VStack(alignment:.leading,spacing:4) {
                Text(best.map { "Greenest wash  ·  \(Int($0.mean.rounded())) g CO₂/kWh" } ?? "Wash window unavailable").font(.system(size:12,weight:.medium))
                if let best { Text(best.label).font(.system(size:18,weight:.bold,design:.serif)) }
            }
            Spacer()
            Button {
                Task { await m.remind(alarm == nil ? best?.start : nil) }
            } label: {
                VStack {
                    Label(alarm != nil ? "Cancel" : (best?.start ?? .distantFuture) <= now ? "Notify now" : "Remind me",systemImage:alarm == nil ? "bell" : "bell.slash")
                    if let alarm { Text(stamp(alarm,"EEE HH:mm z")).font(.system(size:11)) }
                }.bold().padding(10).background(paper,in:RoundedRectangle(cornerRadius:10)).foregroundStyle(ink)
            }.buttonStyle(.plain).disabled(m.scheduling || (alarm == nil && (best == nil || stale)))
        }.padding(12).background(ink,in:RoundedRectangle(cornerRadius:13)).foregroundStyle(paper)
    }
}
