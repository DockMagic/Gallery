import SwiftUI
import DockMagicKit

struct BlotBorders: DockWidget {
    let id = "blot-borders"
    let name = "Blot Borders"
    let symbol = "drop.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var popupSizing: PopupSizing {
        let s = CGSize(width:426,height:596)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Shared game over", "Wet ink"] }
    func tile(_ c: TileContext) -> some View { ScoreTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Desk(c:c) }
}

struct ScoreTile: View {
    let c: TileContext
    @ObservedObject var model = Inkwell.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var soak: CGFloat = 1
    var body: some View {
        let m = c.isPreview ? (c.previewState == .empty ? Match() : Match.sample(c.previewExample == "Shared game over")) : model.match
        let loading = c.isPreview ? c.previewState == .loading : model.loading
        let bad = c.isPreview ? c.previewState == .failed : model.failed
        let sheet = bad || loading ? nil : m.last ?? (m.board.moves.isEmpty ? nil : m.board)
        let label = loading ? "Loading" : bad ? "Save error" : sheet == nil ? "Play" : m.last == nil ? "Score" : "Last"
        let h = c.size.height, w = c.size.width
        let wide = w > h*1.85
        let full = h >= 55
        let tiny = w < 43
        let side = wide ? h*0.69 : full ? h*0.38 : tiny ? 10 : h*0.42
        let art = ZStack {
            MapInk(board:sheet ?? Sheet(),time:c.previewExample == "Wet ink" ? 3 : soak*8,mini:true)
            if sheet == nil {
                HStack(spacing:0) {
                    ForEach(1...2,id:\.self) { n in
                        Image(systemName:"drop.fill").resizable().aspectRatio(contentMode:.fit).foregroundStyle(ink(n))
                    }
                }.scaleEffect(0.25+0.65*min(1,soak*8/3))
            }
        }.frame(width:side,height:side)
        let value = VStack(spacing:0) {
            if wide || full {
                Text(sheet == nil ? "Blot Borders" : wide && h > 70 ? "Blot Borders · \(label == "Score" ? "Score" : "Last score")" : label == "Score" ? "Score" : "Last score")
                    .font(.system(size:max(10,h*0.142),weight:.semibold,design:.serif))
            }
            if let sheet {
                HStack(spacing:0) {
                    
                    Text("\(sheet.score(1))").foregroundStyle(ink(1))
                    Text("–")
                    Text("\(sheet.score(2))").foregroundStyle(ink(2))
                }.font(.system(size:max(11,h*(wide ? 0.42 : 0.28)),weight:.bold,design:.serif))
            } else {
                Text(loading ? "Loading" : bad ? "Error" : "Play").font(.system(size:loading || bad ? min(15,max(10,h*0.18)) : max(11,h*(wide ? 0.4 : 0.25)),weight:.bold,design:.serif))
            }
        }.fixedSize()
        ZStack {
            Paper()
            if wide { HStack(spacing:h*0.11) { art; value } }
            else if full { VStack(spacing:1) { art; value } }
            else if tiny {
                VStack(spacing:-2) {
                    if let sheet {
                        HStack(spacing:1) {
                            Image(systemName:"drop.fill").resizable().frame(width:7,height:9).foregroundStyle(ink(1)).scaleEffect(0.1+0.9*min(1,soak*8/3))
                            Text(label == "Score" ? "Now" : label).font(.system(size:10,weight:.bold)).fontWidth(.compressed)
                        }
                        Text("\(sheet.score(1))–\(sheet.score(2))").font(.system(size:11,weight:.bold)).fontWidth(.condensed)
                    } else {
                        art
                        Text(loading ? "Loading" : bad ? "Error" : "Play").font(.system(size:10,weight:.bold)).fontWidth(.compressed)
                    }
                }
            } else {
                VStack(spacing:0) {
                    HStack(spacing:2) { art; Text(sheet == nil ? "Ink" : label).font(.system(size:10,weight:.bold)) }
                    value
                }
            }
        }.frame(width:w,height:h).foregroundStyle(navy)
        .clipShape(RoundedRectangle(cornerRadius:h*0.16))
        .overlay(RoundedRectangle(cornerRadius:h*0.16).strokeBorder(c.isPressed ? ink(2) : c.isPopupOpen ? ink(1) : c.isHovered ? Color.brown : navy.opacity(0.2),lineWidth:c.isPressed ? 3 : c.isHovered || c.isPopupOpen ? 2 : 1))
        .onChange(of:c.isHovered) { _,over in if over { bloom() } }
        .onChange(of:model.stamp) { _,_ in bloom() }
        .tileValue(sheet.map{"\(label) score, blue \($0.score(1)), red \($0.score(2))"} ?? label)
    }
    func bloom() {
        guard !reduced else { return }
        soak = 0
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(18))
            withAnimation(.linear(duration:1.6)) { soak = 1 }
        }
    }
}
struct Press: ButtonStyle {
    var color: Color = navy
    var active = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.serif))
            .padding(.horizontal,10).frame(height:31)
            .foregroundStyle(active || configuration.isPressed ? cream : color)
            .background(RoundedRectangle(cornerRadius:6).fill(active || configuration.isPressed ? color : cream.opacity(0.72)).shadow(color:navy.opacity(0.2),radius:1,y:1))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(color.opacity(0.55)))
    }
}
struct Desk: View {
    let c: PopupContext
    @ObservedObject var model = Inkwell.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var size = 2
    @State private var pending: Bool?
    @State private var hover: Int?
    var body: some View {
        let m = c.isPreview ? (c.previewState == .empty ? Match() : Match.sample(c.previewExample == "Shared game over")) : model.match
        let loading = c.isPreview ? c.previewState == .loading : model.loading
        let bad = c.isPreview ? c.previewState == .failed : model.failed
        let b = bad || loading ? Sheet() : m.board
        let blue = b.score(1), red = b.score(2)
        let player = b.turn == 1 ? "Blue" : "Red"
        let chosen = b.available.contains(size) ? size : b.available.first ?? 1
        let locked = loading || model.busy || m.cpu || bad || pending != nil
        VStack(spacing:9) {
            HStack {
                Text("Blot Borders").font(.custom("Georgia-Bold",size:26))
                Spacer()
                Button("Computer") { if m.canSwitch(to:false) { change(false,m) } }.buttonStyle(Press(active:!m.local))
                Button("Two players") { if m.canSwitch(to:true) { change(true,m) } }.buttonStyle(Press(active:m.local))
            }.disabled(loading || model.busy || bad || pending != nil)
            HStack {
                Text(bad || loading ? "Blue" : "Blue  \(blue)").foregroundStyle(ink(1))
                Spacer()
                Text(loading ? "Loading" : bad ? "Save unavailable" : b.done ? (blue == red ? "Draw" : blue > red ? "Blue wins" : "Red wins") : model.busy ? "Ink spreading" : m.cpu ? "Computer’s turn" : "\(player)’s turn")
                    .font(.system(size:16,weight:.bold,design:.serif))
                Spacer()
                Text(bad || loading ? "Red" : "\(red)  Red").foregroundStyle(ink(2))
            }.font(.custom("Georgia-Bold",size:20)).frame(height:27)
            ZStack {
                Pour(sheet:b,moving:model.busy && !reduced && !c.isPreview,wetPreview:c.previewExample == "Wet ink").id(model.stamp)
                if let i = hover, !locked, b.cells[i] == 0 {
                    Rectangle().fill(ink(b.turn).opacity(0.18)).frame(width:42,height:42).position(x:CGFloat(i%9)*42+21,y:CGFloat(i/9)*42+21)
                }
                LazyVGrid(columns:Array(repeating:GridItem(.fixed(42),spacing:0),count:9),spacing:0) {
                    ForEach(0..<81,id:\.self) { i in
                        Button { model.drop(Drop(at:i,size:chosen),reduced:reduced) } label: {
                            Color.clear.frame(width:42,height:42).contentShape(Rectangle())
                        }.buttonStyle(.plain).disabled(locked || b.done || b.cells[i] != 0)
                        .onHover { inside in hover = inside ? i : nil }
                        .accessibilityLabel("Row \(i/9+1), column \(i%9+1)")
                    }
                }
            }.frame(width:378,height:378)
            .background(cream.opacity(0.75))
            .overlay(Rectangle().stroke(navy.opacity(0.42)))
            .padding(5).overlay(Rectangle().stroke(navy.opacity(0.38)))
            if let target = pending {
                Text(bad ? "Replace the unreadable save?" : "Discard this game and start a new one?")
                HStack {
                    Button("Cancel") { pending = nil }
                    Button("Start new game") { restart(target,bad ? Match() : m) }.buttonStyle(Press(color:ink(2),active:true))
                }
            } else if loading {
                Text("Opening the saved board…").frame(height:71)
            } else if bad {
                Text(model.writeError ? "Couldn’t save this game." : "Your saved game couldn’t be read.")
                HStack {
                    Button("Retry") {
                        if model.writeError { model.commit(model.match); model.respond(reduced) }
                        else { model.restore() }
                    }
                    if !model.writeError { Button("Clear saved game") { pending = false } }
                }
            } else {
                if !b.done {
                    HStack(spacing:9) {
                        ForEach(1...3,id:\.self) { n in
                            let count = b.stock[max(0,b.turn-1)][n-1]
                            Button {
                                size = n
                            } label: {
                                HStack(spacing:3) {
                                    Image(systemName:"drop.fill").font(.system(size:9+CGFloat(n)*2))
                                    Text("Size \(n) · \(count) left").fixedSize()
                                }.frame(width:99)
                            }.buttonStyle(Press(color:ink(b.turn),active:n == chosen)).disabled(locked || count == 0).opacity(count == 0 ? 0.45 : 1)
                        }
                    }
                } else { Text("Final score · \(b.result)").font(.custom("Georgia-Bold",size:20)).frame(height:31) }
                HStack {
                    Button("Undo") { var copy = m; copy.undo(); model.commit(copy) }.disabled(model.busy || b.moves.isEmpty)
                    Spacer()
                    Text(b.done ? "Most squares wins" : "Pick a size, then an empty square.").font(.custom("Georgia-Italic",size:13))
                    Spacer()
                    Button("New game") { change(m.local,m) }.disabled(model.busy)
                }
            }
        }.buttonStyle(Press()).foregroundStyle(navy).font(.custom("Georgia",size:15))
        .padding(.horizontal,19).frame(maxWidth:.infinity,maxHeight:.infinity).background(Paper())
        .onChange(of:model.loading) { _, loading in if !loading && !c.isPreview { model.respond(reduced) } }
        .onAppear { if !c.isPreview { model.respond(reduced) } }
    }
    func change(_ shared: Bool,_ m:Match) {
        if m.board.done || m.board.moves.isEmpty { restart(shared,m) }
        else { pending = shared }
    }
    func restart(_ shared:Bool,_ m:Match) {
        var copy = m
        copy.restart(shared)
        model.commit(copy)
        size = 2
        pending = nil
    }
}
