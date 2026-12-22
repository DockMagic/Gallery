import SwiftUI
import DockMagicKit

struct ChefPopup: View {
    let c: PopupContext
    @ObservedObject private var model = Kitchen.shared
    @State private var table = false
    @State private var timelineStart = Date()
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var preview: Cookbook {
        var book = Cookbook(scores:c.previewState == .empty ? [] : [1200,900,800,600,300])
        var r = Round(batch:Sushi.allCases + Sushi.allCases)
        switch c.previewExample {
        case "In service", "Paused":
            r.elapsed = 32.2
            r.served = 6
            r.lives = 2
            r.plate = [.roll]
            r.base = 15
        case "Empty table": return Cookbook()
        case "Served":
            r.elapsed = 0.6
            r.served = 1
            r.plate = r.ticket
            r.taken = [0,1,2]
            r.feedback = .correct
        case "Round over":
            r.elapsed = 90
            r.served = 12
            r.base = 70
            r.lives = 1
        default: return book
        }
        book.round = r
        return book
    }
    private var status: Kitchen.Status {
        if !c.isPreview { return model.status }
        if c.previewState == .loading { return .loading }
        return c.previewState == .failed ? .failed : .ready
    }
    private var running: Bool { c.isPreview ? ["In service","Served"].contains(c.previewExample ?? "") : model.running }
    private var showScores: Bool { table || c.previewExample == "High scores" || c.previewExample == "Empty table" }
    private var ready: Bool { status == .ready || status == .unsaved }
    private var display: Cookbook { c.isPreview ? preview : model.book }
    private var game: Round {
        if let active = display.round { return active }
        return Round(batch:Sushi.allCases + Sushi.allCases)
    }
    private func toggleTable() {
        if !table { model.pause() }
        table.toggle()
        focused = true
    }
    private func primary() {
        if status == .failed { model.restore() }
        else if running { model.pause() }
        else { model.play() }
        focused = true
    }
    var body: some View {
        let r = game
        VStack(spacing:0) {
            header.frame(height:64)
            if showScores {
                scoreboard
            } else {
                VStack(spacing:0) {
                    Countertop(game:r)
                    ZStack {
                        Track()
                        belt(r).allowsHitTesting(running && r.feedback == nil)
                    }.frame(width:468,height:112)
                }
                .clipShape(RoundedRectangle(cornerRadius:18,style:.continuous))
                .overlay(RoundedRectangle(cornerRadius:18,style:.continuous).strokeBorder(plum.opacity(0.11),lineWidth:1))
                controls(r)
                message(r)
            }
        }
        .padding(.horizontal,16)
        .frame(width:500,height:458,alignment:.top)
        .background(vanilla)
        .foregroundStyle(plum)
        .focusable().focusEffectDisabled().focused($focused)
        .onAppear { focused = true }
        .onDisappear { model.pause() }
        .onChange(of:c.isKey) { _, key in
            if key { focused = true } else { model.pause() }
        }
        .onKeyPress(phases:.down) { press in
            guard !press.modifiers.contains(.command), !showScores, running,
                  let n = Round.number(press.characters) else { return .ignored }
            model.pick(key:n,reduced:reduced)
            return .handled
        }
    }

    private var header: some View {
        HStack(spacing:10) {
            Toy(item:nil).frame(width:30,height:30).rotationEffect(.degrees(-9))
                .frame(width:40,height:40)
                .background(LinearGradient(colors:[ink(0xff7959),berry],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:13))
            Text("Conveyor Chef").font(roundFont(25,.heavy)).tracking(-0.6)
            Spacer()
            if ready {
                Button(action:toggleTable) {
                    HStack(spacing:7) {
                        Image(systemName:showScores ? "arrow.left":"trophy.fill")
                            .font(.system(size:15,weight:.bold)).foregroundStyle(ink(0xad550e))
                        Text(showScores ? "Back to game":"Best  \(String(display.best))").font(roundFont(14,.heavy)).monospacedDigit()
                        if !showScores { Image(systemName:"chevron.right").font(.system(size:11,weight:.bold)) }
                    }.padding(.horizontal,13).frame(height:34)
                    .background(ink(0xffe6ac),in:Capsule())
                }.buttonStyle(.plain).help(showScores ? "Back to game":"High scores")
            } else {
                Label(status == .failed ? "Scores unavailable":"Loading scores",systemImage:status == .failed ? "exclamationmark.circle":"clock")
                    .font(roundFont(13))
            }
        }
    }

