import DockMagicKit
import SwiftUI

struct StretchTrail: DockWidget {
    let id = "stretch-trail"
    let name = "Stretch Trail"
    let symbol = "figure.hiking"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewExamples: [String] { ["Ready","Camp"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:360,height:452)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { TrailTile(c:c) }
    func popup(_ c: PopupContext) -> some View { TrailPopup(c:c) }
}

struct TrailTile: View {
    let c: TileContext
    @ObservedObject var log = TrailLog.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        TimelineView(.periodic(from:.now,by:1)) { clock in
            let now = clock.date
            let trip = c.isPreview ? Trip.sample(c.previewExample,now) : log.trip
            let n = trip.remaining(now)
            let w = c.size.width, h = c.size.height
            let full = c.tier == .full
            let frame = RoundedRectangle(cornerRadius:min(h,w)*0.17)
            HStack(spacing:0) {
                Park(progress: reduced ? 1-Double(n)/Double(trip.minutes) : trip.progress(now),small:true)
                    .frame(width:w*(w/h > 1.65 ? 0.54 : 0.47))
                VStack(spacing:0) {
                    if n == 0 {
                        Image(systemName:"figure.flexibility").font(.system(size:h*0.44,weight:.bold))
                    } else {
                        Text("\(n)").font(.system(size:h*0.6,weight:.black,design:.rounded))
                            .lineLimit(1).minimumScaleFactor(0.35)
                    }
                    if full {
                        Text(n == 0 ? "CAMP" : "MIN").font(.system(size:h*0.19,weight:.heavy)).tracking(1)
                            .minimumScaleFactor(0.6).lineLimit(1).foregroundStyle(gold)
                    }
                }.padding(.horizontal,2).frame(maxWidth:.infinity)
            }
            .foregroundStyle(paper).frame(width:w,height:h).background(ink)
            .clipShape(frame)
            .overlay(frame.strokeBorder(c.isPopupOpen ? gold : paper,lineWidth:c.isPopupOpen ? 2 : c.isHovered ? 1.5 : 0))
            .brightness(c.isPressed ? -0.2 : c.isHovered ? 0.08 : 0)
            .scaleEffect(c.isPressed ? 0.87 : 0.96)
            .tileValue(n == 0 ? "Time to stretch" : "\(n) minutes" + (trip.end == nil ? " configured" : " to camp"))
        }.task { if !c.isPreview { await log.load() } }
    }
}

