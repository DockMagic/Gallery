import DockMagicKit
import SwiftUI

struct SwitchboardRush: DockWidget {
    let id = "switchboard-rush"
    let name = "Switchboard Rush"
    let symbol = "phone.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["In play","Out of fuses"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:464,height:508)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { RushTile(c:c) }
    func popup(_ c: PopupContext) -> some View { RushPopup(c:c) }
}

struct RushTile: View {
    let c: TileContext
    @ObservedObject var book = RecordBook.shared
    var body: some View {
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let h = c.size.height
        let best = c.isPreview ? (c.previewState == .empty ? 0:42):book.best
        let wait = c.isPreview ? c.previewState == .loading:(!book.ready && !book.failed)
        let error = c.isPreview ? c.previewState == .failed:book.failed
        let value = String(best)
        let narrow = c.size.width < 62
        let frame = RoundedRectangle(cornerRadius:min(12,h*0.21))
        VStack(spacing:0) {
            if (!tiny && (!narrow || full)) || wait || error {
                Canvas { g,s in
                    let r = min(s.width/11,s.height*0.32)
                    for i in -2...2 {
                        lamp(&g,CGPoint(x:s.width/2+CGFloat(i)*2.35*r,y:s.height/2),r,error ? i == 0 : i == -1 || i == 1 || (c.isPopupOpen && i == 0),error,true)
                    }
                }.frame(height:h*(tiny ? 0.58:0.25))
            }
            if narrow && !tiny && !full && !wait && !error { Text("Best").font(.system(size:10,weight:.bold,design:.serif)) }
            if !tiny || (!wait && !error) {
            HStack(spacing:2) {
                if !full && !tiny && !wait && !error && best < 100 && !narrow {
                    Text("Best").font(.system(size:10,weight:.bold,design:.serif))
                }
                if wait || error {
                    Text(wait ? "Loading":"Retry").font(.system(size:full ? 15:10,weight:.bold,design:.serif))
                } else {
                Text(value).font(.system(size:h*(tiny ? 0.51:0.41),weight:.bold,design:.serif)).monospacedDigit()
            }
            }.lineLimit(1).minimumScaleFactor(0.78)
            }
            if full && !wait && !error { Text("BEST").tracking(1.6).font(.system(size:11,weight:.bold,design:.serif)).foregroundStyle(gold) }
        }
        .foregroundStyle(cream).padding(.horizontal,5)
        .frame(width:c.size.width-2,height:h-2)
        .background(shell,in:frame)
        .overlay(frame.strokeBorder(c.isPopupOpen ? cream:gold,lineWidth:c.isPopupOpen ? 2.5:1))
        .brightness(c.isPressed ? -0.17:c.isHovered ? 0.13:0)
        .scaleEffect(c.isPressed ? 0.94:1)
        .tileValue(wait ? "Loading":error ? "Retry":"Best " + value)
    }
}

struct RushPopup: View {
    let c: PopupContext
    @ObservedObject var book = RecordBook.shared
    @State private var game = Exchange()
    @State private var last = Date()
    @State private var finger = CGPoint.zero
    @State private var sway = 0.0
    @State private var speed = 0.0
    @Environment(\.accessibilityReduceMotion) var reduced

