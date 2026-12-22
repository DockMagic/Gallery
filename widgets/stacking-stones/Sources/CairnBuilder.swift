import DockMagicKit
import SwiftUI

struct CairnBuilder: DockWidget {
    let id = "cairn-builder"
    let name = "Cairn Builder"
    let symbol = "mountain.2"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 456,height: 560),
                    min: CGSize(width: 380,height: 474),max: CGSize(width: 580,height: 680))
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Toppled"] }

    func tile(_ c: TileContext) -> some View { CairnTile(c:c) }
    func popup(_ c: PopupContext) -> some View { CairnPopup(c:c) }
}

private struct Scene {
    let run: Run
    let status: LoadState
    let active: Balance?
    let saveFailed: Bool
    var playing: Bool { status == .ready && !run.over && active == nil }
    var stones: [Pebble] { active?.stones ?? run.stack }
    @MainActor init(_ game: CairnGame, _ preview: Bool, _ state: PreviewState?, _ example: String?) {
        if preview {
            run = Run.example(empty:state == .empty || state == .loading || state == .failed,fallen:example == "Toppled")
            status = state == .loading ? .loading : state == .failed ? .failed : .ready
            active = nil
            saveFailed = false
        } else {
            run = game.status == .ready ? game.run : Run.example(empty:true,fallen:false); status = game.status; active = game.sim; saveFailed = game.writeError
        }
    }
}

private struct CairnTile: View {
    let c: TileContext
    @ObservedObject var game = CairnGame.shared
    var body: some View {
        let scene = Scene(game,c.isPreview,c.previewState,c.previewExample)
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let score = Int(scene.run.height.rounded())
            let digits = Double(String(score).count)
            let font = max(c.tier == .full ? 17.0 : 13.0,min(Double(h)*0.39,Double(w)*0.17))
            let unit = max(10,min(13,Double(h)*0.17))
            let span = font*0.66*digits+unit*1.65+2
            let show = scene.status == .ready && c.tier != .glyph && Double(w) >= span+29 && span+6 < w*0.79-min(w,h)*0.16
            let split = show ? max(Double(w)*0.46,span+5) : 0
            let g = h*0.86
            let shape = RoundedRectangle(cornerRadius:min(w,h)*0.21,style:.continuous)
            ZStack {
                Garden(mini:true,ground:g)
                if show {
                    HStack(alignment:.firstTextBaseline,spacing:1.5) {
                        Text(String(score)).font(.system(size:font,weight:.semibold,design:.rounded))
                        Text("cm").font(.system(size:unit,weight:.medium))
                    }
                    .foregroundStyle(Color.pine)
                    .fixedSize()
                    .position(x:split*0.5+2.8,y:h*0.272)
                }
                Canvas { ctx, _ in
                    let field = CGRect(x:split+3,y:h*0.10,width:w-split-7,height:g-h*0.10)
                    let x = field.midX
                    ctx.fill(Path(ellipseIn:CGRect(x:x-field.width*0.38,y:g-h*0.04,width:field.width*0.76,height:h*0.088)),with:.color(.pine.opacity(0.25)))
                    if scene.stones.isEmpty {
                        let s = scene.run.held
                        let bounds = s.local.map { $0.rotate(s.angle) }
                        let halfWidth = bounds.map { abs($0.x) }.max()!
                        let halfHeight = bounds.map { abs($0.y) }.max()!
                        let fit = min(field.width/(2*halfWidth),h*0.28/s.depth,h*0.26/halfHeight)
                        StoneArt.draw(ctx,s,x:x,y:g-h*0.36,scale:fit,small:true)
                    } else {
                        StoneArt.miniature(scene.stones,ctx,field)
                    }
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(c.isPopupOpen ? Color.pine : Color.white.opacity(c.isHovered ? 1 : 0.36),lineWidth:c.isHovered || c.isPopupOpen ? 2 : 0.7))
            .brightness(c.isHovered ? 0.045 : 0)
            .scaleEffect(c.isPressed ? 0.91 : 1)
            .tileValue(scene.status == .ready ? "\(score) centimetres" : scene.status == .loading ? "Loading cairn" : "Open to retry")
        }
    }
}