struct TrailPopup: View {
    let c: PopupContext
    @ObservedObject var log = TrailLog.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    func hour(_ key: WritableKeyPath<Trip,Int>,_ t:Trip) -> some View {
        let other = key == \.from ? t.until : t.from
        return Menu {
            ForEach(0..<24,id:\.self) { h in
                Button(String(format:"%02d:00",h)) { log.change { $0[keyPath:key] = h } }.disabled(h == other)
            }
        } label: {
            Text(String(format:"%02d:00",t[keyPath:key])).monospacedDigit()
        }.menuStyle(.borderlessButton).controlSize(.small).fixedSize().disabled(!t.quiet)
    }
    func adjust(_ delta:Int,_ t:Trip) -> some View {
        Button { log.change { $0.setMinutes(t.minutes+delta,at:Date()) } } label: {
            Image(systemName:delta<0 ? "minus" : "plus").frame(width:28,height:26)
                .background(ink.opacity(0.1),in:RoundedRectangle(cornerRadius:7))
        }.buttonStyle(.plain).disabled(!(1...90).contains(t.minutes+delta))
        .accessibilityLabel(delta<0 ? "One minute less" : "One minute more")
    }
    var body: some View {
        TimelineView(.periodic(from:.now,by:1)) { clock in
            let now = clock.date
            let t = c.isPreview ? Trip.sample(c.previewExample,now) : log.trip
            let idle = t.end == nil
            let camp = t.remaining(now) == 0
            let count = t.today(now)
            let seconds = Int(ceil(t.seconds(now)))
            VStack(spacing:0) {
                HStack {
                    Text("STRETCH TRAIL").font(.system(size:28,weight:.black).width(.condensed))
                    Spacer()
                    VStack(alignment:.trailing,spacing:0) {
                        HStack(spacing:4) {
                            Image(systemName:"mountain.2.fill")
                            Text("\(count)")
                        }.font(.system(size:18,weight:.black)).foregroundStyle(rust)
                        Text(count == 1 ? "PEAK TODAY" : "PEAKS TODAY").font(.system(size:10,weight:.heavy)).tracking(1)
                    }
                }.frame(height:48)
                Park(progress:reduced ? 1-Double(t.remaining(now))/Double(t.minutes) : t.progress(now))
                    .frame(height:157).clipShape(RoundedRectangle(cornerRadius:9))
                HStack {
                    VStack(alignment:.leading,spacing:3) {
                        Text(camp ? "CAMP REACHED" : idle ? "AT THE TRAILHEAD" : "TIME TO CAMP")
                            .tracking(1.4).font(.system(size:11,weight:.black)).foregroundStyle(rust)
                        if camp {
                            Text(t.hint).font(.system(size:14,weight:.semibold)).fixedSize(horizontal:false,vertical:true)
                        } else {
                            Text(String(format:"%02d:%02d",seconds/60,seconds%60))
                                .monospacedDigit().font(.system(size:32,weight:.black,design:.rounded))
                        }
                    }
                    Spacer(minLength:8)
                    Button {
                        log.change { trip in
                            if idle || camp { trip.start(Date()) } else { trip.end = nil }
                        }
                    } label: {
                        Text(camp ? "Stretched" : idle ? "Start climb" : "End climb")
                            .font(.system(size:14,weight:.bold)).frame(width:104,height:38)
                            .background(idle || camp ? rust : ink,in:Capsule()).foregroundStyle(paper)
                    }.buttonStyle(.plain)
                }.frame(height:82)
                Rectangle().fill(ink.opacity(0.24)).frame(height:1)
                HStack {
                    Text("Work interval")
                    Spacer()
                    adjust(-1,t)
                    Menu {
                        ForEach([5,10,15,20,25,30,45,60,90],id:\.self) { m in
                            Button("\(m) min") { log.change { $0.setMinutes(m,at:Date()) } }
                        }
                    } label: { Text("\(t.minutes) min") }.menuStyle(.borderlessButton).controlSize(.small).fixedSize()
                    adjust(1,t)
                }.frame(height:43)
                HStack {
                    Toggle("Quiet hours",isOn:Binding(get:{t.quiet},set:{ v in log.change { $0.quiet = v } }))
                    Spacer()
                    hour(\.from,t)
                    Text("to")
                    hour(\.until,t)
                }.frame(height:35)
                HStack {
                    Toggle("Camp notifications",isOn:Binding(get:{t.alerts},set:{ v in log.change { $0.alerts = v } }))
                    Spacer()
                }.frame(height:35)
                Text(!log.warning.isEmpty ? log.warning : !t.alerts ? "Reminders off" : t.quiet ? "Quiet hours delay alerts until " + String(format:"%02d:00",t.until) : idle ? "Choose your interval, then start your climb." : camp ? "Tap Stretched to begin the next climb." : "Changing the interval restarts this climb.")
                    .font(.system(size:12,weight:.medium)).foregroundStyle(rust).frame(height:22)
            }
            .toggleStyle(.checkbox).controlSize(.small).tint(rust)
            .font(.system(size:14,weight:.bold)).foregroundStyle(ink)
            .padding(.horizontal,16).frame(width:360,height:452).background(paper)
            .environment(\.colorScheme,.light)
            .disabled(!c.isPreview && !log.ready)
        }.task { if !c.isPreview { await log.load() } }
    }
}
