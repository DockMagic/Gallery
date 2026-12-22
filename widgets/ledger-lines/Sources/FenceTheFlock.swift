import Combine
import DockMagicKit
import SwiftUI

struct FenceTheFlock: DockWidget {
    let id = "fence-the-flock"
    let name = "Fence The Flock"
    let symbol = "sun.max.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Small","Large","Mistakes","Done"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:478,height:666)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { FlockTile(c:c) }
    func popup(_ c: PopupContext) -> some View { FlockPopup(c:c) }
}

private struct FlockTile: View {
    let c: TileContext
    @ObservedObject private var game = FlockGame.shared
    var body: some View {
        let w = c.size.width, h = c.size.height
        let loading = c.isPreview ? c.previewState == .loading : game.phase == .waiting
        let failed = c.isPreview ? c.previewState == .failed : game.phase == .failed
        let done = c.isPreview ? c.previewExample == "Done" : game.book.todayDone
        let word = loading ? "Loading" : failed ? "Retry" : done ? "Done" : "Play"
        let symbol = loading ? "clock.fill" : failed ? "exclamationmark.circle.fill" : done ? "checkmark.circle.fill" : "sun.max.fill"
        let wide = c.edge == .bottom && w > h*1.53
        let glyph = c.tier == .glyph || (loading && w < 89 && h < 51) || (failed && wide && w < 78)
        let stacked = !wide && !glyph
        let full = h >= 50
        let ink: Color = done ? Color(thread:0xc5fbcf) : .honey
        let radius = min(w,h)*0.27
        let shape = RoundedRectangle(cornerRadius:radius,style:.continuous)
        let size = min(32,max(stacked && h < 36 ? 11 : 13,h*(stacked ? 0.30 : 0.37)))
        ZStack {
            shape.fill(c.isPressed ? Color(thread:0x102e28) : c.isHovered ? Color(thread:0x266250) : .pine)
            if !glyph && h >= 36 {
                shape.inset(by:2.6).stroke(ink.opacity(c.isHovered ? 1 : 0.58),style:StrokeStyle(lineWidth:1,dash:[3,3]))
            }
            if glyph {
                HStack(spacing:0) {
                    Sheep(joy:done).frame(width:w*0.55,height:h*0.85)
                    Image(systemName:symbol).font(.sewn(min(h*0.5,w*0.3))).foregroundStyle(ink)
                }
            } else if stacked {
                VStack(spacing:0) {
                    Sheep(joy:done).frame(height:h*(h < 36 ? 0.41 : 0.44))
                    Text(word).font(.sewn(size,.heavy)).foregroundStyle(ink)
                        .minimumScaleFactor(10/size).frame(width:w-10)
                }
            } else {
                HStack(spacing:1) {
                    Sheep(joy:done).frame(width:w*0.42,height:h*0.72)
                    VStack(spacing:0) {
                        if full && !loading { Text("Today").font(.sewn(max(10.5,h*0.2))).foregroundStyle(Color.cream) }
                        Text(word).font(.sewn(size,.heavy)).foregroundStyle(ink)
                            .minimumScaleFactor(10/size)
                    }.frame(width:w*0.46)
                }
            }
            shape.strokeBorder(c.isPopupOpen ? Color.honey : Color.cream.opacity(c.isHovered ? 0.8 : 0.14),lineWidth:c.isPopupOpen ? 2.2 : 1)
        }
        .frame(width:w,height:h).scaleEffect(c.isPressed ? 0.92 : 0.97)
        .tileValue("Today's puzzle, " + word)
        .onAppear { if !c.isPreview { game.rollover() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in if !c.isPreview { game.rollover() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in if !c.isPreview { game.rollover() } }
    }
}

private struct FlockPopup: View {
    let c: PopupContext
    @StateObject private var game: FlockGame
    init(c:PopupContext) {
        self.c = c
        _game = StateObject(wrappedValue:c.isPreview ? FlockGame(example:c.previewExample ?? (c.previewState == .empty ? "Start" : "Playing")) : FlockGame.shared)
    }

    var body: some View {
        let loading = c.isPreview ? c.previewState == .loading : game.phase == .waiting
        let failed = c.isPreview ? c.previewState == .failed : game.phase == .failed
        ZStack {
            LinearGradient(colors:[Color(thread:0x235245),Color.pine],startPoint:.topLeading,endPoint:.bottomTrailing)
            Wool()
            if loading || failed {
                VStack(spacing:16) {
                    Sheep().frame(width:126,height:105)
                    Text("Fence The Flock").font(.system(size:29,weight:.bold,design:.serif))
                    Text(failed ? "Couldn’t read your saved puzzles." : "Getting the fields ready…").font(.sewn(16))
                    if failed { tool("Try again","arrow.clockwise") { game.reload() } }
                }
            } else {
                VStack(spacing:0) {
                    header.frame(height:46)
                    modes.padding(.top,12)
                    FieldView(game:game).id(game.token).frame(width:438,height:438).padding(.top,12)
                    guidance.frame(height:52)
                    controls.frame(height:36)
                }
                .padding(.horizontal,20)
            }
        }
        .foregroundStyle(Color.cream)
        .buttonStyle(.plain)
        .onAppear { if !c.isPreview { game.rollover() } }
    }

    var header: some View {
        HStack(spacing:10) {
            Canvas { g,s in
                g.sprig(CGPoint(x:18,y:31),15)
                g.flower(CGPoint(x:14,y:15),12,Color.cream)
                g.flower(CGPoint(x:30,y:24),6,Color(thread:0xf38d70))
            }.frame(width:38,height:44)
            Text("Fence The Flock")
                .font(.system(size:29,weight:.bold,design:.serif))
            Spacer()
            HStack(spacing:5) {
                Sheep(joy:game.report.solved).frame(width:33,height:30)
                Text("\(game.report.matched.count) / \(game.board.numbers.count) pens")
                    .font(.sewn(15)).monospacedDigit()
            }.foregroundStyle(Color.honey)
        }
    }

    var modes: some View {
        HStack(spacing:4) {
            ForEach(GameMode.allCases,id:\.self) { m in
                let selected = m == game.book.mode
                Button { game.select(m) } label: {
                    HStack(spacing:5) {
                        if m == .daily { Image(systemName:game.book.todayDone ? "checkmark.circle.fill" : "sun.max.fill") }
                        Text(m.rawValue)
                    }
                    .font(.sewn(15))
                    .foregroundStyle(selected ? Color.cocoa : Color.cream)
                    .frame(maxWidth:.infinity).frame(height:32)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius:10).fill(Color.honey)
                            RoundedRectangle(cornerRadius:8).inset(by:3).stroke(Color.cocoa.opacity(0.45),style:StrokeStyle(lineWidth:1,dash:[3,3]))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .help(m == .daily ? "Today’s puzzle" : "\(m.side) × \(m.side) practice")
            }
        }.padding(4).background(Color(thread:0x0e302b),in:RoundedRectangle(cornerRadius:14))
    }

    var guidance: some View {
        let alert = game.book.mistakes && !game.report.wrong.isEmpty
        return VStack(spacing:3) {
            if game.saveFailed {
                Button("Couldn’t save progress. Click to retry.") { game.save() }.foregroundStyle(Color.honey)
            } else if game.report.solved {
                Text(game.book.mode == .daily ? "Today’s flock is safe!" : "Every sheep is home!").font(.sewn(18,.heavy)).foregroundStyle(Color.honey)
                Text(game.book.mode == .daily ? "Try a practice board or come back tomorrow." : "Choose New to play another field.").foregroundStyle(Color.dew)
            } else {
                Text(alert ? "Check the sheep and numbers in the pink areas." : "One number per pen. Give it exactly that many sheep.")
                    .foregroundStyle(alert ? Color(thread:0xffc3a9) : Color.cream)
                Text("Drag along lines to fence. Right-click to erase.").foregroundStyle(Color.dew)
            }
        }.font(.sewn(14,.semibold))
    }

    func tool(_ title:String,_ icon:String, action:@escaping ()->Void) -> some View {
        Button(action:action) {
            HStack(spacing:5) {
                Image(systemName:icon)
                Text(title)
            }.font(.sewn(14)).padding(.horizontal,12).frame(height:34)
                .background(Color.white.opacity(0.105),in:RoundedRectangle(cornerRadius:10))
        }
    }

    var controls: some View {
        HStack(spacing:8) {
            tool("Undo","arrow.uturn.backward") { game.undo() }
                .keyboardShortcut("z",modifiers:.command)
                .disabled(game.book.current.history.isEmpty)
            tool("Reset","arrow.counterclockwise") { game.clear() }
                .disabled(game.book.current.fences.isEmpty)
            if game.book.mode != .daily {
                tool("New","shuffle") { game.select(game.book.mode,fresh:true) }
            }
            Spacer(minLength:0)
            Toggle(isOn:Binding(get:{ game.book.mistakes },set:{ game.book.mistakes = $0; game.save() })) {
                Text("Show mistakes").font(.sewn(14))
            }.toggleStyle(.switch).tint(Color(thread:0x409578)).controlSize(.small)
        }
    }
}