private struct Stage: View, Animatable {
    let scene: Scene
    let targetScale: Double
    var scale: Double
    var animatableData: Double {
        get { scale }
        set { scale = newValue }
    }
    var body: some View {
        Canvas { ctx, size in
            let center = size.width/2, g = size.height-12
            let stones = scene.stones
            for (i,s) in stones.enumerated() {
                let y = s.bottom
                let d = s.width*scale
                let x = center+s.p.x*scale
                let alpha = 0.36*exp(-max(0,y)*0.3)
                if alpha > 0.01 {
                    let rect = CGRect(x:x-d*0.58,y:g-scale*0.76,width:d*1.16,height:scale*1.8)
                    var shade = ctx
                    shade.translateBy(x:x,y:g)
                    shade.scaleBy(x:1,y:rect.height/rect.width)
                    shade.fill(Path(ellipseIn:CGRect(x:-rect.width/2,y:-rect.width/2,width:rect.width,height:rect.width)),with:.radialGradient(Gradient(colors:[.pine.opacity(alpha),.clear]),center:.zero,startRadius:0,endRadius:d*0.58))
                }
                // A narrow ambient shadow at the load-bearing contact.
                if i > 0 {
                    let under = stones[i-1]
                    let gap = abs(under.top-y)
                    if gap < 1.6 && abs(under.p.x-s.p.x) < (under.width+s.width)*0.35 {
                        let width = min(under.width,s.width)*scale*0.73
                        var shadow = ctx
                        shadow.translateBy(x:center+(under.p.x+s.p.x)*scale/2,y:g-y*scale)
                        shadow.scaleBy(x:1,y:0.2)
                        let area = CGRect(x:-width/2,y:-width/2,width:width,height:width)
                        let shade = Gradient(colors:[Color.black.opacity(0.33*(1-gap/1.6)),.clear])
                        shadow.fill(Path(ellipseIn:area),with:.radialGradient(shade,center:.zero,startRadius:0,endRadius:width/2))
                    }
                }
                StoneArt.draw(ctx,s,x:x,y:g-s.p.y*scale,scale:scale,small:false)
            }
            if scene.active == nil && !scene.run.over {
                let rock = scene.run.held
                let scale = min(scale,targetScale)
                let x = center+rock.p.x*scale, y = g-rock.p.y*scale
                let outline = rock.outline
                let left = center+outline.map(\.x).min()!*scale, right = center+outline.map(\.x).max()!*scale
                var guide = Path()
                guide.move(to:CGPoint(x:x,y:g-rock.bottom*scale+6))
                let end = g-scene.run.height*self.scale-7
                guide.addLine(to:CGPoint(x:x,y:end))
                ctx.stroke(guide,with:.color(.pine.opacity(0.43)),style:StrokeStyle(lineWidth:1.6,lineCap:.round,dash:[1,6]))
                if stones.isEmpty {
                    let width = rock.width*scale*0.8
                    ctx.fill(Path(ellipseIn:CGRect(x:x-width*0.5,y:g-4,width:width,height:8)),with:.color(.pine.opacity(0.16)))
                }
                if scene.playing {
                    for sign in [-1.0,1.0] {
                        let tip = (sign > 0 ? right : left)+sign*16
                        if tip > 7 && tip < size.width-7 {
                            var p = Path()
                            p.move(to:CGPoint(x:tip-sign*5,y:y-6))
                            p.addLine(to:CGPoint(x:tip,y:y))
                            p.addLine(to:CGPoint(x:tip-sign*5,y:y+6))
                            ctx.stroke(p,with:.color(.pine.opacity(0.68)),style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round))
                        }
                    }
                }
                StoneArt.draw(ctx,rock,x:x,y:y,scale:scale,small:false)
            }
        }
    }
}

