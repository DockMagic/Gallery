import DockMagicKit
import SwiftUI

struct SteppingTide: DockWidget {
    let id = "stepping-tide"
    let name = "Stepping Tide"
    let symbol = "water.waves"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Crossed"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:600,height:468)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { TideTile(c:c) }
    func popup(_ c: PopupContext) -> some View { TidePanel(c:c) }
}

func example(_ state:PreviewState?,_ won:Bool)->Game {
    var g = Game()
    if state != .empty && state != .failed && state != .loading {
        g.select(4)
        for a in (won ? g.board.solve() ?? "" : "ruu") { g.play(a) }
    }
    return g
}

struct TideTile: View {
    @Environment(\.accessibilityReduceMotion) var reduce
    let c:TileContext
    @ObservedObject var model = Lagoon.shared
    var body: some View {
        let game = c.isPreview ? example(c.previewState,c.previewExample=="Crossed") : model.game
        let bad = c.isPreview ? c.previewState == .failed : model.error
        let wait = c.isPreview ? c.previewState == .loading : !model.ready
        let p = game.position
        let status = bad ? "Error" : "Wait"
        let motion: Animation? = reduce ? nil : .easeInOut(duration:0.27)
        let art = Mosaic(board:game.board,water:Double(p.tide),walker:Double(p.x),mini:true)
            .animation(motion,value:p).id(game.level)
        Group {
            if c.tier == .full {
                if c.edge == .bottom {
                    HStack(spacing:0) {
                        art
                        VStack(spacing:0) {
                            Text(bad || wait ? status : "Tide").font(.system(size:11,weight:.bold))
                            if !bad && !wait {
                                Text(String(p.tide)).font(.system(size:min(36,c.size.height*0.44),weight:.bold,design:.rounded)).foregroundStyle(gold)
                            }
                        }
                        .frame(width:max(36,c.size.width*0.21)).frame(maxHeight:.infinity)
                        .background(navy)
                        .overlay {
                            Rectangle().inset(by:1).stroke(gold,style:StrokeStyle(lineWidth:2,dash:[3,1]))
                        }
                    }.clipShape(RoundedRectangle(cornerRadius:5))
                } else {
                    VStack(spacing:2) {
                        art.clipShape(RoundedRectangle(cornerRadius:5))
                        Text(bad || wait ? status : "Tide \(p.tide)").font(.system(size:17,weight:.bold,design:.rounded))
                    }
                }
            } else if wait || bad {
                Text(status).font(.system(size:11,weight:.bold))
            } else {
                ZStack {
                    TideColumn(tide:Double(p.tide)).animation(motion,value:p.tide)
                    Text(String(p.tide))
                        .font(.system(size:max(13,min(28,c.size.height*0.57)),weight:.heavy,design:.rounded))
                        .fixedSize().padding(.horizontal,4)
                        .background(navy,in:Capsule())
                }.background(navy).clipShape(RoundedRectangle(cornerRadius:3))
                    .accessibilityElement(children:.ignore).accessibilityLabel("Tide \(p.tide)")
            }
        }.foregroundStyle(ivory)
        .padding(2)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(navy,in:RoundedRectangle(cornerRadius:7))
        .overlay {
            RoundedRectangle(cornerRadius:7).strokeBorder(c.isPopupOpen ? gold : c.isHovered ? ivory : .clear,lineWidth:2)
        }.brightness(c.isPressed ? -0.2 : c.isHovered ? 0.07 : 0)
        .task { if !c.isPreview { await model.load() } }
    }
}

