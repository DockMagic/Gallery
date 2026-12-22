import DockMagicKit
import SwiftUI

struct LanternLift: DockWidget {
    let id = "lantern-lift"
    let name = "Lantern Lift"
    let symbol = "flame.fill"
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Flight","Bump"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:390,height:560)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { LanternLiftTile(c:c) }
    func popup(_ c: PopupContext) -> some View { LanternLiftPopup(c:c) }
}

struct LanternLiftTile: View {
    let c: TileContext
    @ObservedObject var record = Logbook.shared.record
    var body: some View {
        let w = Double(c.size.width), h = Double(c.size.height)
        let best = c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? 0 : 1084) : record.best
        let tiny = c.tier == .glyph
        let full = c.tier == .full
        let stacked = w < 97 && !tiny
        let art = tiny ? min(h,w) : stacked ? h * 0.51 : min(h,w*0.39)
        let valueSize: Double = max(full ? 17 : 13,h*0.32)
        let radius = min(15,h*0.23)
        ZStack {
            RoundedRectangle(cornerRadius:radius).fill(c.isPressed ? Color(red:0.32,green:0.14,blue:0.07) : c.isHovered ? Color(red:0.19,green:0.27,blue:0.38) : ink)
            DMAnimation(c,fps:10) { t in
                Canvas { g,s in
                    let x = stacked || tiny ? w/2 : art/2+2
                    let y: Double = (stacked ? art*0.49+1 : h*0.44)+art*0.028*sin(t*2)
                    g.lantern(x,y,art/68,0.12*sin(t*2.2),t)
                }
            }
            if !tiny {
                VStack(spacing:0) {
                    if !stacked {
                        Text("Best").font(.system(size:max(11,h*0.18),weight:.medium)).foregroundStyle(honey)
                    }
                    Text(String(best)+"m").font(.system(size:valueSize,weight:.bold,design:.rounded))
                        .monospacedDigit().minimumScaleFactor(0.76).foregroundStyle(pearl)
                }
                .padding(.leading,stacked ? 4 : art+2).padding(.trailing,4)
                .padding(.top,stacked ? art-1 : 0)
            }
        }
        .frame(width:w,height:h)
        .clipShape(RoundedRectangle(cornerRadius:radius))
        .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(c.isPopupOpen ? honey : pearl.opacity(0.16),lineWidth:c.isPopupOpen ? 2 : 1))
        .tileValue("Best \(best) meters")
    }
}

struct LanternLiftPopup: View {
    let c: PopupContext
    @ObservedObject var book = Logbook.shared
    @State private var last: Double?
    @State private var left = false
    @State private var right = false
    @State private var target: Double?
    @FocusState private var focused: Bool

    var flight: Flight {
        if !c.isPreview { return book.flight }
        if c.previewExample == "Flight" { return Flight(phase:.flying,elapsed:34,height:268,x:126,shield:3,best:1084) }
        if c.previewExample == "Bump" { return Flight(phase:.bumped,elapsed:43,height:346,best:1084) }
        return Flight(best:c.previewState == .empty || c.previewState == .loading ? 0 : 1084)
    }
    func tick(_ t:Double) {
        guard !c.isPreview, book.flight.phase == .flying else { return }
        defer { last = t }
        guard let previous = last else { return }
        let before = Int(book.flight.elapsed)
        book.flight.advance(t-previous,direction:(right ? 1 : 0)-(left ? 1 : 0),target:target)
        if before != Int(book.flight.elapsed) || book.flight.phase != .flying { book.save() }
    }
    func pause() {
        if !c.isPreview && book.flight.phase == .flying {
            book.flight.pause()
            book.save()
        }
        last = nil
        left = false
        right = false
        target = nil
    }
    func metric(_ label:String,_ value:String) -> some View {
        VStack(spacing:2) {
            Text(label).font(.system(size:12,weight:.medium)).foregroundStyle(honey)
            Text(value).font(.system(size:21,weight:.semibold,design:.rounded)).monospacedDigit()
        }.frame(maxWidth:.infinity)
    }
    var body: some View {
        let f = flight
        let playing = f.phase == .flying
        let hero = f.phase == .ready || f.phase == .bumped || f.phase == .finished
        let loading = c.isPreview ? c.previewState == .loading : !book.ready
        VStack(spacing:0) {
            HStack {
                if f.phase == .ready {
                    Text("Lantern Lift").font(.system(size:30,weight:.medium,design:.serif))
                    Spacer()
                    Text("Best  "+String(f.best)+" m").font(.headline).foregroundStyle(honey)
                } else {
                    metric("Height","\(f.meters) m")
                    metric("Time left",f.clock)
                    metric("Best","\(f.best) m")
                }
            }.padding(.horizontal,20).frame(height:66)
            DMAnimation(c,fps:playing ? 30 : 12) { t in
                Canvas { g,_ in g.night(f,t,hero) }
                    .onChange(of:t) { _,new in tick(new) }
            }
            .frame(width:390,height:410).clipped()
            .contentShape(Rectangle())
            .onContinuousHover { event in
                if case .active(let p) = event, playing { target = p.x }
                else { target = nil }
            }
            .overlay(alignment:.bottom) {
                if !playing {
                    Text(loading ? "Lighting the lantern" : f.phase == .ready ? "Two minutes to climb" : f.phase == .paused ? "Flight paused" : f.phase == .finished ? "Two minutes complete" : "Flight ended")
                        .font(.system(size:19,weight:.medium,design:.serif))
                        .padding(.horizontal,20).padding(.vertical,9).background(ink,in:Capsule()).padding(.bottom,18)
                }
            }
            HStack(spacing:8) {
                VStack(alignment:.leading,spacing:5) {
                    Text("Steer with ← → or the mouse").font(.system(size:14,weight:.semibold))
                    if playing {
                        Text(f.shield > 0 ? "Shield · \(Int(ceil(f.shield))) s" : "Dodge roofs, branches and white gusts.")
                            .foregroundStyle(f.shield > 0 ? jade : pearl)
                    } else {
                        Text("Orange drafts lift you faster.").foregroundStyle(honey)
                        Text("Fireflies shield you for 4 seconds.").foregroundStyle(jade)
                    }
                }.font(.system(size:13))
                Spacer(minLength:0)
                if !playing && !loading {
                    Button {
                        book.flight.start()
                        last = nil
                        target = nil
                        focused = true
                        book.save()
                    } label: {
                        Text(f.phase == .ready ? "Start" : f.phase == .paused ? "Resume" : "Restart")
                            .font(.system(size:16,weight:.bold)).frame(width:100,height:42)
                            .background(honey,in:Capsule()).foregroundStyle(ink)
                    }.buttonStyle(.plain).keyboardShortcut(.defaultAction)
                }
            }.padding(.horizontal,16).frame(height:84)
        }
        .foregroundStyle(pearl).background(ink)
        .focusable().focusEffectDisabled().focused($focused)
        .onAppear { focused = true }
        .onDisappear { pause() }
        .onChange(of:c.isKey) { _,key in if !key { pause() } else { focused = true } }
        .onKeyPress(phases:[.down,.up,.repeat]) { key in
            guard playing, !key.modifiers.contains(.command),
                  key.key == .leftArrow || key.key == .rightArrow else { return .ignored }
            target = nil
            if key.key == .leftArrow { left = key.phase != .up }
            else { right = key.phase != .up }
            return .handled
        }
    }
}
