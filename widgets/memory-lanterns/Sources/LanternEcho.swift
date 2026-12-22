import DockMagicKit
import SwiftUI

struct LanternEcho: DockWidget {
    let id = "lantern-echo"
    let name = "Lantern Echo"
    let symbol = "sparkles"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:432,height:500)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Eight","Complete"] }
    func tile(_ c: TileContext) -> some View { EchoTile(c:c) }
    func popup(_ c: PopupContext) -> some View { EchoPopup(c:c) }
}

struct EchoTile: View {
    let c: TileContext
    @ObservedObject var game = EchoGame.shared
    var body: some View {
        let win = c.isPreview ? c.previewExample == "Complete" : game.board.won
        let w = c.size.width
        let h = c.size.height
        let d = min(w*0.52,h*0.68)
        let shape = RoundedRectangle(cornerRadius:min(w,h)*0.22)
        ZStack {
            sky
            ForEach(0..<2) { i in
                let y = h*(i == 0 ? 0.18 : 0.31)
                ZStack(alignment:.top) {
                    Rectangle().fill(gold).frame(width:max(0.8,d*0.045),height:y+1)
                    Lantern(lit:win).frame(width:d,height:d).offset(y:y)
                }.frame(height:h,alignment:.top).offset(x:d*(i == 0 ? -0.44 : 0.44))
            }
        }
        .frame(width:w,height:h)
        .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.13 : 0)
        .clipShape(shape)
        .overlay(shape.strokeBorder(gold.opacity(c.isPopupOpen ? 1 : 0.25),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.91 : 0.96)
        .tileValue(win ? "Board complete" : "Find the pairs")
    }
}

struct EchoPopup: View {
    let c: PopupContext
    @ObservedObject var game = EchoGame.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var state: RoundState {
        if !c.isPreview { return game.board }
        var s = RoundState(c.previewExample == "Complete" ? 16 : c.previewExample == "Eight" ? 8 : 12)
        s.cards = Array([0,2,1,3,2,3,0,1,4,5,5,4,6,7,6,7].prefix(s.cards.count))
        if c.previewState == .empty || c.previewState == .loading { return s }
        if c.previewExample == "Complete" {
            s.found = Set(s.cards)
            s.tries = 13
        } else {
            s.found = [2]
            s.first = 6
            s.tries = 4
        }
        s.best[s.cards.count] = 13
        return s
    }
    func stat(_ title:String,_ value:String) -> some View {
        VStack(spacing:1) {
            Text(value).font(.system(size:25,weight:.semibold,design:.rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.45)
            Text(title).font(.system(size:12,weight:.medium)).foregroundStyle(gold)
        }.frame(width:84)
    }
    func status(_ s:RoundState) -> String {
        if c.isPreview ? c.previewState == .loading : !game.ready { return "Preparing the lanterns" }
        if !c.isPreview && game.error { return "Local save unavailable" }
        if s.won { return "All pairs found in \(s.tries) tries!" }
        if !game.moving.isEmpty { return "A breeze swaps two lanterns" }
        if !game.miss.isEmpty { return "Different symbols · Try again" }
        if s.first != nil { return "Find the matching symbol" }
        return s.found.isEmpty ? "Light two lanterns to find a pair" : "\(s.found.count) of \(s.cards.count/2) pairs found"
    }
    var body: some View {
        let s = state
        VStack(spacing:0) {
            HStack(spacing:0) {
                Text("Lantern Echo").font(.system(size:27,weight:.semibold,design:.serif))
                Spacer()
                stat("Tries",String(s.tries))
                stat("Best",s.best[s.cards.count].map(String.init) ?? "—")
            }.frame(height:50)
            HStack {
                Text("Lanterns")
                HStack(spacing:2) {
                    ForEach([8,12,16],id:\.self) { n in
                        let chosen = n == s.cards.count
                        Button { if !chosen { game.start(n) } } label: {
                            Text(String(n)).frame(width:38,height:26)
                                .foregroundStyle(chosen ? wine : silk)
                                .background(chosen ? gold : .clear,in:Capsule())
                        }.accessibilityLabel("\(n) lanterns")
                    }
                }.padding(3).background(.black.opacity(0.28),in:Capsule())
                Spacer()
                Button { game.start(s.cards.count) } label: {
                    Label("New game",systemImage:"arrow.clockwise").padding(.horizontal,12).frame(height:32)
                        .background(wine,in:Capsule()).overlay(Capsule().stroke(gold.opacity(0.5)))
                }
            }.frame(height:52)
            board(s).frame(width:392,height:340)
            HStack {
                Image(systemName:s.won ? "trophy.fill" : game.moving.isEmpty ? "sparkles" : "wind")
                Text(status(s))
            }.foregroundStyle(gold).frame(height:32)
        }
        .buttonStyle(.plain).font(.system(size:14,weight:.semibold))
        .foregroundStyle(silk)
        .frame(width:392,height:474)
        .frame(width:432,height:500)
        .background(sky)
    }
    func board(_ s:RoundState) -> some View {
        let rows = s.cards.count/4
        let step = 328.0/Double(rows)
        let d = min(96,step-5)
        return ZStack(alignment:.topLeading) {
            Canvas { ctx,size in
                for i in 0..<62 {
                    let x = CGFloat(i*137%390)
                    let y = CGFloat(i*i*23%330)
                    let r:CGFloat = i%5 == 0 ? 2.5 : 1.4
                    ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:r,height:r)),with:.color(gold.opacity(0.45)))
                }
                for row in 0..<rows {
                    let y = 6+Double(row)*step+(step-d)/2
                    var cord = Path()
                    cord.move(to:CGPoint(x:0,y:y))
                    cord.addQuadCurve(to:CGPoint(x:392,y:y),control:CGPoint(x:196,y:y+16))
                    ctx.stroke(cord,with:.color(gold.opacity(0.7)),lineWidth:1.5)
                }
            }
            ForEach(s.order.indices,id:\.self) { id in
                let slot = s.order.firstIndex(of:id) ?? id
                let moving = game.moving.contains(id)
                let lane:CGFloat = game.moving.first == id ? -6 : moving ? 6 : 0
                piece(s,id,d,moving)
                    .modifier(Slide(slot:CGFloat(slot%4),pitch:98,lane:lane))
                    .offset(x:-d/2,y:6+Double(slot/4)*step+(step-d)/2)
                    .zIndex(lane < 0 ? 2 : moving ? 1 : 0)
            }
        }
    }
    func piece(_ s:RoundState,_ id:Int,_ d:CGFloat,_ moving:Bool) -> some View {
        let m = s.cards[id]
        let found = s.found.contains(m)
        let visible = found || s.first == id || game.miss.contains(id)
        return Button { game.tap(id,reduced:reduced) } label: {
            Lantern(lit:visible,mark:visible ? m : nil,accent:moving || s.first == id,breezeGold:game.moving.last == id)
                .frame(width:d,height:d)
                .scaleEffect(found && !s.won ? 0.86 : 1,anchor:.top)
                .opacity(found && !s.won ? 0.74 : 1)
                .keyframeAnimator(initialValue:0.0,trigger:game.taps[id]) { view, angle in
                    view.rotationEffect(.degrees(angle),anchor:.top)
                } keyframes: { _ in
                    CubicKeyframe(10,duration:0.13)
                    CubicKeyframe(-6,duration:0.23)
                    CubicKeyframe(3,duration:0.21)
                    CubicKeyframe(0,duration:0.22)
                }
                .contentShape(Rectangle())
        }.accessibilityLabel(visible ? names[m] + (found ? " matched" : "") : "Hidden lantern")
    }
}
