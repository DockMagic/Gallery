import DockMagicKit
import SwiftUI

struct ShadowMatch: DockWidget {
    let id = "shadow-match"
    let name = "Shadow Match"
    let symbol = "sailboat.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Levels","Solved","Lamp flare"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:620,height:590)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { MatchTile(c:c) }
    func popup(_ c: PopupContext) -> some View { MatchPopup(c:c) }
}

func example(_ state: PreviewState, _ name: String?) -> Game {
    if state == .empty || state == .loading || state == .failed { return Game() }
    var g = Game()
    g.stars = [1,2,3,4,5,6,7,8,9,11,12]
    if name == "Lamp flare" {
        g.level = 9
        g.boards[9] = g.puzzle.home
        g.stars = Set(0...9)
    }
    if name == "Solved" {
        g.boards[0] = g.puzzle.home
        g.stars = Set(0..<20)
    }
    return g
}

struct MatchTile: View {
    let c: TileContext
    @ObservedObject private var play = Play.shared
    var body: some View {
        let game = c.isPreview ? example(c.previewState,c.previewExample) : play.game
        let h = c.size.height, w = c.size.width
        let open = c.isPopupOpen
        let radius = min(w,h)*0.22
        let stack = w/h < 1.7 || w < 81
        let size = stack ? max(11,min(h*0.44,w*0.276)) : min(h*0.38,w*0.21)
        Canvas { g, s in
            let cut = s.width * (w < 42 ? 0.45 : 0.53)
            let panel = CGRect(x:0,y:0,width:cut,height:s.height)
            let colors = [cream,gold,ink(0xc06836)]
            g.fill(Path(panel),with:.radialGradient(Gradient(colors:colors),center:CGPoint(x:panel.midX,y:panel.midY),startRadius:0,endRadius:panel.height*0.67))
            let target = outline(game.puzzle,poses:game.puzzle.home)
            let art = fit(target,panel.insetBy(dx:max(1.6,w*0.04),dy:h*0.14))
            g.fill(art,with:.color(ink(0x33171c)))
            let center = (cut+s.width)/2-0.5
            let starSize = h < 26 ? 8.2 : max(9.5,size*0.65)
            let count = Text("\(game.stars.count)").font(.system(size:size,weight:.bold,design:.rounded)).monospacedDigit().foregroundColor(cream)
            let star = Text(Image(systemName:"star.fill")).font(.system(size:starSize)).foregroundColor(gold)
            let cy = s.height/2
            if stack {
                g.draw(star,at:CGPoint(x:center,y:cy-size*0.41))
                g.draw(count,at:CGPoint(x:center,y:cy+starSize*0.54))
            } else {
                let label = g.resolve(count)
                let width = label.measure(in:s).width
                g.draw(star,at:CGPoint(x:center-width/2-1,y:cy))
                g.draw(label,at:CGPoint(x:center+starSize*0.6+1,y:cy))
            }
        }
        .frame(width:w-2,height:h-2)
        .background(LinearGradient(colors:[ink(0x72212b),ink(0x310e1e)],startPoint:.top,endPoint:.bottom))
        .clipShape(RoundedRectangle(cornerRadius:radius))
        .overlay {
            RoundedRectangle(cornerRadius:radius).strokeBorder(open ? cream : gold.opacity(c.isHovered ? 1 : 0.54),lineWidth:open ? 2 : 1)
        }
        .brightness(c.isPressed ? -0.13 : c.isHovered ? 0.1 : 0)
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .tileValue("\(game.puzzle.name), \(game.stars.count) stars")
    }
}

struct TheatreButton: ButtonStyle {
    var primary = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label
            .font(.system(size:14,weight:.semibold))
            .foregroundStyle(primary ? ink(0x391b18) : cream)
            .padding(.horizontal,13)
            .frame(height:36)
            .background(primary ? gold : ink(0x482831),in:RoundedRectangle(cornerRadius:10))
            .overlay { RoundedRectangle(cornerRadius:10).strokeBorder(gold.opacity(0.22)) }
            .brightness(configuration.isPressed ? -0.18 : 0)
            .contentShape(Rectangle())
    }
}

struct MatchPopup: View {
    let c: PopupContext
    @ObservedObject private var play = Play.shared
    @State private var picker = false
    @State private var selected = 0
    @State private var drag: DragPiece?
    @State private var light = 0.0
    @State private var motion: PieceMotion?
    @State private var phase = 0.0
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    struct DragPiece {
        let index: Int
        let scale: Double
        var pose: Pose
    }

