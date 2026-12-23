import DockMagicKit
import SwiftUI

struct DoubleDrum: DockWidget {
    let id = "double-drum"
    let name = "Double Drum"
    let symbol = "music.note"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var popupSizing:PopupSizing {
        let size = CGSize(width:404,height:478)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Practice","Together","Miss"] }
    func tile(_ c:TileContext) -> some View { DrumTile(c:c) }
    func popup(_ c:PopupContext) -> some View { Play(c:c) }
}

func labelFont(_ n:CGFloat) -> Font { .system(size:n,weight:.heavy,design:.rounded) }

struct DrumTile:View {
    let c:TileContext
    @ObservedObject var game = Session.shared
    var twins:some View {
        Twins().overlay {
            Impact(mark:c.isPreview ? (c.previewExample == "Together" ? ResponseMark(result:"Together!",delta:.zero) : nil) : game.mark,preview:c.isPreview,tile:true)
        }
    }
    var body:some View {
        let best = c.isPreview ? ([PreviewState.empty,.loading,.failed].contains(c.previewState) ? 0 : 5) : game.record.best
        let status = c.isPreview ? (c.previewState == .loading ? "Loading" : c.previewState == .failed ? "Retry" : "") : game.status
        let h = c.size.height
        let wide = c.edge == .bottom
        let full = c.tier == .full
        let value = status.isEmpty || best > 0 ? (best == 0 ? "Play" : "Best \(best)") : (status == "Loading" ? "Wait" : "Retry")
        let title = Text(value).font(labelFont(!status.isEmpty && best == 0 ? 11 : full ? min(h*0.34,25) : max(11,h*0.35))).foregroundStyle(ochre).minimumScaleFactor(0.72).lineLimit(1)
        ZStack {
            Cloth(band:full ? 5 : 2)
            if wide {
                HStack(spacing:2) {
                    twins.frame(width:c.size.width*(full ? 0.44 : 0.40))
                    VStack(spacing:0) {
                        if full { Text("Double Drum").font(labelFont(min(18,h*0.21))).minimumScaleFactor(0.85) }
                        title
                    }.frame(maxWidth:.infinity)
                }.padding(.horizontal,4).padding(.vertical,full ? 6 : 2)
            } else {
                VStack(spacing:0) {
                    twins.frame(height:h*0.47)
                    title
                }.padding(.horizontal,3)
            }
        }
        .foregroundStyle(sand)
        .clipShape(RoundedRectangle(cornerRadius:7))
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(c.isPopupOpen ? jade : c.isHovered ? ochre : .clear,lineWidth:2))
        .brightness(c.isPressed ? -0.22 : c.isHovered ? 0.08 : 0)
        .tileValue(best > 0 ? "Best level \(best)" : value)
    }
}

