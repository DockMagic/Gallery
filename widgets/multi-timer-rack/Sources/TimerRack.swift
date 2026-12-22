import DockMagicKit
import SwiftUI

struct TimerRack: DockWidget {
    let id = "timer-rack"
    let name = "Timer Rack"
    let symbol = "timer"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty] }
    var previewExamples: [String] { ["Finished"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:586,height:488)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View {
        RackClock(preview:c.isPreview,empty:c.previewState == .empty,alarm:c.previewExample == "Finished",visible:c.dockVisible) { rows,now in
            Face(c:c,rows:rows,now:now)
        }
    }
    func popup(_ c: PopupContext) -> some View {
        RackClock(preview:c.isPreview,empty:c.previewState == .empty,alarm:c.previewExample == "Finished",visible:true) { rows,now in
            Panel(preview:c.isPreview,rows:rows,now:now)
        }
    }
}

struct RackClock<Content: View>: View {
    let preview: Bool, empty: Bool, alarm: Bool, visible: Bool
    @ViewBuilder var draw: ([Channel],Date)->Content
    @ObservedObject private var rack = Rack.shared
    var body: some View {
        Group {
            if preview {
                let date = Date(timeIntervalSince1970:1000)
                draw(Channel.sample(date,empty,alarm),date)
            } else if visible && rack.rows.contains(where:{$0.end != nil}) {
                TimelineView(.periodic(from:.now,by:1)) { tick in draw(rack.rows,tick.date) }
            } else {
                draw(rack.rows,.now)
            }
        }.task { if !preview { await rack.load() } }
    }
}

struct Face: View {
    let c: TileContext, rows: [Channel], now: Date
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let active = Channel.active(rows,now)
        let next = active.first
        let done = rows.contains { $0.end != nil && !$0.running(now) }
        let h = c.size.height, w = c.size.width
        let digit = next.map { Channel.clock(Int(ceil(rows[$0].left(now)))) } ?? "--:--"
        let label = next.map { rows[$0].title($0) } ?? (done ? "Finished" : "Timer Rack")
        let light: Color = done ? (reduce || Int(now.timeIntervalSince1970)%2 == 0 ? .red : .red.opacity(0.3)) : (next == nil ? .gray : .green)
        VStack(spacing:0) {
            if c.tier == .full {
                HStack(spacing:4) {
                    Lamp(color:light)
                    Text(label).font(.system(size:h*0.2,weight:.bold)).lineLimit(1)
                    if w > 98 { Spacer(minLength:0); Screw() }
                }.frame(height:h*0.29)
            }
            if c.tier != .glyph {
                Text(digit).font(.system(size:h*0.36,weight:.bold,design:.monospaced))
                    .minimumScaleFactor(0.42).foregroundStyle(amber)
                    .padding(.horizontal,3).frame(maxWidth:.infinity).frame(height:h*0.42).well()
            }
            HStack(spacing:3) {
                if c.tier != .full { Lamp(color:light) }
                Text(w < 45 ? "\(active.count)" : "\(active.count) ON").font(.system(size:c.tier == .glyph ? max(12,h*0.38) : max(11,h*0.18),weight:.bold,design:.monospaced)).minimumScaleFactor(0.75)
            }.frame(height:c.tier == .glyph ? h*0.75 : h*0.29)
        }.foregroundStyle(ivory).padding(.horizontal,5).frame(width:w,height:h)
            .metal(h*0.18).brightness(c.isPressed ? -0.15 : c.isHovered ? 0.12 : 0)
            .overlay(RoundedRectangle(cornerRadius:h*0.18).strokeBorder(c.isPopupOpen ? amber : .clear,lineWidth:2))
            .scaleEffect(c.isPressed ? 0.94 : 1)
            .tileValue("\(label), \(digit), \(active.count) running")
    }
}

