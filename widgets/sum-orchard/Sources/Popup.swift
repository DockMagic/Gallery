import SwiftUI
import DockMagicKit
import Combine

struct OrchardPopup: View {
    let c: PopupContext
    @ObservedObject var store = OrchardStore.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var flight = [Int]()
    @State private var flightDay: Int?
    @State private var phase = 0
    @State private var animation: Task<Void,Never>?
    @State private var hover: Int?
    var game: Harvest {
        if !c.isPreview { return store.game }
        if c.previewState == .empty || c.previewState == .loading { return sampleGame(0) }
        return sampleGame(c.previewExample == "Complete" ? 5 : 2)
    }
    func reset() {
        animation?.cancel()
        flight = []
        flightDay = nil
        phase = 0
        hover = nil
    }
    func select(_ i:Int) {
        var h = game
        guard flight.isEmpty, h.pick(i) else { return }
        hover = nil
        flightDay = h.day
        flight = game.picks + [i]
        let over = h.picks.isEmpty
        store.save(h)
        animation = Task { @MainActor in
            @MainActor func stage(_ n:Int,_ time:Double,_ curve:Animation) async {
                guard !Task.isCancelled else { return }
                withAnimation(reduced ? nil : curve) { phase = n }
                try? await Task.sleep(for:.seconds(time))
            }
            await Task.yield()
            if !reduced {
                await stage(1,0.28,.easeIn(duration:0.28))
                await stage(2,0.11,.easeOut(duration:0.11))
                await stage(3,0.13,.easeIn(duration:0.13))
            } else { phase = 3 }
            if over {
                await stage(4,0.32,.easeInOut(duration:0.28))
                if !reduced {
                    await stage(5,0.31,.easeIn(duration:0.31))
                    await stage(6,0.43,.easeOut(duration:0.43))
                }
            }
            if !Task.isCancelled { reset() }
        }
    }

    func origin(_ i:Int, count:Int) -> CGPoint {
        let x:CGFloat = i%2 == 0 ? 96 : 300
        let j = i/2
        let n = (count + 1 - i%2)/2
        let dx:CGFloat = n == 3 ? [-34,34,0][j] : n == 4 ? [-34,34,-34,34][j] : [-34,34,-55,0,55][j]
        return CGPoint(x:x+dx,y:j < 2 ? 55 : 117)
    }
    func fruit(_ i:Int, board:Board, ids:[Int]) -> some View {
        let index = ids.firstIndex(of:i)
        let home = origin(i,count:board.values.count)
        let active = index != nil && (flight.isEmpty || i != flight.last || phase > 0)
        let back = phase == 6
        let slot = CGFloat(index ?? 0) - CGFloat(ids.count-1)/2
        let dx = slot * min(33,200/CGFloat(ids.count))
        let bounce:CGFloat = phase == 2 && flight.last == i ? -13 : 0
        let tipped = phase == 4 && !reduced
        let landing = CGPoint(x:198+dx+(tipped ? 21 : 0),y:200+bounce+(tipped ? dx*0.38-31 : 0))
        let roll = CGPoint(x:home.x < 198 ? 36+CGFloat(i)*4 : 312+CGFloat(i)*5,y:248-CGFloat(i)*3)
        let pos = !active || back ? home : phase == 5 ? roll : landing
        let diameter:CGFloat = active && !back ? min(32,210/CGFloat(ids.count)) : 49
        return Button { select(i) } label: {
            Citrus(value:board.values[i],size:diameter)
                .scaleEffect(hover == i && !active ? 1.08 : 1)
        }.buttonStyle(.plain)
        .onHover { inside in hover = inside ? i : nil }
        .allowsHitTesting(store.ready && index == nil && flight.isEmpty && !game.won)
        .accessibilityLabel("Pick \(board.values[i])")
        .accessibilityHidden(index != nil || game.won)
        .rotationEffect(.degrees(active && phase >= 5 ? (home.x < 198 ? -1 : 1) * (back ? 360 : 175) : 0))
        .position(pos).zIndex(active ? 3 : 1)
    }

    var body: some View {
        let h = game
        let b = h.board
        // A new day can replace the board before onChange cancels the animation.
        let ids = flightDay == h.day ? flight : h.picks
        let total = ids.reduce(0) { $0 + b.values[$1] }
        let over = total > b.target
        let done = h.scores.count == 5
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        let error = !c.isPreview && store.failed
        VStack(spacing:0) {
            HStack {
                Citrus(value:0,size:29).rotationEffect(.degrees(-15))
                Text("Sum Orchard").font(.system(size:31,weight:.black,design:.serif))
                Spacer()
                Apples(count:h.scores.count,width:100)
            }.frame(height:42)
            HStack {
                Text("Round \(h.round+1) of 5").font(heavy(14))
                Spacer()
                Text(over ? "Too many! Try again." : h.won ? "Exact match!" : "Match \(b.target) in as few picks as possible.")
                    .font(heavy(13))
            }.frame(height:32)
            ZStack {
                Grove()
                Crate(total:total,target:b.target)
                    .rotationEffect(.degrees(phase == 4 && !reduced ? 23 : 0),anchor:.top).offset(y:phase == 4 && !reduced ? -31 : 0)
                    .position(x:198,y:249).zIndex(2)
                ForEach(b.values.indices,id:\.self) { i in fruit(i,board:b,ids:ids) }
            }.frame(width:396,height:294).padding(.vertical,6)
            HStack {
                if error {
                    Text("Progress unsaved").font(heavy(14))
                    Spacer()
                    action("Retry") { if store.ready { store.save(h) } else { Task { await store.start() } } }
                } else if loading {
                    Text("Opening today’s orchard").font(heavy(15))
                } else if done {
                    VStack(alignment:.leading) {
                        Text("All five solved!").font(heavy(19))
                        Text("\(h.scores.reduce(0,+)) picks · Best possible 14").font(heavy(13))
                    }
                    Spacer()
                    Text("More tomorrow").font(heavy(14))
                } else if h.won {
                    Text("\(h.picks.count) picks · Best possible \(b.counts.min() ?? 0)").font(heavy(15))
                    Spacer()
                    action("Next round →") {
                        var next = h
                        next.picks = []
                        next.won = false
                        store.save(next)
                    }
                } else {
                    Text("\(ids.count) \(ids.count == 1 ? "pick" : "picks")").font(heavy(17))
                    Spacer()
                    if !over { Text("\(b.target-total) to go").font(heavy(15)) }
                    Spacer()
                    action("↶ Undo") {
                        var next = h
                        _ = next.picks.popLast()
                        store.save(next)
                    }.disabled(ids.isEmpty)
                }
            }.frame(height:52).allowsHitTesting(flight.isEmpty)
        }.foregroundStyle(ink).frame(width:396,height:432)
        .allowsHitTesting(!loading || error)
        .background(paper.padding(-16))
        .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(ink,lineWidth:3).padding(-11).allowsHitTesting(false))
        .frame(width:428,height:464)
        .task { if !c.isPreview { await store.start(); store.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in store.refresh() }
        .onChange(of:store.game.day) { _,_ in reset() }
        .onDisappear { reset() }
    }
    func action(_ label:String,_ run:@escaping ()->Void) -> some View {
        Button(action:run) {
            Text(label).font(heavy(15)).foregroundStyle(paper).padding(.horizontal,20)
                .frame(height:38).background(ink,in:Capsule())
        }.buttonStyle(.plain)
    }
}