    var game: Game { c.isPreview ? example(c.previewState,c.previewExample) : play.game }
    var puzzle: Puzzle { game.puzzle }
    var picking: Bool { picker || (c.isPreview && c.previewExample == "Levels") }
    var loading: Bool { c.isPreview ? c.previewState == .loading : !play.ready && !play.failed }
    var failed: Bool { c.isPreview ? c.previewState == .failed : play.failed }
    var poses: [Pose] {
        var p = game.poses
        if let drag { p[drag.index] = drag.pose }
        return p
    }
    var solved: Bool { drag == nil && game.score == 100 }
    var active: Int { min(selected,puzzle.blocks.count-1) }
    var body: some View {
        VStack(spacing:0) {
            header
            if picking { levels } else {
                ZStack {
                    Backdrop()
                    Puppets(puzzle:puzzle,poses:poses,active:active,solved:solved,
                            motion:motion,phase:phase)
                    Lamp(light:c.isPreview && c.previewExample == "Lamp flare" ? 1 : light)
                }
                .frame(width:588,height:398)
                .clipShape(RoundedRectangle(cornerRadius:16))
                .overlay { RoundedRectangle(cornerRadius:16).strokeBorder(gold.opacity(0.42),lineWidth:1) }
                .contentShape(Rectangle())
                .gesture(movement)
                .accessibilityLabel("Drag painted blocks or shadows to fit the dashed outline.")
                footer
            }
        }
        .frame(width:620,height:590,alignment:.top)
        .background(LinearGradient(colors:[ink(0x381924),ink(0x1f101b),ink(0x29151e)],startPoint:.top,endPoint:.bottom))
        .foregroundStyle(cream)
        .buttonStyle(TheatreButton())
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onAppear { focused = true }
        .onKeyPress(phases:[.down,.repeat]) { key in
            guard !key.modifiers.contains(.command), !picking, !solved, !loading, drag == nil else { return .ignored }
            switch key.key {
            case "q", .leftArrow: move(turn:-1)
            case "e", .rightArrow: move(turn:1)
            case .space: selected = (active+1)%puzzle.blocks.count
            case "w": move(dy:-0.5)
            case "s": move(dy:0.5)
            case "a": move(dx:-0.5)
            case "d": move(dx:0.5)
            default: return .ignored
            }
            return .handled
        }
        .onChange(of:solved) { old,won in
            guard won, !old, !reduceMotion, !c.isPreview, !loading, !picker else { return }
            withAnimation(.easeIn(duration:0.16)) { light = 1 } completion: {
                withAnimation(.easeOut(duration:1.05)) { light = 0 }
            }
        }
    }

    var header: some View {
        HStack(spacing:14) {
            Image(systemName:"theatermasks.fill").font(.system(size:24)).foregroundStyle(gold)
            Text("Shadow Match").font(.system(size:25,weight:.bold,design:.serif))
            Spacer()
            HStack(spacing:5) {
                Image(systemName:"star.fill").foregroundStyle(gold)
                Text("\(game.stars.count) / 20").monospacedDigit()
            }.font(.system(size:15,weight:.bold))
            Button { picker.toggle(); focused = true } label: {
                Label(picking ? "Back" : "Levels",systemImage:picking ? "chevron.left" : "square.grid.2x2.fill")
            }.disabled(loading || (failed && !play.ready))
        }.frame(width:584,height:66)
    }

