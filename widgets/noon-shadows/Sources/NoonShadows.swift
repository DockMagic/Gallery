import DockMagicKit
import SwiftUI

struct NoonShadows: DockWidget {
    let id = "noon-shadows"
    let name = "Noon Shadows"
    let symbol = "lizard.fill"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let size=CGSize(width:536,height:542)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { NoonTile(c:c) }
    func popup(_ c: PopupContext) -> some View { NoonPopup(c:c) }
}

struct NoonTile: View {
    let c:TileContext
    @ObservedObject var session=Session.shared
    var body:some View {
        let r=c.isPreview ? Round.sample(c.previewState == .empty || c.previewState == .failed || c.previewState == .loading) : session.game
        let w=c.size.width,h=c.size.height
        let side=w/h<1.7
        let tiny=h<35
        let waiting=c.isPreview ? c.previewState == .loading : !session.ready && !session.failed
        let error=c.isPreview ? c.previewState == .failed : session.failed
        let artW=side ? w:w*(h<40 ? 0.49:0.56)
        let artH=side ? h*0.53:h
        let shape=RoundedRectangle(cornerRadius:min(12,h*0.2))
        let label="Best " + Round.display(r.best) + (r.best==1 ? " fig":" figs")
        ZStack {
            sea
            DMAnimation(c,fps:12) { t in
                Canvas { g,size in
                    g.floorTiles(size,max(12,artH*0.46))
                    let a=session.running || c.isPreview ? r.angle:r.angle+t*0.19
                    g.pillar(CGPoint(x:artW*0.17,y:artH*0.25),a,r.length,artH/133)
                    let scale=min(artW/68,artH/49)
                    g.gecko(CGPoint(x:artW*0.60,y:artH*0.51),-0.29,scale,r.heat)
                    if !side && !tiny { 
                        var f=g
                        f.translateBy(x:artW*0.85,y:artH*0.79)
                        f.scaleBy(x:h/100,y:h/100)
                        f.fig(.zero)
                    }
                }
            }.frame(width:artW,height:artH).clipped().position(x:artW/2,y:artH/2)
            VStack(spacing:0) {
                if !side && !waiting && !error {
                    Text("BEST").tracking(1.2).font(.system(size:max(10,h*0.18),weight:.heavy)).foregroundStyle(gold)
                }
                Text(waiting ? "Figs" : error ? "Retry" : (side && h>=40 ? "Best ":"")+Round.display(r.best)+(r.best==1 ? " fig":" figs"))
                    .font(.system(size:side ? max(10,h*0.22):max(12,h*0.32),weight:.bold,design:.rounded))
                    .lineLimit(1).minimumScaleFactor(0.55).foregroundStyle(cream)
            }.frame(width:(side ? w:w-artW)-6).position(x:side ? w/2:(artW+w)/2,y:side ? h*0.755:h/2)
        }.frame(width:w,height:h).clipShape(shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? gold:c.isHovered ? cream:.clear,lineWidth:2))
        .scaleEffect(c.isPressed ? 0.92:1).tileValue(label).task { if !c.isPreview { await session.load() } }
    }
}

struct NoonPopup:View {
    let c:PopupContext
    @ObservedObject var session=Session.shared
    @FocusState var focused:Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    func key(_ press:KeyPress)->KeyPress.Result {
        if press.modifiers.contains(.command) { return .ignored }
        let code:Session.KeyEquivalentCode
        switch press.key {
        case .leftArrow:code = .left
        case .rightArrow:code = .right
        case .upArrow:code = .up
        case .downArrow:code = .down
        default:return .ignored
        }
        if press.phase == .up { session.keys.remove(code) }
        else if !session.game.ended {
            if !session.running { session.toggle() }
            session.keys.insert(code)
        }
        return .handled
    }
    var body:some View {
        let r=c.isPreview ? Round.sample(c.previewState == .empty || c.previewState == .failed || c.previewState == .loading):session.game
        let error=c.isPreview ? c.previewState == .failed : session.failed
        let waiting=c.isPreview ? c.previewState == .loading : !session.ready && !session.failed
        let playing=c.isPreview ? r.started && !error && !waiting:session.running
        VStack(spacing:0) {
            HStack(spacing:10) {
                Image(systemName:"sun.max.fill").font(.system(size:26)).foregroundStyle(gold)
                Text("Noon Shadows").font(.system(size:26,weight:.bold,design:.serif))
                Spacer()
                Text(Round.display(r.score)+(r.score==1 ? " fig":" figs"))
                Text("Best "+Round.display(r.best)).foregroundStyle(gold)
            }.font(.system(size:17,weight:.bold,design:.rounded)).padding(.horizontal,20).frame(height:60)
            Canvas { g,size in
                g.floorTiles(size,64)
                for p in Round.pillars { g.pillar(p,r.angle,r.length) }
                g.fig(r.fruit)
                g.gecko(r.pos,r.heading,1,r.heat)
            }.frame(width:512,height:384).clipped()
            .overlay(Rectangle().strokeBorder(cream,lineWidth:2))
            HStack(spacing:16) {
                VStack(alignment:.leading,spacing:9) {
                    HStack {
                        Text("Heat")
                        GeometryReader { geo in
                            Capsule().fill(cream.opacity(0.22))
                            Capsule().fill(LinearGradient(colors:[gold,dye(0xff5534)],startPoint:.leading,endPoint:.trailing))
                                .frame(width:geo.size.width*r.heat)
                        }.frame(height:12)
                        Text(r.ended ? "Too hot!" : r.shaded ? "In shade":"In sun").foregroundStyle(gold)
                    }.font(.system(size:15,weight:.bold))
                    Text(waiting ? "Opening the courtyard" : error ? (session.ready && !c.isPreview ? "Save failed · Pause or resume to retry":"Could not read your record") : r.ended ? "Game over · You collected "+Round.display(r.score)+(r.score==1 ? " fig":" figs") : "Hold arrow keys to move · Cool off in shade")
                        .font(.system(size:14,weight:.medium))
                }
                Button {
                    if session.ready { session.toggle() } else { Task { await session.load() } }
                    focused=true
                } label:{
                    Text(waiting ? "Opening" : error && (!session.ready || c.isPreview) ? "Retry" : playing ? "Pause":r.ended ? "Play again":r.started ? "Resume":"Play")
                        .font(.system(size:17,weight:.bold,design:.rounded)).foregroundStyle(sea)
                        .frame(width:122,height:44)
                        .background(RoundedRectangle(cornerRadius:10).fill(gold).shadow(color:dye(0xba622b),radius:0,y:3))
                }.disabled(waiting).buttonStyle(.plain).keyboardShortcut(.space,modifiers:[])
            }.padding(.horizontal,20).frame(height:98)
        }.foregroundStyle(cream).background(sea)
        .focusable().focusEffectDisabled().focused($focused)
        .onKeyPress(phases:[.down,.up],action:key)
        .task { if !c.isPreview { await session.load() } }
        .onAppear { focused=true }
        .onDisappear { if !c.isPreview { session.pause() } }
        .onChange(of:c.isKey) { _,active in
            if !active && !c.isPreview { session.pause() }
            if active { focused=true }
        }
        .background {
            if session.running && !c.isPreview && !reduced {
                DMAnimation(c,fps:30) { seconds in
                    Color.clear.onChange(of:seconds) { _,_ in session.tick() }
                }
            }
        }
        .task(id:reduced && session.running && !c.isPreview) {
            guard reduced && !c.isPreview else { return }
            while session.running && !Task.isCancelled {
                do { try await Task.sleep(for:.milliseconds(80)) } catch { return }
                session.tick()
            }
        }
    }
}
