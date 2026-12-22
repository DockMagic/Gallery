import DockMagicKit
import SwiftUI

struct HeightGarden: DockWidget {
    let id = "height-garden"
    let name = "Height Garden"
    let symbol = "leaf.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Pencil", "Sightline", "Check", "Solved"] }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width:650,height:640),
                    min: CGSize(width:576,height:576),max: CGSize(width:720,height:700))
    }
    func tile(_ c: TileContext) -> some View { HeightGardenTile(c:c) }
    func popup(_ c: PopupContext) -> some View { HeightGardenPopup(c:c) }
}

struct HeightGardenTile: View {
    let c: TileContext
    @ObservedObject private var model = GardenModel.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let empty = c.previewState == .empty || c.previewState == .loading || c.previewState == .failed
        let game = c.isPreview ? GardenGame.preview(c.previewExample,empty:empty) : model.book.current
        let small = min(c.size.width,c.size.height)
        let failed = c.isPreview ? c.previewState == .failed : model.failed
        let loading = c.isPreview ? c.previewState == .loading : !model.ready && !failed
        ZStack {
            let shape = RoundedRectangle(cornerRadius:small*0.23,style:.continuous)
            if c.isHovered || c.isPressed || c.isPopupOpen {
                shape.fill(c.isPressed ? Color.pine.opacity(0.65) : .white.opacity(0.24))
                    .overlay(shape.strokeBorder(c.isPopupOpen ? Color.gold : .clear,lineWidth:1.6))
            }
            GardenScene(game:game,mini:true,animatableData:Growth(game))
                .id(game.n)
                .animation(reduced || !c.dockVisible || c.isPreview ? nil : .easeInOut(duration:0.28),value:game.beds)
                .padding(small*0.052)
            if failed || loading || game.solved {
                Image(systemName:failed ? "exclamationmark" : loading ? "hourglass" : "checkmark")
                    .font(.system(size:max(10,small*0.22),weight:.bold))
                    .foregroundStyle(failed ? .white : .pine)
                    .frame(width:max(14,small*0.35),height:max(14,small*0.35))
                    .background(failed ? Color(garden:0xb43727) : .gold,in:Circle())
            }
        }
        .scaleEffect(c.isPressed ? 0.91 : 1)
        .padding(1)
        .tileValue(failed ? "Storage unavailable" : loading ? "Opening garden" : game.solved ? "Garden complete" : "\(game.planted) of \(game.n*game.n) planted")
    }
}

private struct GardenButton: ButtonStyle {
    var selected = false
    var primary = false
    @State private var over = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(primary ? Color.linen : .pine)
            .background {
                RoundedRectangle(cornerRadius:12,style:.continuous)
                    .fill(primary ? (over ? Color(garden:0x25614a) : .pine) : selected ? .gold : .linen.opacity(over ? 1 : 0.79))
                    .shadow(color:.pine.opacity(0.13),radius:1,y:1.5)
            }
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .onHover { over=$0 }
    }
}

struct HeightGardenPopup: View {
    let c: PopupContext
    @ObservedObject private var model = GardenModel.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var hovered: Int?
    @State private var tool: PlantTool = .grow
    @State private var checking = false
    @State private var help = false
    @State private var confirm = false
    @State private var pinned: Int?

    private var blank: Bool { c.previewState == .empty || c.previewState == .loading || c.previewState == .failed }
    private var game: GardenGame {
        c.isPreview ? .preview(c.previewExample,empty:blank) : model.book.current
    }
    private var daily: Bool { c.isPreview ? c.previewExample == "Sightline" : model.book.daily }
    private var failed: Bool { c.isPreview ? c.previewState == .failed : model.failed }
    private var loading: Bool { c.isPreview ? c.previewState == .loading : !model.ready && !failed }
    private var active: PlantTool { c.previewExample == "Pencil" ? .pencil(3) : tool }
    private var target: Int? { c.previewExample == "Sightline" ? -7 : (hovered ?? 0) < 0 ? hovered : (pinned ?? hovered) }
    private var checked: Bool { checking || c.previewExample == "Check" }
    private var pencil: Bool { if case .pencil = active { return true }; return false }

