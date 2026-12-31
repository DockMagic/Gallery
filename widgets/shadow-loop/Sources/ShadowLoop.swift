import DockMagicKit
import SwiftUI

struct ShadowLoop: DockWidget {
    let id = "shadow-loop"
    let name = "Shadow Loop"
    let symbol = "recordingtape"
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 504, height: 594)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["By ear", "Finished", "Long tape", "Voice unavailable"] }
    func tile(_ c: TileContext) -> some View { ShadowLoopTile(c:c, model: c.isPreview ? .sample(c.previewState,c.previewExample) : .shared) }
    func popup(_ c: PopupContext) -> some View { ShadowLoopPopup(c:c, model: c.isPreview ? .sample(c.previewState,c.previewExample) : .shared) }
}

extension Player {
    static func sample(_ state: PreviewState?, _ example: String?) -> Player {
        let m = Player(preview:true)
        m.access = .ready
        if state == .loading { m.access = .loading; return m }
        if state == .failed { m.access = .failed; return m }
        if state == .empty { return m }
        var s = Session()
        s.lines = [Phrase("Can you hear the rain?"),Phrase("I left the window open.", hard:true),Phrase("It sounds like the sea."),Phrase("Let's walk along the shore."),Phrase("Bring your coat.",hard:true),Phrase("I'll meet you downstairs.")]
        s.current = s.lines[2].id
        s.round = 1
        s.step = 5
        s.quarters = 5
        s.seconds = 751
        m.stage = .speaking
        m.speakingRate = s.rate
        if example == "Voice unavailable" { m.stage = .stopped; m.failure = "No voice found. Choose an installed voice below." }
        if example == "By ear" { s.hidden = true; s.loop = true; m.stage = .gap }
        if example == "Finished" { s.finished = Date(); s.current = s.lines.last?.id; s.round = 2; m.stage = .stopped }
        if example == "Long tape" {
            s.lines = (1...99).map { Phrase("The little path leading down to the sea bends around the very last house on the hill, just before the gate. Take turn \($0).") }
            s.current = s.lines[87].id
            m.stage = .pausedVoice
        }
        m.tape = s
        return m
    }
}

