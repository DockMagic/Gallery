import DockMagicKit
import SwiftUI

struct RockWatch: DockWidget {
    let id = "rock-watch"
    let name = "Rock Watch"
    let symbol = "globe.americas"
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 21600 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Under a day"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:620,height:524)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { WatchTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Atlas(c:c) }
}

struct Reading {
    let now: Date
    let book: Almanac?
    let failed: Bool
    var passes: [Pass] { book?.upcoming(now) ?? [] }
    var stale: Bool { failed || now.timeIntervalSince(book?.updated ?? now) > 22200 }
    init(_ preview:Bool,_ state:PreviewState?,_ store:WatchStore,_ time:Date,_ soon:Bool) {
        now = preview ? Almanac.sampleBook.updated.addingTimeInterval(soon ? 150000 : 0) : time
        failed = preview ? state == .failed : store.failed
        if !preview { book = store.book }
        else if state == .loading || failed { book = nil }
        else if state == .empty { book = Almanac(updated:now,passes:[]) }
        else { book = .sampleBook }
    }
}

struct WatchTile: View {
    let c: TileContext
    @ObservedObject var store = WatchStore.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let read = Reading(c.isPreview,c.previewState,store,tick.date,c.previewExample == "Under a day")
            let label = read.passes.first.map { Pass.days($0.date.timeIntervalSince(read.now)) } ?? (read.failed ? "!" : read.book == nil ? "…" : "—")
            let s = min(c.size.width,c.size.height)
            let shape = RoundedRectangle(cornerRadius:s*0.22)
            VStack(spacing:0) {
                if c.tier != .glyph {
                    DMAnimation(c,fps:6) { t in
                        Canvas { ctx, size in
                            let a = Plate(g:ctx)
                            let w = size.width, h = size.height
                            let k = sin(t*0.25)
                            a.stars(size,18)
                            a.line(CGPoint(x:w*0.08,y:h*0.75),CGPoint(x:w*0.92,y:h*0.23),0.6)
                            a.body(w*0.24,h*0.64,h*0.195,-1)
                            a.body(w*(0.62+k*0.087),h*(0.52-k*0.045),h*0.319,1,t*0.16)
                        }
                    }.frame(height:min(s*0.57,c.size.height*0.49))
                }
                Text(label).font(.system(size:s*(c.tier == .glyph ? 0.51 : 0.40),weight:.bold,design:.serif))
                    .minimumScaleFactor(0.5).lineLimit(1).padding(.horizontal,4)
            }
            .foregroundStyle(.white)
            .frame(width:c.size.width-2,height:c.size.height-2)
            .background(shape.fill(Color(white:c.isPressed ? 0.29 : c.isHovered ? 0.15 : 0.025)))
            .overlay(shape.strokeBorder(.white.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.88 : 0.42),lineWidth:c.isPopupOpen ? 2 : 0.8))
            .overlay(alignment:.topTrailing) { if read.stale && read.book != nil { Circle().fill(.white).frame(width:4,height:4).padding(4) } }
            .scaleEffect(c.isPressed ? 0.92 : 1)
            .tileValue(label)
        }.dmRefresh { if !c.isPreview { await store.load() } }
    }
}

struct Atlas: View {
    let c: PopupContext
    @ObservedObject var store = WatchStore.shared
    @State private var page = 0
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var entered = false

    func stamp(_ date:Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "MMM d · HH:mm"
        return f.string(from:date)
    }

    func chart(_ rows:[Pass]) -> some View {
        ZStack {
            Canvas { ctx,size in
                let a = Plate(g:ctx)
                a.stars(size,96)
                for i in 0...20 {
                    let x = 42.0 + 25*Double(i)
                    a.line(.init(x:x,y:36),.init(x:x,y:i%5 == 0 ? 155 : 40),i%5 == 0 ? 0.42 : 0.65)
                    if i%5 == 0 && i > 0 {
                        ctx.draw(Text("\(i) LD").font(.system(size:11,design:.monospaced)).foregroundColor(.white),at:CGPoint(x:x,y:24))
                    }
                }
                a.line(.init(x:42,y:36),.init(x:542,y:36))
                a.body(42,18,13,-1)
                a.body(67,18,4,-2)
                for i in rows.indices {
                    let y = 54.0+Double(i)*22
                    a.line(.init(x:42,y:y),.init(x:542,y:y),0.19)
                    ctx.draw(Text("0\(i+1)").font(.system(size:11,design:.monospaced)).foregroundColor(.white),at:CGPoint(x:16,y:y))
                }
            }
            ForEach(rows.indices,id:\.self) { i in
                let p = rows[i]
                let x = 42+p.moons*25
                let y = 54.0+Double(i)*22
                DMAnimation(c,fps:5) { t in
                    Canvas { ctx,_ in
                        Plate(g:ctx).body(12,12,min(9.5,5+log10(max(1,p.meters ?? 12))*1.55),i,t*0.13+Double(i))
                    }
                }
                .frame(width:24,height:24)
                .position(x:entered || reduced || c.isPreview ? x : x+18,y:y)
                .animation(reduced ? nil : .easeOut(duration:0.85),value:entered)
                .animation(reduced ? nil : .easeInOut(duration:0.65),value:x)
            }
        }.frame(width:580,height:160).onAppear { entered = true }
    }

