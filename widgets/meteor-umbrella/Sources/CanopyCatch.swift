import SwiftUI
import DockMagicKit

struct CanopyCatch: DockWidget {
    let id = "canopy-catch"
    let name = "Canopy Catch"
    let symbol = "umbrella.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:400,height:492)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading] }
    var previewExamples:[String] { ["Playing","Finish"] }
    func tile(_ c:TileContext) -> some View { Badge(c:c) }
    func popup(_ c:PopupContext) -> some View { Game(c:c) }
}
struct Badge: View {
    let c:TileContext
    @ObservedObject var scores = Scores.shared
    var body: some View {
        let w = c.size.width, h = c.size.height
        let full = h >= 49 && w >= 70
        let art = min(h*0.76,w*0.42)
        let size = min(h*(full ? 0.44:0.55), (w-art-9)*0.69)
        let loading = c.isPreview ? c.previewState == .loading : !scores.ready
        let best = c.isPreview ? (c.previewState == .empty ? 0:37):scores.record.best
        HStack(spacing:2) {
            Canvas { g,s in canopy(g,s.width/2,s.height*0.54,s.width) }
                .frame(width:art,height:art)
            if !loading {
                VStack(spacing:-2) {
                    Text(String(best)).font(.system(size:max(11,size),weight:.black,design:.rounded)).monospacedDigit()
                    if full { Text("Best").font(.system(size:max(11,h*0.19),weight:.bold)) }
                }.foregroundStyle(paper)
            }
        }.frame(width:w,height:h)
        .background(c.isPressed ? Color(red:0.32,green:0.14,blue:0.15):c.isHovered ? Color(red:0.12,green:0.25,blue:0.4):ink)
        .overlay(RoundedRectangle(cornerRadius:h*0.22).strokeBorder(c.isPopupOpen ? honey:Color.clear,lineWidth:2))
        .clipShape(RoundedRectangle(cornerRadius:h*0.22))
        .tileValue(loading ? "Reading best score":"Best \(best)")
        .task { if !c.isPreview { await scores.load() } }
    }
}
struct Game: View {
    let c:PopupContext
    @ObservedObject var scores = Scores.shared
    @State private var round = Round()
    @State private var playing = false
    @State private var last = 0.0
    @Environment(\.accessibilityReduceMotion) var reduced

    var display:Round {
        guard c.isPreview, let example = c.previewExample else { return round }
        var r = Round()
        for i in 0..<12 { r.catchDrop(i%6 == 0 ? .gold:.star) }
        r.elapsed = example == "Finish" ? 60:32
        r.drops = [Drop(kind:.gold,x:80,y:172,speed:145),Drop(kind:.stone,x:197,y:66,speed:102),Drop(kind:.star,x:310,y:125,speed:166)]
        return r
    }
    func tick() {
        guard playing else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let old = Int(round.elapsed)
        round.step(now-last)
        last = now
        if round.done { playing = false }
        if old != Int(round.elapsed) || round.done { scores.save(round) }
    }
    var body: some View {
        let r = display
        let active = playing || c.previewExample == "Playing"
        let best = c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? 0:37):scores.record.best
        let ready = c.isPreview ? c.previewState != .loading:scores.ready
        let saved = c.isPreview ? nil:scores.record.round
        VStack(spacing:12) {
            HStack {
                Text(r.done ? "Time’s up!":"Canopy Catch").font(.system(size:32,weight:.black,design:.serif))
                Spacer()
                Text(scores.error && ready ? "Unsaved" : ready ? "Best  \(best)":"").font(.system(size:16,weight:.heavy))
            }.frame(height:40).padding(.horizontal,16)
            Sky(round:active || r.done ? r:saved ?? r,poster:!active && !r.done && saved == nil)
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    if playing, case .active(let p) = phase { round.move(p.x) }
                }
                .overlay {
                    if playing && !reduced {
                        DMAnimation(c,fps:30) { seconds in
                            Color.clear.onChange(of:seconds) { _,_ in tick() }
                        }.allowsHitTesting(false)
                    }
                }
            if active {
                HStack {
                    stat("Caught",r.score)
                    Spacer()
                    VStack(spacing:6) {
                        Text(r.slow > 0 ? "Slow time  \(Int(ceil(r.slow)))s":"Gold stars")
                        HStack(spacing:5) {
                            ForEach(0..<3) { i in
                                Capsule().fill(i < r.charge || r.slow > 0 ? honey:ink.opacity(0.18)).frame(width:28,height:10)
                            }
                        }
                    }
                    Spacer()
                    stat("Seconds",Int(ceil(60-r.elapsed)))
                }.padding(.horizontal,16).frame(height:90)
            } else {
                VStack(spacing:9) {
                    if r.done { Text("Final count  \(r.score) " + (r.score == 1 ? "star":"stars")) .font(.title2.bold()) }
                    else if saved != nil { Text("Paused  •  \(saved?.score ?? 0) caught  •  \(Int(ceil(60-(saved?.elapsed ?? 0)))) seconds left") }
                    else {
                        Text("Move your mouse to catch stars for 60 seconds.")
                        Text("Grey costs one star. Three gold slow the fall.").foregroundStyle(ink.opacity(0.8))
                    }
                    Button {
                        if !scores.ready { Task { await scores.load() }; return }
                        round = saved ?? Round()
                        last = ProcessInfo.processInfo.systemUptime
                        playing = true
                    } label: {
                        Text(!ready ? (scores.error ? "Retry loading":"Getting ready") : saved != nil ? "Resume round":r.done ? "Play again":"Start round")
                            .font(.system(size:18,weight:.heavy)).frame(width:210,height:42)
                            .background(ink,in:Capsule()).foregroundStyle(paper)
                    }.buttonStyle(.plain).keyboardShortcut(.defaultAction).disabled(!ready && !scores.error)
                }.frame(height:90)
            }
        }.font(.system(size:15,weight:.bold,design:.rounded)).foregroundStyle(ink)
        .frame(width:400,height:492).background(paper)
        .task { if !c.isPreview { await scores.load() } }
        .task(id: playing && reduced) {
            while playing && reduced && !Task.isCancelled {
                do { try await Task.sleep(for:.milliseconds(66)) } catch { return }
                tick()
            }
        }
        .onDisappear { if playing { scores.save(round); playing = false } }
    }
    func stat(_ label:String,_ n:Int) -> some View {
        VStack(spacing:0) {
            Text(String(n)).font(.system(size:34,weight:.black,design:.rounded)).monospacedDigit()
            Text(label)
        }.frame(width:80)
    }
}