private struct CairnPopup: View {
    let c: PopupContext
    @ObservedObject var game = CairnGame.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    @FocusState private var focused: Bool
    @State private var dragX: Double?
    var body: some View {
        let scene = Scene(game,c.isPreview,c.previewState,c.previewExample)
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let g = h - 116
            let zoom: Double = min((Double(w)-28)/62,(Double(g)-94)/(scene.run.ceiling+13.5))
            ZStack(alignment:.top) {
                Garden(ground:g).equatable().drawingGroup()
                Stage(scene:scene,targetScale:zoom,scale:zoom)
                    .animation(reduced ? nil : .easeInOut(duration:0.4),value:scene.run.height)
                    .frame(width:w,height:g+12)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:2).onChanged { value in
                        guard scene.playing else { return }
                        if dragX == nil { dragX = game.run.held.p.x }
                        game.run.aim((dragX ?? 0)+value.translation.width/zoom)
                    }.onEnded { _ in
                        if dragX != nil { game.release() }
                        dragX = nil
                    })
                header(scene).padding(.horizontal,21).padding(.top,17)
                controls(scene,w).frame(width:w-36,height:88).position(x:w/2,y:h-57)
                if scene.active != nil {
                    DMAnimation(c,fps:30) { time in
                        Color.clear.onChange(of:time) { _, newTime in game.frame(newTime) }
                    }
                    .allowsHitTesting(false)
                    .onAppear { if reduced { game.frame(0,instant:true) } }
                    .onChange(of:reduced) { _,v in if v { game.frame(0,instant:true) } }
                }
            }
            .foregroundStyle(Color.pine)
            .frame(width:w,height:h)
            .focusable().focusEffectDisabled().focused($focused)
            .onAppear { focused = true }
            .onDisappear { if !c.isPreview && scene.playing { game.save() } }
            .onKeyPress { press in
                guard !press.modifiers.contains(.command), scene.status == .ready else { return .ignored }
                if scene.run.over && press.key == .return { game.newRun(); return .handled }
                guard scene.playing else { return .ignored }
                switch press.key {
                case .leftArrow: nudge(-1)
                case .rightArrow: nudge(1)
                case .upArrow: rotate(1)
                case .downArrow: rotate(-1)
                case .space, .return: game.release()
                default: return .ignored
                }
                return .handled
            }
        }
    }

    private func header(_ scene: Scene) -> some View {
        let best = scene.run.record
        return HStack(alignment:.top) {
            VStack(alignment:.leading,spacing:2) {
                Text("Cairn Builder").font(.system(size:21,weight:.medium,design:.serif))
                if scene.status == .ready {
                    HStack(alignment:.firstTextBaseline,spacing:5) {
                        Text("\(Int(scene.run.height.rounded()))").font(.system(size:39,weight:.medium,design:.rounded)).monospacedDigit()
                        Text("cm").font(.system(size:18,weight:.medium))
                    }
                }
            }
            Spacer()
            HStack(spacing:10) {
                if best > 0 {
                    Canvas { ctx,size in
                        StoneArt.miniature(scene.run.portrait,ctx,CGRect(origin:.zero,size:size).insetBy(dx:1,dy:2))
                    }.frame(width:43,height:52)
                }
                VStack(alignment:.leading,spacing:4) {
                    Text("Tallest").font(.system(size:13,weight:.medium))
                    Text(best > 0 ? "\(Int(best.rounded())) cm" : (scene.status == .ready ? "No tower yet" : scene.status == .loading ? "Loading" : "Unavailable"))
                        .font(.system(size:best > 0 ? 19 : 14,weight:.semibold,design:.rounded))
                }
            }
            .padding(.horizontal,14).frame(height:64)
            .background(.white.opacity(0.38),in:RoundedRectangle(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(Color.pine.opacity(0.16)))
        }
    }
    private func nudge(_ sign: Double) { game.run.aim(game.run.held.p.x+sign*0.75); game.save() }
    private func rotate(_ sign: Double) { game.run.aim(game.run.held.p.x,turn:sign * .pi/36); game.save() }
    private func pair(_ move: Bool, _ width: Double) -> some View {
        HStack(spacing:2) {
            ForEach([-1,1],id:\.self) { dir in
                let left = dir < 0
                let label = move ? (left ? "Move left" : "Move right") : (left ? "Rotate left" : "Rotate right")
                Button {
                    if move { nudge(Double(dir)) } else { rotate(Double(dir)) }
                    focused = true
                } label: {
                    Image(systemName:move ? (left ? "arrow.left" : "arrow.right") : (left ? "arrow.counterclockwise" : "arrow.clockwise"))
                        .font(.system(size:18,weight:.medium))
                        .frame(width:width,height:45).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel(label).help(label)
            }
        }
        .background(Capsule().fill(.white.opacity(0.60)))
        .clipShape(Capsule()).overlay(Capsule().strokeBorder(Color.pine.opacity(0.21)))
    }
    private func primary(_ label: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Label(label,systemImage:symbol).font(.system(size:16,weight:.semibold))
                .padding(.horizontal,18).frame(minWidth:105,minHeight:46)
                .foregroundStyle(Color(ink:0xfff9e9))
                .background(Color.pine,in:Capsule())
        }.buttonStyle(.plain)
    }
    @ViewBuilder private func controls(_ scene: Scene, _ w: Double) -> some View {
        VStack(spacing:12) {
            if scene.status == .failed {
                Text("Couldn’t load your cairn.")
                primary("Try again","arrow.clockwise") { game.load() }
            } else if scene.status == .loading {
                Text("Preparing the garden").font(.system(size:18,design:.serif))
            } else if scene.run.over {
                if scene.saveFailed {
                    Button("Couldn’t save · Try again") { game.save() }.buttonStyle(.plain)
                } else {
                    Text("Your tower toppled").font(.system(size:19,design:.serif))
                }
                primary("Build again","arrow.counterclockwise") { game.newRun(); focused = true }
            } else {
                if scene.saveFailed {
                    Button("Couldn’t save · Try again") { game.save() }.buttonStyle(.plain)
                } else {
                    Text(scene.playing ? "Drag and release to drop, or use the controls" :
                            scene.active?.fallen == true ? "Toppling…" : "Finding balance…")
                }
                HStack(spacing:12) {
                    let width = min(60,(w-180)/4)
                    pair(true,width)
                    primary("Drop","arrow.down") { game.release(); focused = true }
                    pair(false,width)
                }
                .disabled(!scene.playing).opacity(scene.playing ? 1 : 0.55)
            }
        }.font(.system(size:14,weight:.medium))
    }
}