struct Panel: View {
    var preview: Bool = false
    let rows: [Channel], now: Date
    @ObservedObject var rack = Rack.shared
    var body: some View {
        VStack(spacing:10) {
            HStack(spacing:12) {
                Screw()
                Text("TIMER RACK").font(.system(size:19,weight:.heavy)).tracking(3)
                Spacer()
                Text("\(Channel.active(rows,now).count) / 6 RUNNING").padding(.horizontal,10).padding(.vertical,5).well()
                Screw()
            }.padding(.horizontal,5)
            ForEach(0..<2) { r in
                HStack(spacing:8) {
                    ForEach(0..<3) { col in
                        let i = r*3+col
                        Module(row:rows[i],i:i,now:now,rack:rack).disabled(!preview && !rack.ready)
                    }
                }
            }
            HStack {
                Screw()
                Spacer()
                if rack.failed {
                    Button(rack.ready ? "Save failed" : "Load failed · Retry") { Task { await rack.load() } }
                } else if !rack.alertErrors.isEmpty {
                    Text("Alerts unavailable · Check notification permissions")
                } else {
                    Text("Minutes, MM:SS or H:MM:SS  •  Flip to run or pause  •  ↺ Reset")
                }
                Spacer()
                Screw()
            }.padding(.horizontal,5)
        }.padding(14).frame(maxWidth:.infinity,maxHeight:.infinity)
            .font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(ivory)
            .background(Color(red:0.18,green:0.20,blue:0.13))
    }
}

struct Module: View {
    let row: Channel, i: Int, now: Date
    @ObservedObject var rack: Rack
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let on = row.end != nil
        let done = on && !row.running(now)
        let invalid = row.duration == 0 && !row.input.isEmpty
        let state = done ? "DONE" : on ? "RUN" : row.paused != nil ? "PAUSED" : invalid ? "INVALID" : row.duration > 0 ? "READY" : "OFF"
        let lit = reduce || Int(now.timeIntervalSince1970)%2 == 0
        VStack(spacing:7) {
            HStack(spacing:6) {
                Text("0\(i+1)").font(.system(size:14,weight:.heavy,design:.monospaced))
                if on {
                    Text(row.title(i)).lineLimit(1).frame(maxWidth:.infinity,alignment:.leading)
                } else {
                    TextField("",text:Binding(get:{row.name},set:{ value in rack.change(i){$0.name = String(value.prefix(24))} }),prompt:Text("Name").foregroundColor(ink.opacity(0.65)))
                        .textFieldStyle(.plain).accessibilityLabel("Channel \(i+1) name")
                }
            }.font(.system(size:14,weight:.bold)).foregroundStyle(ink).padding(.horizontal,7)
                .frame(height:26).well(ivory).environment(\.colorScheme,.light)
            HStack(spacing:6) {
                Meter(fraction:row.elapsed(now)).frame(height:70)
                Button { rack.change(i){$0.flip(.now)} } label: { Lever(on:on) }
                    .disabled(row.duration == 0).accessibilityLabel("\(done ? "Acknowledge" : on ? "Pause" : "Start") \(row.title(i))")
            }
            Group {
                if on || row.paused != nil {
                    Text(Channel.clock(Int(ceil(row.left(now))))).frame(maxWidth:.infinity)
                } else {
                    TextField("",text:Binding(get:{row.input},set:{ value in rack.change(i){$0.input = String(value.prefix(32))} }),prompt:Text("MM:SS").foregroundColor(ivory.opacity(0.55)))
                        .accessibilityLabel("Channel \(i+1) duration").textFieldStyle(.plain).lineLimit(1).multilineTextAlignment(.center)
                }
            }.font(.system(size:23,weight:.bold,design:.monospaced)).foregroundStyle(amber).frame(height:32).well()
            HStack(spacing:7) {
                Lamp(color:done ? (lit ? .red : .red.opacity(0.25)) : on ? .green : row.paused != nil ? amber : .gray.opacity(0.35))
                Text(state)
                Spacer()
                Button { rack.change(i){$0.reset()} } label: { Image(systemName:"arrow.counterclockwise").frame(width:24,height:22).well() }.accessibilityLabel("Reset channel \(i+1)")
                Button { rack.change(i){$0 = Channel()} } label: { Image(systemName:"xmark").frame(width:24,height:22).well() }.disabled(on).accessibilityLabel("Clear channel \(i+1)")
            }.padding(.leading,3)
        }.buttonStyle(.plain).padding(10).frame(width:180).metal(8)
    }
}