    func table(_ rows:[Pass]) -> some View {
        VStack(spacing:0) {
            HStack(spacing:0) {
                Text("ROCK").frame(width:135,alignment:.leading)
                Text("LOCAL TIME").frame(width:126,alignment:.leading)
                Text("DISTANCE").frame(width:84,alignment:.leading)
                Text("EST. DIAMETER").frame(width:154,alignment:.leading)
                Text("SPEED").frame(width:81,alignment:.trailing)
            }.font(.system(size:11,design:.monospaced)).opacity(0.72).frame(height:24)
            ForEach(rows.indices,id:\.self) { i in
                let p = rows[i]
                HStack(spacing:0) {
                    Text("0\(i+1)").font(.system(size:11,design:.monospaced)).opacity(0.7).frame(width:28,alignment:.leading)
                    Text(p.name).font(.system(size:15,weight:.bold,design:.serif)).frame(width:102,alignment:.leading).padding(.trailing,5)
                    Text(stamp(p.date)).frame(width:126,alignment:.leading)
                    Text(String(format:"%.2f LD",p.moons)).frame(width:84,alignment:.leading)
                    Text(p.comparison).frame(width:154,alignment:.leading)
                    Text(String(format:"%.1f km/s",p.speed)).frame(width:81,alignment:.trailing)
                }.font(.system(size:13).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7)
                .frame(height:33).overlay(alignment:.top) { Color.white.opacity(0.22).frame(height:0.6) }
            }
        }
    }

    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let r = Reading(c.isPreview,c.previewState,store,tick.date,c.previewExample == "Under a day")
            let all = r.passes
            let last = max(0,(all.count-1)/5)
            let index = min(page,last)
            let rows = Array(all.dropFirst(index*5).prefix(5))
            VStack(spacing:0) {
                HStack {
                    Text("Rock Watch").font(.system(size:29,weight:.semibold,design:.serif))
                    Spacer()
                    Text("30 DAYS   /   WITHIN 0.05 AU").font(.system(size:11,design:.monospaced))
                    Button { page = index-1 } label: { Image(systemName:"chevron.left").frame(width:24,height:26) }.disabled(index == 0).accessibilityLabel("Previous passes")
                    Text("\(index+1) / \(last+1)").font(.system(size:12).monospacedDigit())
                    Button { page = index+1 } label: { Image(systemName:"chevron.right").frame(width:24,height:26) }.disabled(index == last).accessibilityLabel("Next passes")
                }.buttonStyle(.plain).frame(height:42)
                Color.white.opacity(0.65).frame(height:1)
                chart(rows)
                Text("Earth to Moon = 1 lunar distance (LD) · 384,400 km   /   Bodies enlarged")
                    .font(.system(size:12,design:.serif)).italic().frame(height:22)
                if rows.isEmpty {
                    Spacer()
                    Text(r.failed ? "Couldn’t load the flyby schedule." : r.book == nil ? "Fetching upcoming passes…" : "No upcoming passes in this schedule.")
                        .font(.system(size:20,design:.serif))
                    if r.failed { Text("Check network access. The schedule will retry automatically.").font(.system(size:13)).padding(.top,6) }
                } else { table(rows) }
                Spacer(minLength:4)
                Color.white.opacity(0.55).frame(height:1)
                HStack {
                    Text("Close doesn’t mean dangerous.").font(.system(size:16,weight:.medium,design:.serif)).italic()
                    Spacer()
                    if let date = r.book?.updated {
                        Text((r.stale ? "Saved · " : "Updated · ") + stamp(date)).font(.system(size:11,design:.monospaced))
                    }
                }.frame(height:32)
                Text("Unknown diameters assume 15% reflectivity. Bus 12 m · Stadium 200 m · Mountain 1 km")
                    .font(.system(size:12)).opacity(0.78).frame(maxWidth:.infinity,alignment:.leading)
            }.frame(width:580,height:488).foregroundStyle(.white)
            .frame(width:620,height:524).background(Color(white:0.028))
        }
    }
}
