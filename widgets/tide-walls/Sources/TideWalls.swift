import DockMagicKit
import SwiftUI

struct TideWalls: DockWidget {
    let id = "tide-walls"
    let name = "Tide Walls"
    let symbol = "water.waves"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Victory","Defeat","Impact"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:440,height:540)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { TideTile(c:c) }
    func popup(_ c: PopupContext) -> some View { TidePopup(c:c) }
}

struct TideTile: View {
    let c: TileContext
    @ObservedObject var model = Shore.shared
    var body: some View {
        let (g,state) = model.face(c.isPreview,c.previewState,c.previewExample)
        let full = c.tier == .full
        let status = state == .loading ? "Wait" : state == .failed || state == .unsaved ? "Help" : g.lost ? "Lost" : g.round == 10 ? "Won" : "Play"
        let main = state == .unsaved ? "Help" : g.next.map { "Lane "+String($0.lane+1) } ?? status
        let shape = RoundedRectangle(cornerRadius:min(13,c.size.height/4))
        Miniature(game:g,main:main,full:full,ready:state == .ready)
        .frame(width:c.size.width,height:c.size.height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? coral : .white,lineWidth:c.isPopupOpen || c.isHovered ? 2.5 : 0.5))
        .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.07 : 0)
        .tileValue(main + (g.next.map { ", power "+String($0.power) } ?? "") + ", " + g.record)
    }
}

struct TidePopup: View {
    let c: PopupContext
    @ObservedObject var model = Shore.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var old: Beach?
    @State private var flutter = 0.0
    @State private var progress = 0.0

    var body: some View {
        let (game,state) = model.face(c.isPreview,c.previewState,c.previewExample)
        let impact = c.isPreview && c.previewExample == "Impact"
        let b = old ?? game
        let result: Beach = {
            var copy = game
            if impact { copy.hit() }
            return copy
        }()
        VStack(spacing:0) {
            HStack {
                Text("Tide Walls").font(roundFont(24))
                Spacer()
                if state == .ready || state == .unsaved { Text(game.record).font(roundFont(15)) }
            }.padding(.horizontal,18).frame(height:46).background(sky)
            ZStack {
                BeachArt(before:b,after:result,t:impact ? 0.24 : (b.playing || b.lost ? progress : flutter))
                    .id(b.playing || b.lost)
                    .onAppear { waveFlag(b) }

                if b.playing && old == nil && state == .ready {
                    ForEach(0..<15,id:\.self) { i in
                        Button {
                            model.update { $0.add(i) }
                        } label: {
                            Color.clear.frame(width:84,height:62).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        .accessibilityLabel("Lane \(i%5+1), wall \(i/5+1), \(b.cells[i]) blocks. Add sand")
                        .disabled(b.cells[i] == 4 || b.placements.count == 4)
                        .position(x:44+88*CGFloat(i%5),y:236-64*CGFloat(i/5))
                    }
                }
            }.frame(width:440,height:330)
            VStack(spacing:10) {
                if state == .failed {
                    Text("Couldn’t read your saved game").font(roundFont(19))
                    Text("Your save is untouched. Try opening it again.")
                    primary("Retry") { model.load() }
                } else if state == .loading {
                    Text("Opening your beach…").font(roundFont(20))
                    Text("Checking for a saved game")
                } else if state == .unsaved {
                    Text("Changes are only in memory")
                    primary("Retry save") { model.update { _ in } }
                } else if b.playing {
                    HStack(spacing:8) {
                        ForEach(b.round..<min(10,b.round+3),id:\.self) { i in
                            let w = b.waves[i]
                            VStack(spacing:2) {
                                Text("Wave \(i+1) of 10").font(roundFont(12))
                                Text("Lane \(w.lane+1) · Power \(w.power)").font(roundFont(13))
                            }.frame(maxWidth:.infinity).frame(height:47)
                            .foregroundStyle(i == b.round ? Color.white : navy)
                            .background(i == b.round ? ocean : sky.opacity(0.45),in:RoundedRectangle(cornerRadius:12))
                        }
                    }
                    Text(old != nil || impact ? "Wave rolling in" : b.placements.count == 4 ? "All four scoops placed" : "Click a stack or empty spot to build up to four high.")
                    HStack {
                        Text(b.placements.count == 3 ? "1 scoop left" : "\(4-b.placements.count) scoops left")
                        Button("Undo") { model.update { $0.undo() } }
                            .buttonStyle(.plain).padding(8).background(sand,in:Capsule())
                            .disabled(b.placements.isEmpty)
                        Spacer()
                        primary("Send wave") { send(b) }
                    }.disabled(old != nil)
                } else {
                    Text(b.lost ? "Castle fell on wave \(b.round)" : b.round == 10 ? "Your flag is still flying!" : "Build your sandcastle").font(roundFont(19))
                    Text(b.lost ? "The tide swept past all three walls. Try reinforcing the shore first to protect the stacks on either side." : b.round == 10 ? "You held back all ten waves. Each surviving sand block earned one point." : "Place four scoops each turn. Excess power moves inland and half spills to each side. Every block left scores a point if you survive.")
                        .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                    primary(b.round == 0 ? "Start game" : "Play again") { model.update { $0.start() } }
                }
            }.font(roundFont(14)).padding(.horizontal,14).frame(width:440,height:164)
        }.foregroundStyle(navy).background(Color(red:1,green:0.98,blue:0.91))
    }
    func primary(_ title:String, action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Text(title).font(roundFont(16)).padding(.horizontal,24).frame(height:40)
                .foregroundStyle(.white).background(navy,in:Capsule())
        }.buttonStyle(.plain)
    }
    func waveFlag(_ b:Beach) {
        flutter = 0
        guard !b.playing, !b.lost, !reduced, !c.isPreview else { return }
        withAnimation(.linear(duration:1.6)) { flutter = 1 }
    }
    func send(_ b: Beach) {
        guard old == nil, model.game == b else { return }
        model.update { $0.hit() }
        guard !reduced else { return }
        old = b
        withAnimation(.linear(duration:1.25)) { progress = 1 } completion: {
            old = nil
            progress = 0
        }
    }
}