    private func row(_ r: Round,_ t: Double) -> some View {
        Conveyor(game:r,time:t,reduced:reduced) { id in
            model.pick(id:id,reduced:reduced)
            focused = true
        }
    }
    @ViewBuilder private func belt(_ r: Round) -> some View {
        if !running || c.isPreview {
            row(r,r.elapsed)
        } else if reduced {
            TimelineView(.periodic(from:timelineStart,by:1)) { tick in
                let now = tick.date.timeIntervalSinceReferenceDate
                row(r,r.elapsed).onChange(of:now) { _, _ in model.tick(Kitchen.now, force:true) }
            }
        } else {
            DMAnimation(c,fps:24) { seconds in
                let now = Kitchen.now
                row(r,model.time(now)).onChange(of:seconds) { _,_ in model.tick(Kitchen.now) }
            }
        }
    }
    private func metric(_ label: String,_ value: String,_ symbol: String,_ color: Color) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Label(label,systemImage:symbol).font(roundFont(13)).foregroundStyle(color)
            Text(value).font(roundFont(25,.heavy)).monospacedDigit()
        }
    }
    private func controls(_ r: Round) -> some View {
        HStack(spacing:0) {
            metric("Time",r.clock,"clock.fill",r.remaining <= 10 ? berry : ink(0x80556a))
            Spacer()
            metric("Score",String(r.score),"star.fill",ink(0x80556a))
            Spacer()
            VStack(alignment:.leading,spacing:4) {
                Text("Lives").font(roundFont(13)).foregroundStyle(ink(0x80556a))
                HStack(spacing:4) {
                    ForEach(0..<3) { i in
                        Image(systemName:"heart.fill").font(.system(size:20))
                            .foregroundStyle(i < r.lives ? berry:ink(0xe7cfc6))
                    }
                }.frame(height:30)
            }.accessibilityElement(children:.ignore).accessibilityLabel("\(r.lives) lives")
            Spacer()
            let label = status == .failed ? "Retry" : status == .loading ? "Loading" : running ? "Pause" : r.ended ? "Play again" : display.round == nil ? "Start round" : "Resume"
            Button(action:primary) {
                Label(label,systemImage:running ? "pause.fill" : status == .failed ? "arrow.clockwise" : status == .loading ? "clock" : "play.fill")
                    .font(roundFont(17,.heavy)).foregroundStyle(.white)
                    .frame(width:158,height:48)
                    .background(LinearGradient(colors:[ink(0xff6256),ink(0xe62a4c)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:15))
                    .background(RoundedRectangle(cornerRadius:15).fill(ink(0xb21842)).offset(y:4))
            }.buttonStyle(.plain).keyboardShortcut(.defaultAction).allowsHitTesting(status != .loading)
        }.padding(.horizontal,6).frame(height:84)
    }
    private func message(_ r: Round) -> some View {
        let tip: String
        if status == .failed { tip = "Couldn’t read your saved game. Retry to load it." }
        else if status == .loading { tip = "Getting the kitchen ready" }
        else if r.ended { tip = (r.lives == 0 ? "Out of lives!" : "Time’s up!") + "   \(r.served) \(r.served == 1 ? "plate" : "plates") served  ·  \(r.score) points" }
        else if !running && display.round != nil { tip = "Paused  ·  Your plate is waiting." }
        else if r.feedback == .wrong { tip = "Wrong ingredient!   −1 life" }
        else if r.feedback == .correct { tip = "Served!   +100 points" }
        else if running { tip = "Match all three in any order. A wrong pick costs one life." }
        else { tip = "Tap the sushi or press its number to match the order." }
        return HStack(spacing:7) {
            if status == .unsaved {
                Button("Save failed · Retry") { model.save() }.buttonStyle(.plain).foregroundStyle(berry)
            } else {
                Image(systemName:r.ended ? "flag.checkered":r.feedback == .correct ? "checkmark.seal.fill" : "keyboard")
                Text(tip)
            }
        }
        .font(roundFont(14,.semibold)).foregroundStyle(ink(0x754355))
        .frame(width:468,height:34).background(ink(0xffe5cf),in:RoundedRectangle(cornerRadius:11))
    }
    private var scoreboard: some View {
        VStack(spacing:12) {
            Label("High scores",systemImage:"trophy.fill").font(roundFont(23,.heavy)).padding(.top,18)
            if display.scores.isEmpty {
                Spacer()
                HStack { ForEach(Sushi.allCases,id:\.self) { Toy(item:$0).frame(width:53,height:53) } }
                Text("Your first score goes here").font(roundFont(19))
                Text("Finish a round to enter the top five.").font(roundFont(15,.medium))
                Spacer()
            } else {
                ForEach(Array(display.scores.enumerated()),id:\.offset) { i,score in
                    HStack(spacing:14) {
                        Text("#\(i+1)").font(roundFont(17,.heavy)).frame(width:40)
                        Toy(item:Sushi.allCases[i]).frame(width:43,height:43)
                        Text("\(score/100) \(score == 100 ? "plate" : "plates")").font(roundFont(15))
                        Spacer()
                        Text(String(score)).font(roundFont(22,.heavy)).monospacedDigit()
                    }.padding(.horizontal,18).frame(height:49)
                    .background(i == 0 ? ink(0xffdc82):vanilla,in:RoundedRectangle(cornerRadius:13))
                }
                Spacer(minLength:0)
            }
        }.padding(.horizontal,20).frame(width:468,height:378)
        .background(ink(0xffe3c9),in:RoundedRectangle(cornerRadius:18))
    }
}