struct TidePanel: View {
    @State private var sparkle = 0.0
    let c:PopupContext
    @ObservedObject var model = Lagoon.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    func act(_ a:Character) {
        guard !c.isPreview else { return }
        model.game.play(a)
        model.save()
    }
    func select(_ i:Int) {
        guard !c.isPreview else { return }
        model.game.select(i)
        model.save()
    }
    func key(_ title:String,_ icon:String,_ action:Character,_ shortcut:KeyEquivalent,_ enabled:Bool)->some View {
        Button { act(action) } label: {
            Label(title,systemImage:icon).frame(maxWidth:.infinity).frame(height:38)
                .foregroundStyle(ivory)
                .background(enabled ? ink(0x225563) : ink(0x1b404e),in:RoundedRectangle(cornerRadius:9))
        }.buttonStyle(.plain).keyboardShortcut(shortcut,modifiers:[]).disabled(!enabled).opacity(enabled ? 1 : 0.85)
    }
    var body: some View {
        let g = c.isPreview ? example(c.previewState,c.previewExample=="Crossed") : model.game
        let bad = c.isPreview ? c.previewState == .failed : model.error
        let ready = c.isPreview ? !bad && c.previewState != .loading : model.ready
        let p = g.position
        let best = g.scores[g.level]
        VStack(spacing:10) {
            HStack {
                Text("Stepping Tide").font(.system(size:24,weight:.bold,design:.serif)).foregroundStyle(gold)
                Spacer()
                Button { select(g.level-1) } label: { Image(systemName:"chevron.left").frame(width:28,height:28) }.disabled(g.level==0).accessibilityLabel("Previous level")
                Menu("Level \(g.level+1) of 20") {
                    ForEach(Crossing.all.indices,id:\.self) { i in
                        Button("Level \(i+1)" + (g.scores[i]>0 ? " · Best \(g.scores[i])" : "")) { select(i) }
                    }
                }.fixedSize()
                Button { select(g.level+1) } label: { Image(systemName:"chevron.right").frame(width:28,height:28) }.disabled(g.level==19).accessibilityLabel("Next level")
            }.buttonStyle(.plain).disabled(!ready)
            if ready {
                HStack {
                    Text("Tide \(p.tide)").foregroundStyle(gold)
                    Spacer()
                    Text("Actions \(g.path.count)")
                    Spacer()
                    Text("Minimum \(Crossing.targets[g.level])")
                    Spacer()
                    Text(best==0 ? "Best —" : "Best \(best)")
                }.font(.system(size:15,weight:.semibold,design:.rounded)).monospacedDigit()
                Mosaic(board:g.board,water:Double(p.tide),walker:Double(p.x))
                    .animation(reduce ? nil : .easeInOut(duration:0.27),value:p)
                    .overlay {
                        if !reduce && g.won {
                            JettySparkles(board:g.board,phase:c.isPreview ? 0.5 : sparkle)
                        }
                    }
                    .onChange(of:g.won) { _, won in
                        sparkle = 0
                        if won && !reduce {
                            withAnimation(.easeOut(duration:0.58).delay(0.2)) { sparkle = 1 }
                        }
                    }.id(g.level)
                    .clipShape(RoundedRectangle(cornerRadius:12))
                HStack {
                    if bad {
                        Text("Changes aren’t saved.")
                        Button("Retry save") { model.save() }
                    } else if g.won {
                        Text(g.path.count == Crossing.targets[g.level] ? "Perfect crossing!" : "Jetty reached!")
                        Spacer()
                        if g.level<19 { Button("Next level") { select(g.level+1) }.buttonStyle(.borderedProminent) }
                        else { Text("Final jetty reached") }
                    } else if g.path.count >= 10000 {
                        Text("Action limit reached. Undo or restart.")
                    } else {
                        Text("Reach the flag. Step up or down at most one. Orange rafts rise with the tide.")
                            .font(.system(size:13))
                    }
                }.frame(height:28)
                HStack(spacing:7) {
                    key("Lower","arrow.down","d",.downArrow,p.tide>0 && !g.won && g.path.count<10000)
                    key("Raise","arrow.up","u",.upArrow,p.tide<4 && !g.won && g.path.count<10000)
                    key("Left","arrow.left","l",.leftArrow,g.board.move(p,"l") != nil && g.path.count<10000)
                    key("Right","arrow.right","r",.rightArrow,g.board.move(p,"r") != nil && g.path.count<10000)
                    key("Undo","arrow.uturn.backward","z","z",!g.path.isEmpty)
                    key("Restart","arrow.counterclockwise","s","r",!g.path.isEmpty)
                }
            } else {
                Mosaic(board:g.board,water:0,walker:0).frame(height:252).clipShape(RoundedRectangle(cornerRadius:12))
                Text(bad ? "Couldn’t open your progress. Your save is untouched." : "Opening your crossing…")
                if bad { Button("Try again") { Task { await model.load() } } }
                Spacer()
            }
        }.font(.system(size:14,weight:.semibold)).foregroundStyle(ivory)
        .padding(16).frame(width:600,height:468).background(navy)
        .task { if !c.isPreview { await model.load() } }
    }
}