struct Play:View {
    let c:PopupContext
    @ObservedObject var game = Session.shared
    @FocusState var focus:Bool
    @State var selected = 0
    var practice:Bool { c.isPreview ? c.previewExample == "Practice" : game.round.practice }
    var active:Bool { c.isPreview ? practice || c.previewExample == "Together" || c.previewExample == "Miss" : game.running }
    var round:Round { c.isPreview ? Round(index:c.previewState == .empty ? 0 : 1) : game.round }
    var beat:Int { c.isPreview ? (active ? 12 : 0) : game.pulse }
    var status:String { c.isPreview ? (c.previewState == .loading ? "Loading" : c.previewState == .failed ? "Read failed" : "") : game.status }
    var ready:Bool { status.isEmpty || status == "Unsaved" }
    var feedback:ResponseMark? {
        if !c.isPreview { return game.mark }
        switch c.previewExample {
        case "Together": return ResponseMark(result:"Together!",delta:.milliseconds(-24))
        case "Miss": return ResponseMark(result:"Miss",delta:nil)
        default: return nil
        }
    }
    var muted:Bool { !c.isPreview && game.record.muted }
    var lights:Double {
        if muted || game.silent { return 1 }
        return max(0,min(1,Double(6-round.index)/3))
    }
    var hint:String {
        if status == "Unsaved" { return "Progress unsaved · press Save to retry" }
        if !active {
            if game.message == "Game over" || game.message == "All levels complete" { return feedback?.caption ?? "" }
            return "One life per wrong tap or miss  ·  Practice is free"
        }
        if game.silent { return "Audio unavailable · lights on" }
        return "Tap Space on both hits  ·  ±120 ms" + (lights == 0 ? "  ·  By ear" : lights < 1 ? "  ·  Dim lights" : "")
    }
    func button(_ title:String,_ color:Color,_ action:@escaping ()->Void) -> some View {
        Button {
            action()
            focus = true
        } label:{
            Text(title).font(labelFont(14)).foregroundStyle(ink)
                .padding(.horizontal,10).frame(height:34)
                .background(color,in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:5).inset(by:3).stroke(ink.opacity(0.5),style:StrokeStyle(lineWidth:1,dash:[3,3])))
        }.buttonStyle(.plain).focusable(false)
    }
    func player(_ high:Bool) -> some View {
        let n = high ? round.pair.1 : round.pair.0
        let lit = beat > 0 && beat.isMultiple(of:n)
        return Drum(high:high,strength:lit ? lights : 0,strike:lit ? beat : 0)
            .frame(width:172,height:210)
            .background(StripPrint(high:high))
            .overlay(alignment:.bottom) {
                if ready {
                    Text("\(high ? "High" : "Low") · every \(n)")
                        .font(labelFont(15)).foregroundStyle(high ? jade : coral)
                        .padding(.horizontal,10).padding(.vertical,2).background(ink)
                        .offset(y:23)
                }
            }
    }
    var body:some View {
        let best = c.isPreview ? ([PreviewState.empty,.loading,.failed].contains(c.previewState) ? 0 : 5) : game.record.best
        let paused = !c.isPreview && game.record.paused != nil
        VStack(spacing:0) {
            HStack {
                VStack(alignment:.leading,spacing:1) {
                    Text("Double Drum").font(.system(size:25,weight:.black,design:.serif))
                    Text(!ready ? "Rhythm training" : best == 0 ? "No best level yet" : "Best level \(best)").font(labelFont(13)).foregroundStyle(ochre)
                }
                Spacer()
                if status == "Unsaved" { button("Save",jade) { game.save() } }
                button(muted ? "Unmute" : "Mute",muted ? ochre : sand) { game.toggle() }
                    .disabled(!game.loaded && !c.isPreview)
            }
            if ready { HStack {
                Text("\(practice ? "Practice" : "Level") \(round.index+1)  ·  \(round.bpm) BPM")
                Spacer()
                if practice { Text("Free play") }
                else {
                    HStack(spacing:4) {
                        ForEach(0..<5) { i in Image(systemName:i < (c.previewExample == "Miss" ? 4 : round.lives) ? "heart.fill" : "heart").foregroundStyle(coral) }
                    }
                }
            }.font(labelFont(14)).padding(.top,12)
            }
            HStack(spacing:16) { player(false); player(true) }
                .overlay { Impact(mark:feedback,preview:c.isPreview) }
                .padding(.top,12).padding(.bottom,ready ? 38 : 20)
            Text(!ready ? status : (active && c.isPreview ? feedback?.caption ?? "Count the pulses" : game.message.isEmpty ? "Tap Space when both drums hit" : game.message))
                .font(labelFont(18)).monospacedDigit().foregroundStyle(active && feedback?.success == false ? coral : ochre)
            if ready {
                Text(hint).font(.system(size:13,weight:.medium)).padding(.top,4)
            }
            Spacer()
            HStack(spacing:6) {
                if status == "Read failed" { button("Retry",ochre) { game.load() } }
                else if status == "Loading" { Text("Reading your best level").font(labelFont(14)) }
                else if active {
                    button("Pause",sand) { game.pause() }
                    
                } else {
                    if paused { button("Resume",jade) { game.start(game.round) } }
                    button(paused ? "Restart" : "Play",ochre) { game.start(Round()) }
                    button("Practice \(selected+1)",sand) { game.start(Round(index:selected,practice:true)) }
                    button("›",jade) { selected = (selected+1)%Round.pairs.count }.accessibilityLabel("Next practice level")
                    
                }
            }
        }
        .foregroundStyle(sand).padding(.horizontal,22).padding(.vertical,26)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Cloth(band:12))
        .focusable().focusEffectDisabled().focused($focus)
        .onAppear { focus = true }
        .onDisappear { if !c.isPreview { game.pause() } }
        .onKeyPress(phases:[.down,.repeat]) { key in
            guard key.key == .space, !key.modifiers.contains(.command) else { return .ignored }
            if key.phase == .down { game.tap() }
            return .handled
        }
    }
}