struct ShadowLoopTile: View {
    let c: TileContext
    @ObservedObject var model: Player
    private var t: Session { model.tape }
    private var w: CGFloat { c.size.width }
    private var h: CGFloat { c.size.height }
    private var valid: Bool { model.access == .ready && !t.lines.isEmpty && model.failure == nil }
    private var done: Bool { t.finished != nil }
    private var main: String {
        if !valid { return w < 130 && model.status.hasSuffix("error") ? "Error" : model.status }
        if done { return "Done" }
        if c.tier != .full && t.lines.count >= 10 { return "\(t.position) of \(t.lines.count)" }
        return "\(t.position) of \(t.lines.count)"
    }
    private var label: String {
        if !valid { return "Shadow Loop" }
        if done { return ScriptRules.day(t.finished ?? Date(), now:model.day) }
        return "Sentence"
    }
    private var icon: String { done ? "arrow.counterclockwise" : model.active ? "pause.fill" : "play.fill" }
    private var deck: some View {
        MovingDeck(clock:model.clock,running:model.running,tape:t,tile:c)
    }
    private var activityLight: some View {
        Circle()
            .fill(model.active ? Color.flame : .clear)
            .overlay(Circle().strokeBorder(model.active ? Color.amber : .frost, lineWidth:1))
            .frame(width:7,height:7)
            .accessibilityHidden(true)
    }
    private func transport(_ d: CGFloat) -> some View {
        Image(systemName:icon).font(.system(size:max(10,d*0.47),weight:.bold))
            .foregroundStyle(Color.deep)
            .frame(width:d,height:d)
            .background {
                RoundedRectangle(cornerRadius:d*0.25).fill(LinearGradient(colors:[.amber,.flame],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:d*0.25).strokeBorder(Color.ivory.opacity(0.5)))
            }
    }
    private func button(_ d: CGFloat) -> some View {
        transport(d).contentShape(Rectangle()).tileAction("play",label:done ? "Replay" : model.active ? "Pause" : "Play")
    }
    private func words(_ size: CGFloat, _ sub: CGFloat, _ full: Bool) -> some View {
        VStack(spacing:0) {
            if full {
                Text(label).font(.system(size:sub, weight:.medium).width(done ? .condensed : .standard)).foregroundStyle(Color.frost)
                    .minimumScaleFactor(0.82)
            }
            Text(main).font(.system(size:valid ? size : min(size,sub+2),weight:.bold,design:full && t.lines.count <= 9 ? .rounded : .default).width(t.lines.count > 9 || !full ? .compressed : .standard))
                .monospacedDigit().foregroundStyle(valid ? Color.ivory : .amber).minimumScaleFactor(0.75)
            if valid && full && w > 205 && c.edge == .bottom && !done {
                Text(model.status + " · Round \(t.round + 1)").font(.system(size:max(10,sub*0.9),weight:.semibold).width(.condensed)).foregroundStyle(Color.amber).minimumScaleFactor(0.8)
            }
        }.lineLimit(1)
    }
    @ViewBuilder var face: some View {
        if c.edge == .bottom {
            let full = c.tier == .full
            let d = min(51,max(20,h*0.45))
            HStack(spacing:max(2,w*0.018)) {
                deck.frame(width:w * (valid ? full ? (t.lines.count > 9 ? 0.35 : w > 205 ? 0.38 : 0.407) : (t.lines.count > 9 ? 0.30 : 0.34) : 0.40))
                words(max(full ? 17 : 13,h*0.30), max(10,h*0.135),full)
                    .frame(maxWidth:.infinity)
                if valid {
                    if c.tier == .glyph { activityLight.frame(width:11,height:11) }
                    else { button(d) }
                }
            }.padding(.horizontal,max(4,w*0.04)).padding(.vertical,3)
        } else {
            let small = h < 43
            let full = c.tier == .full
            let d = max(20,min(26,w*0.26))
            if small && c.tier != .glyph && valid && t.lines.count < 10 {
                HStack(spacing:1) {
                    VStack(spacing:0) {
                        deck
                        Text(main).font(.system(size:13,weight:.bold)).fontWidth(.compressed)
                            .foregroundStyle(Color.ivory).minimumScaleFactor(0.80)
                    }
                    button(20)
                }.padding(.horizontal,2).padding(.vertical,1)
            } else {
            VStack(spacing:0) {
                HStack(spacing:1) {
                    deck
                    if valid && c.tier == .glyph { activityLight.frame(width:10,height:10) }
                    else if valid && !small { button(d) }
                    else if valid { transport(15).frame(width:20,height:20).contentShape(Rectangle()).tileAction("play",label:done ? "Replay" : model.active ? "Pause" : "Play") }
                }
                .frame(width:small ? w-5 : w-10)
                if small {
                    Text(valid ? main : model.access == .loading ? "Wait" : model.status == "Add text" ? "Add text" : "Error")
                        .font(.system(size:c.tier == .glyph ? 11 : 12,weight:.bold).width(.compressed))
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(valid ? Color.ivory : .amber)
                } else {
                    words(full ? 17 : 14,10,full)
                }
            }.padding(.horizontal,small ? 2 : 3).padding(.vertical,small ? 1 : 3)
            }
        }
    }
    var body: some View {
        let r = min(16,h*0.21)
        face.frame(width:w,height:h)
            .background(Housing(radius:r))
            .overlay {
                RoundedRectangle(cornerRadius:r,style:.continuous)
                    .strokeBorder(c.isPressed ? Color.ivory : c.isPopupOpen ? .flame : c.isHovered ? .amber : .clear,lineWidth:c.isPressed ? 3 : 1.5)
            }
            .tileValue(valid && !done ? "Sentence \(main), \(model.status)" : model.status)
    }
}