    var footer: some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                VStack(alignment:.leading,spacing:3) {
                    Text("LEVEL \(game.level+1) OF 20").tracking(1.6).font(.system(size:11,weight:.bold)).foregroundStyle(gold)
                    Text(puzzle.name).font(.system(size:24,weight:.semibold,design:.serif))
                }
                Spacer()
                Text("\(puzzle.score(poses))%").font(.system(size:32,weight:.bold,design:.rounded)).monospacedDigit()
                    .foregroundStyle(gold)
                Text(solved ? "Solved" : "Match").font(.system(size:15,weight:.semibold))
            }
            .frame(height:68)
            if loading {
                status("Restoring your stage",symbol:"hourglass")
            } else if failed && !play.ready {
                HStack {
                    status("Couldn’t load your progress",symbol:"exclamationmark.triangle")
                    Button("Try again") { Task { await play.load() } }
                }
            } else if solved {
                HStack {
                    Button("Replay") { reset() }
                    Spacer()
                    status(game.stars.count == 20 ? "All 20 stars collected" : "Star collected",symbol:"star.fill")
                    Spacer()
                    Button {
                        if game.level == 19 { picker = true } else { choose(game.level+1) }
                    } label: {
                        Label(game.level == 19 ? "Levels" : "Next level",systemImage:"arrow.right")
                    }.buttonStyle(TheatreButton(primary:true))
                }
            } else {
                HStack(spacing:8) {
                    Button { move(turn:-1) } label: { Image(systemName:"rotate.left") }.accessibilityLabel("Rotate left (Q)")
                    Button { move(turn:1) } label: { Image(systemName:"rotate.right") }.accessibilityLabel("Rotate right (E)")
                    Spacer(minLength:0)
                    Text(failed ? "Progress couldn’t be saved" : "Drag to move  ·  Q / E to turn  ·  Space to select")
                        .font(.system(size:12,weight:.medium)).foregroundStyle(cream.opacity(0.84))
                    Spacer(minLength:0)
                    Button { reset() } label: { Label("Reset",systemImage:"arrow.counterclockwise") }
                    Button {
                        var g = game
                        if let i = g.hint() { selected = i; commit(g,index:i,duration:0.32) }
                    } label: { Label("Hint",systemImage:"lightbulb.fill") }
                    .buttonStyle(TheatreButton(primary:true)).help("Place one block")
                }
            }
        }.frame(width:580)
    }

    func status(_ title: String,symbol:String) -> some View {
        Label(title,systemImage:symbol).foregroundStyle(gold).font(.system(size:15,weight:.semibold)).frame(height:36)
    }

    var levels: some View {
        VStack(spacing:10) {
            ForEach(0..<4,id:\.self) { row in
                HStack(spacing:10) {
                    ForEach(0..<5,id:\.self) { col in
                        levelButton(row*5+col)
                    }
                }
            }
        }.padding(.top,4)
    }

    func levelButton(_ i:Int) -> some View {
        let item = Puzzle.all[i]
        return Button { choose(i) } label: {
            VStack(spacing:6) {
                HStack {
                    Text("\(i+1)").monospacedDigit()
                    Spacer()
                    Image(systemName:game.stars.contains(i) ? "star.fill":"star").foregroundStyle(gold)
                }.font(.system(size:13,weight:.bold))
                Canvas { g,s in
                    let shape = fit(outline(item,poses:item.home),CGRect(origin:.zero,size:s).insetBy(dx:3,dy:2))
                    g.fill(shape,with:.color(gold))
                }.frame(height:48)
                Text(item.name).font(.system(size:12,weight:.medium)).lineLimit(1).minimumScaleFactor(0.86)
            }
            .padding(.horizontal,8).frame(width:109,height:116)
            .background(i == game.level ? ink(0x773732) : ink(0x48232b),in:RoundedRectangle(cornerRadius:12))
            .overlay { RoundedRectangle(cornerRadius:12).strokeBorder(gold.opacity(i == game.level ? 1 : 0.23),lineWidth:i == game.level ? 2 : 1) }
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    func commit(_ next:Game, index:Int, duration:Double) {
        let before = poses[index]
        let after = next.poses[index]
        drag = nil
        play.update(next)
        focused = true
        guard before != after, !reduceMotion else { motion = nil; return }
        let end = phase + 1
        motion = PieceMotion(index:index,from:before,end:end)
        withAnimation(.easeInOut(duration:duration)) { phase = end }
    }

    func reset() {
        motion = nil
        var g = game
        g.boards[g.level] = nil
        selected = 0
        drag = nil
        play.update(g)
        focused = true
    }

    func choose(_ index:Int) {
        var g = game
        motion = nil
        g.level = index
        drag = nil
        selected = 0
        play.update(g)
        picker = false
        focused = true
    }

    func move(dx: Double = 0,dy: Double = 0,turn: Int = 0) {
        var g = game
        var p = g.poses[active]
        p.x += dx
        p.y += dy
        p.turn = (p.turn+turn+4)%4
        g.set(active,p)
        commit(g,index:active,duration:turn == 0 ? 0.09 : 0.18)
    }

    func hit(_ point: CGPoint) -> DragPiece? {
        let map = point.y < 228 ? wallMap : woodMap
        let order = [active] + poses.indices.reversed().filter { $0 != active }
        for margin in [0.0,8.0] {
            for i in order {
                let face = polygon(puzzle.blocks[i].polygon(poses[i])).applying(map)
                if face.contains(point) || (margin > 0 && face.strokedPath(StrokeStyle(lineWidth:2*margin)).contains(point)) {
                    return DragPiece(index:i,scale:map.a,pose:poses[i])
                }
            }
        }
        return nil
    }

    var movement: some Gesture {
        DragGesture(minimumDistance:0)
            .onChanged { value in
                guard !solved, play.ready, var d = drag ?? hit(value.startLocation) else { return }
                focused = true
                motion = nil
                selected = d.index
                var p = game.poses[d.index]
                p.x += value.translation.width/d.scale
                p.y += value.translation.height/d.scale
                d.pose = puzzle.blocks[d.index].bounded(p)
                drag = d
            }
            .onEnded { _ in
                guard let d = drag else { return }
                var g = game
                let snap = puzzle.blocks[d.index].settled(d.pose, assist:d.pose != g.poses[d.index])
                g.set(d.index,snap)
                commit(g,index:d.index,duration:0.12)
            }
    }
}
