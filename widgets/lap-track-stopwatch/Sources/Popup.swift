import SwiftUI
import DockMagicKit

struct LapTrackPopup: View {
    let c: PopupContext
    @ObservedObject var watch = Watch.shared
    @State var confirm = false
    @State var copyLabel = "Copy laps"
    var body: some View {
        let s = watch.face(c.isPreview,c.previewState == .empty,c.previewExample)
        VStack(spacing:12) {
            HStack {
                Image(systemName:"flag.checkered.2.crossed")
                Text("Lap Track").font(.system(size:18,weight:.heavy)).italic()
                Spacer()
                Button {
                    Task { do { try await DM.copy(s.report); copyLabel = "Copied" } catch { copyLabel = "Retry copy" } }
                } label: { Label(copyLabel,systemImage:copyLabel == "Copied" ? "checkmark" : "doc.on.doc") }
                    .disabled(s.marks.isEmpty).keyboardShortcut("c")
            }
            Group {
                if s.running && !c.isPreview {
                    TimelineView(.periodic(from:.now,by:1)) { tick in
                        DMAnimation(c,fps:12) { _ in hero(s,s.elapsed(uptime())) }
                            .onChange(of:tick.date) { _,_ in watch.checkpoint() }
                    }
                } else { hero(s,s.bank) }
            }.frame(height:124)
            if watch.error && !c.isPreview {
                HStack {
                    Text(watch.ready ? "Changes unsaved" : "Cannot load session")
                    Button("Retry") {
                        if watch.ready { watch.save() } else { Task { await watch.load() } }
                    }
                    if !watch.ready { Button(confirm ? "Clear saved data" : "Reset") { reset() } }
                }
            }
            if watch.ready || c.isPreview {
                HStack(spacing:8) {
                    Button {
                        watch.change(.toggle)
                        confirm = false
                    } label: {
                        Label(s.running ? "Stop" : s.bank > 0 ? "Resume" : "Start",systemImage:s.running ? "stop.fill" : "play.fill")
                            .frame(maxWidth:.infinity).frame(height:34)
                            .foregroundStyle(earth).background(s.running ? chalk : lime,in:RoundedRectangle(cornerRadius:9))
                    }.keyboardShortcut(.space,modifiers:[])
                    Button { watch.change(.lap) } label: {
                        Label(s.marks.count >= 20000 ? "Lap limit" : "Lap",systemImage:"flag.fill")
                            .frame(maxWidth:.infinity).frame(height:34)
                            .background(clay,in:RoundedRectangle(cornerRadius:9))
                    }.disabled(!s.running || s.marks.count >= 20000).keyboardShortcut("l",modifiers:[])
                    Button(confirm ? "Clear all?" : "Reset") { reset() }
                        .frame(width:80,height:34).background(chalk.opacity(0.1),in:RoundedRectangle(cornerRadius:9))
                        .disabled(s.running || s.bank == 0)
                }.buttonStyle(.plain).font(.system(size:14,weight:.bold))
            }
            table(s)
        }.padding(16).frame(width:c.size.width,height:c.size.height)
            .foregroundStyle(chalk).background(earth)
            .task { if !c.isPreview { await watch.load() } }
            .onChange(of:s.marks.count) { _,_ in copyLabel = "Copy laps" }
            .onChange(of:s.running) { _,_ in confirm = false }
    }
    func reset() {
        if confirm { watch.change(.reset) }
        confirm.toggle()
    }
    func hero(_ s:Session,_ now:Double) -> some View {
        ZStack {
            Track(s:s,time:now)
            VStack(spacing:-2) {
                Digits(value:clockText(Int(now*100)),size:42)
                Text("LAP \(s.marks.count+1)    " + clockText(max(0,Int(now*100)-(s.marks.last ?? 0))))
                    .font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(lime)
            }.frame(width:226)
        }
    }
    func table(_ s:Session) -> some View {
        let times = s.splits, fastest = times.min(), slowest = times.max()
        return VStack(spacing:7) {
            HStack {
                Text("Laps  \(times.count)").font(.headline)
                Spacer()
                Text("Average  " + (times.isEmpty ? "—" : clockText(s.mean))).monospacedDigit()
            }
            Divider()
            if times.isEmpty {
                Spacer()
                Image(systemName:"flag.checkered").font(.title).foregroundStyle(lime)
                Text(s.running ? "Press Lap to mark your first split." : "Start the watch, then press Lap.")
                Spacer()
            } else {
                HStack {
                    Text("Lap").frame(width:64,alignment:.leading)
                    Text("Time").frame(width:110,alignment:.trailing)
                    Spacer()
                    Text("vs average")
                }.foregroundStyle(chalk.opacity(0.68)).font(.caption)
                ScrollView {
                    LazyVStack(spacing:3) {
                        ForEach(0..<times.count,id:\.self) { row in
                            let i = times.count-1-row
                            let t = times[i]
                            let best = fastest != slowest && t == fastest
                            let worst = fastest != slowest && t == slowest
                            HStack {
                                HStack(spacing:4) {
                                    Text(String(format:"%02d",i+1))
                                    if best || worst { Image(systemName:best ? "bolt.fill" : "tortoise.fill") }
                                }.frame(width:64,alignment:.leading)
                                Text(clockText(t)).frame(width:110,alignment:.trailing)
                                Spacer()
                                Text(delta(t-s.mean))
                            }.font(.system(size:14,weight:.semibold,design:.monospaced))
                                .lineLimit(1).minimumScaleFactor(0.62)
                                .foregroundStyle(best ? lime : worst ? Color(red:1,green:0.61,blue:0.46) : chalk)
                                .frame(height:25).background(chalk.opacity(row%2 == 0 ? 0.045 : 0))
                        }
                    }
                }
                HStack(spacing:20) {
                    Label("Fastest",systemImage:"bolt.fill").foregroundStyle(lime)
                    Label("Slowest",systemImage:"tortoise.fill").foregroundStyle(Color(red:1,green:0.61,blue:0.46))
                }.font(.caption)
            }
        }
    }
}