    var shown: Exchange {
        guard c.isPreview, let example = c.previewExample else { return game }
        var sample = Exchange()
        sample.score = 18
        if example == "In play" {
            sample.phase = .live
            sample.calls = [.init(line:1,end:3,duration:4),.init(line:4,end:0.7,duration:4)]
            sample.effects = [2:-0.2]
            sample.lives = 2
        } else { sample.phase = .finished; sample.lives = 0 }
        return sample
    }
    func tick() {
        let now = Date()
        let dt = now.timeIntervalSince(last)
        last = now
        game.advance(dt)
        if game.held != nil {
            let step = min(0.05,max(0,dt))
            speed += (-110*sway-9*speed)*step
            sway += speed*step
        }
    }
    var drag: some Gesture {
        DragGesture(minimumDistance:0).onChanged { v in
            guard game.phase == .live else { return }
            if game.held == nil {
                guard let i = row(v.startLocation,false),game.calls.contains(where:{$0.line == i}) else { return }
                game.held = i
                finger = port(i,false)
                sway = 0
                speed = 0
            }
            guard game.held != nil else { return }
            let point = CGPoint(x:min(302,max(122,v.location.x)),y:min(285,max(15,v.location.y)))
            speed = min(260,max(-260,speed+Double(finger.x-point.x)*5))
            finger = point
        }.onEnded { v in
            guard game.phase == .live else { return }
            tick()
            if game.connect(row(v.location,true)) { book.hit(game.score) }
        }
    }
    func stat(_ label:String,_ value:String) -> some View {
        HStack(spacing:7) {
            Text(label).font(.system(size:12,weight:.bold,design:.serif)).foregroundStyle(gold)
                Text(value).font(.system(size:24,weight:.bold,design:.serif)).monospacedDigit()
        }
    }
    var body: some View {
        let s = shown
        let failed = c.isPreview ? c.previewState == .failed:book.failed
        let wait = c.isPreview ? c.previewState == .loading:(!book.ready && !failed)
        let best = c.isPreview ? (c.previewState == .empty ? 0:42):book.best
        let end = s.phase == .finished
        let live = s.phase == .live
        let paused = s.phase == .paused
        VStack(spacing:0) {
            HStack(spacing:13) {
                Image(systemName:"phone.fill").rotationEffect(.degrees(135))
                Text("Switchboard Rush").font(.system(size:27,weight:.bold,design:.serif)).tracking(0.8)
                Image(systemName:"phone.fill").rotationEffect(.degrees(135))
            }.frame(height:42)
            HStack {
                stat("SCORE",String(s.score))
                Spacer()
                HStack(spacing:6) {
                    Text("FUSES").font(.system(size:12,weight:.bold,design:.serif)).foregroundStyle(gold)
                    ForEach(0..<3,id:\.self) { i in
                        RoundedRectangle(cornerRadius:3).fill(metal).frame(width:13,height:24)
                            .overlay(Rectangle().fill(i < s.lives ? cream:dark).frame(width:11,height:14))
                    }
                }
                Spacer()
                stat("BEST",wait || failed ? "—":String(best))
            }.padding(.horizontal,17).frame(height:43).background(dark,in:RoundedRectangle(cornerRadius:8))
            HStack {
                Text("CALLERS").frame(width:168)
                Spacer()
                Text("RECEIVERS").frame(width:168)
            }.font(.system(size:12,weight:.bold,design:.serif)).tracking(2).foregroundStyle(gold).frame(height:30)
            Panel(game:s,finger:finger,swing:min(23,max(-23,sway)),still:reduced)
                .contentShape(Rectangle()).gesture(drag)
                .background {
                    if (live || s.fizzling) && !c.isPreview {
                        if reduced {
                            TimelineView(.periodic(from:.now,by:1)) { t in
                                Color.clear.onChange(of:t.date) { _,_ in tick() }
                            }
                        } else {
                            DMAnimation(c,fps:24) { t in
                                Color.clear.onChange(of:t) { _,_ in tick() }
                            }
                        }
                    }
                }
            Spacer()
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text(failed ? "Record unavailable":wait ? "Reading your record":end ? "Out of fuses":paused ? "Round paused":"Drag a lit caller to its match")
                        .font(.system(size:16,weight:.bold,design:.serif))
                    Text(failed ? "Retry to save your best score.":end ? "Calls connected this round · \(s.score)":"Red means one second left.")
                        .font(.system(size:13)).foregroundStyle(cream.opacity(0.83))
                }
                Spacer()
                Button {
                    if failed {
                        Task { await book.load() }
                    } else if live {
                        game.phase = .paused
                        game.held = nil
                    } else {
                        last = Date()
                        if paused { game.phase = .live } else { game.start() }
                    }
                } label: {
                    Text(failed ? "Retry":wait ? "Loading":live ? "Pause":paused ? "Resume":end ? "Play again":"Start")
                        .font(.system(size:16,weight:.bold,design:.serif))
                        .foregroundStyle(dark).frame(width:112,height:39).background(metal,in:RoundedRectangle(cornerRadius:8))
                }.buttonStyle(.plain).keyboardShortcut(.space,modifiers:[]).disabled(wait)
            }.frame(height:54)
        }
        .foregroundStyle(cream).frame(width:420,height:474)
        .frame(width:464,height:508).background(shell)
        .overlay(RoundedRectangle(cornerRadius:14).inset(by:7).stroke(gold.opacity(0.7),lineWidth:1))
        .onAppear { if !c.isPreview { game = book.round } }
        .onDisappear {
            if !c.isPreview {
                if game.phase == .live { game.phase = .paused }
                game.held = nil
                book.round = game
            }
        }
    }
}