    var body: some View {
        let board = game
        ZStack {
            RadialGradient(colors:[Color(garden:0xfffce3),Color(garden:0xe2f1d6),Color(garden:0xb5dac7)],
                           center:.init(x:0.44,y:0.36),startRadius:10,endRadius:max(c.size.width,c.size.height)*0.78)
            VStack(spacing:0) {
                header
                GeometryReader { proxy in
                    let map = PlotMap(proxy.size,board.n)
                    GardenBorder(looking:(target ?? 0) < 0)
                    GardenScene(game:board,hover:target,checked:checked,animatableData:Growth(board))
                        .id("\(board.n)-\(board.seed)-\(daily)")
                        .animation(reduced || c.isPreview ? nil : .easeInOut(duration:0.29),value:board.beds)
                        .contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case .active(let p):
                                let hit = map.hit(p,game:board)
                                if hovered != hit { hovered=hit }
                            case .ended: hovered=nil
                            }
                        }
                        .onTapGesture { p in
                            if let i = map.hit(p,game:board) {
                                if i < 0 { pinned = pinned == i ? nil : i }
                                else {
                                    pinned=nil
                                    checking=false
                                    model.update { $0.current.play(i,tool) }
                                }
                            } else { pinned=nil }
                        }
                }
                status(board)
                controls(board).padding(.top,11)
            }
            .padding(.vertical,19)
            .padding(.horizontal,20)
            .disabled(loading || failed || confirm || help)
            if loading || failed {
                ZStack {
                    RadialGradient(colors:[Color(garden:0xfffce3),Color(garden:0xc0e1cc)],
                                   center:.center,startRadius:10,endRadius:c.size.width*0.69)
                    GardenBorder(looking:false).padding(32)
                    VStack(spacing:14) {
                        Text("Height Garden").font(.system(size:29,weight:.bold,design:.serif))
                        GardenScene(game:board,mini:true,animatableData:Growth(board))
                            .frame(width:c.size.width*0.47,height:c.size.height*0.42)
                        if failed {
                            Text(model.ready && !c.isPreview ? "Couldn’t save this garden." : "Couldn’t open your garden.")
                            Button { model.retry() } label: { Text("Try again").padding(11) }
                                .buttonStyle(GardenButton(primary:true))
                        } else {
                            Label("Opening your garden",systemImage:"hourglass")
                        }
                    }
                }
            } else if help || confirm { dialog }
        }
        .font(.system(size:14,weight:.semibold,design:.rounded))
        .foregroundStyle(Color.pine)
        .buttonStyle(GardenButton())
        .onAppear { if !c.isPreview { model.syncDay() } }
        .onChange(of:model.book.day) { _,_ in if daily { clear() } }
    }

    private func clear() {
        tool = .grow
        hovered=nil
        pinned=nil
        checking=false
        confirm=false
    }
    private var header: some View {
        HStack(spacing:9) {
            Text("Height Garden").font(.system(size:27,weight:.bold,design:.serif)).tracking(-0.7)
            Button { help=true } label: {
                Image(systemName:"questionmark.circle").font(.system(size:18)).frame(width:26,height:32)
            }.buttonStyle(.plain).accessibilityLabel("How to play").help("How to play")
            Spacer(minLength:2)
            HStack(spacing:2) {
                ForEach(4...6,id:\.self) { n in
                    let chosen = n == game.n
                    Button {
                        clear()
                        model.update { $0.size = n }
                    } label: {
                        Text("\(n)×\(n)").monospacedDigit().foregroundStyle(chosen ? Color.linen : .pine)
                            .frame(width:46,height:30)
                            .background(chosen ? Color.pine : .clear,in:RoundedRectangle(cornerRadius:9))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }.padding(3).background(Color.linen.opacity(0.74),in:RoundedRectangle(cornerRadius:12))
            Button {
                clear()
                model.update { $0.daily.toggle() }
            } label: {
                HStack(spacing:5) {
                    Image(systemName:daily ? "sun.max.fill" : "sun.max")
                    Text("Daily")
                }.frame(width:82,height:36)
            }.buttonStyle(GardenButton(selected:daily)).help(daily ? "Return to practice" : "Open today’s puzzle")
            Button {
                if daily { clear(); model.update { $0.daily=false } }
                else if game.canUndo && !game.solved { confirm=true }
                else { startNew() }
            } label: {
                Image(systemName:daily ? "arrow.uturn.left" : "arrow.triangle.2.circlepath")
                    .font(.system(size:16,weight:.semibold)).frame(width:36,height:36)
            }.accessibilityLabel(daily ? "Return to practice" : "New garden")
                .help(daily ? "Return to practice" : "New garden")
        }
    }
    private func startNew() {
        clear()
        model.update { $0.fresh() }
    }

    private func status(_ board: GardenGame) -> some View {
        HStack(spacing:6) {
            Image(systemName:board.solved ? "checkmark.seal.fill" : "leaf.fill")
            Text("\(board.planted) of \(board.n*board.n) planted").monospacedDigit()
            Spacer(minLength:4)
            if let i=target, i < 0 {
                let count=board.visible(-1-i,in:board.beds).count
                Image(systemName:"eye.fill")
                Text("\(count) visible  ·  Goal \(board.clues[-1-i])")
            } else if board.solved {
                Text(daily ? "Today’s garden is complete!" : "Garden complete!")
            } else if checked {
                let count=board.mistakes.count
                Text(count == 0 ? (board.planted == 0 ? "Plant a hedge to check its height." : "Every planted height is correct so far.") :
                     "\(count) \(count == 1 ? "height needs" : "heights need") another look.")
                    .foregroundStyle(count == 0 ? Color.pine : Color(garden:0x9b3526))
            } else if case .pencil(let digit) = active {
                Text("Click an empty plot to add or remove \(digit).")
            } else if active == .erase {
                Text("Click a plot to clear it.")
            } else {
                Text("Click to cycle 1–\(board.n)  ·  Hover over a clue to look")
                    .foregroundStyle(Color.quiet)
            }
        }.font(.system(size:14,weight:.semibold,design:.rounded)).frame(height:22)
    }

    private func controls(_ board: GardenGame) -> some View {
        HStack(spacing:8) {
            Button {
                checking=false
                pinned=nil
                model.update { $0.current.undo() }
            } label: {
                HStack(spacing:6) {
                    Image(systemName:"arrow.uturn.backward")
                    if !pencil { Text("Undo") }
                }.frame(width:pencil ? 38 : 87,height:40)
            }.disabled(!board.canUndo).opacity(board.canUndo ? 1 : 0.55)
                .accessibilityLabel("Undo").help("Undo").keyboardShortcut("z",modifiers:.command)
            Button { tool = pencil ? .grow : .pencil(1); checking=false } label: {
                HStack(spacing:6) {
                    Image(systemName:"pencil")
                    Text("Pencil")
                }.frame(width:89,height:40)
            }.buttonStyle(GardenButton(selected:pencil))
            if pencil {
                ForEach(1...board.n,id:\.self) { d in
                    Button { tool = .pencil(d) } label: {
                        Text(String(d)).font(.system(size:17,weight:.bold,design:.rounded))
                            .frame(width:32,height:40)
                    }.buttonStyle(GardenButton(selected:active == .pencil(d)))
                }
            }
            Button { tool = active == .erase ? .grow : .erase; checking=false } label: {
                HStack(spacing:6) {
                    Image(systemName:"eraser")
                    if !pencil { Text("Erase") }
                }.frame(width:pencil ? 38 : 85,height:40)
            }.buttonStyle(GardenButton(selected:active == .erase)).accessibilityLabel("Erase").help("Erase")
            Spacer(minLength:0)
            Button { checking.toggle(); pinned=nil } label: {
                HStack(spacing:6) {
                    Image(systemName:checked ? "xmark" : "checkmark")
                    Text(checked ? "Done" : "Check")
                }.frame(width:pencil ? 88 : 108,height:40)
            }.buttonStyle(GardenButton(primary:true))
        }
    }

    private var dialog: some View {
        ZStack {
            Color.pine.opacity(0.22).onTapGesture { help=false; confirm=false }
            VStack(alignment:.leading,spacing:14) {
                if confirm {
                    Text("Start a new garden?").font(.title2.bold())
                    Text("This replaces your \(game.n)×\(game.n) practice puzzle and its notes.")
                    HStack {
                        Button { confirm=false } label: { Text("Cancel").padding(10) }
                        Button { startNew() } label: { Text("New garden").padding(10) }.buttonStyle(GardenButton(primary:true))
                    }
                } else {
                    Text("How to play").font(.system(size:24,weight:.bold,design:.serif))
                    Text("Use each height from 1 to \(game.n) once in every row and column. Click a plot to grow its hedge. One more click after \(game.n) clears it.")
                    Text("An edge number counts the hedges you can see from that side. A taller hedge hides shorter ones behind it. Hover over a clue to see visible hedges in gold. Click the clue to keep that view.")
                    Text("Choose Pencil and a number, then click an empty plot to toggle a note. Click Pencil again to plant. Check marks wrong heights with a cross.")
                    Text("Daily opens a new puzzle for each size at local midnight. Click Daily again to return to practice.")
                    Button { help=false } label: { Text("Back to the garden").padding(11) }.buttonStyle(GardenButton(primary:true))
                }
            }.fixedSize(horizontal:false,vertical:true)
                .frame(maxWidth:380,alignment:.leading).padding(24)
                .background(Color.linen,in:RoundedRectangle(cornerRadius:22))
                .shadow(color:.pine.opacity(0.2),radius:15,y:6)
        }
    }
}
