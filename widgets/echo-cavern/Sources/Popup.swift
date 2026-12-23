import SwiftUI
import DockMagicKit

private struct ContourButton: ButtonStyle {
    var outlined = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(pearl.opacity(configuration.isPressed ? 0.45 : 1))
            .contentShape(Rectangle())
            .overlay {
                if outlined {
                    RoundedRectangle(cornerRadius:9).strokeBorder(pearl.opacity(configuration.isPressed ? 1 : 0.5),lineWidth:1)
                }
            }
    }
}

private struct EchoField: View {
    let c: PopupContext
    let run: Run
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var tick = Date.timeIntervalSinceReferenceDate

    var body: some View {
        let now = max(tick, Date.timeIntervalSinceReferenceDate)
        let moving = run.echoes.contains { !$0.instant && now < $0.start + Echo.travel }
        Group {
            if c.isPreview {
                BoardInk(run:run,time:0.535)
            } else if moving && !reduced {
                DMAnimation(c,fps:24) { _ in
                    BoardInk(run:run,time:Date.timeIntervalSinceReferenceDate)
                }
            } else {
                BoardInk(run:run,time:now)
            }
        }
        .task(id:run.echoes) {
            guard !c.isPreview, !run.echoes.isEmpty else { return }
            // After propagation, wake only at actual changes in visible geometry.
            let n = run.cave.side
            var changes = Set<Double>()
            for wave in run.echoes {
                if !wave.instant { changes.insert(wave.start + Echo.travel) }
                for i in run.cave.passages.indices {
                    let x = Double(i%n), y = Double(i/n)
                    func add(_ x: Double, _ y: Double) {
                        guard let hit = wave.arrival(x,y,n) else { return }
                        changes.insert(hit + Echo.duration)
                        if reduced && !wave.instant { changes.insert(hit) }
                    }
                    if run.cave.step(i,.west) == nil { add(x-0.5,y) }
                    if run.cave.step(i,.north) == nil { add(x,y-0.5) }
                    if i%n == n-1 { add(x+0.5,y) }
                    if i/n == n-1 { add(x,y+0.5) }
                    if i == run.cave.exit || run.cave.moths.contains(i) { add(x,y) }
                }
            }
            for time in changes.sorted() {
                let wait = time - Date.timeIntervalSinceReferenceDate
                guard wait > 0, wait < 3 else { continue }
                do { try await Task.sleep(for:.seconds(wait)) } catch { return }
                tick = Date.timeIntervalSinceReferenceDate
            }
        }
    }
}

struct CavernPopup: View {
    let c: PopupContext
    @ObservedObject private var session = Session.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    @FocusState private var focused: Bool
    @State private var showingHelp = false

    private var journal: Journal { c.isPreview ? Example.show(c.previewState,c.previewExample) : session.journal }
    private var state: Readiness { c.isPreview ? Example.readiness(c.previewState) : session.state }
    private var help: Bool { showingHelp || (c.isPreview && c.previewExample == "Help") }
    private var active: Bool { state == .ready && !help && journal.run?.outcome == .flying }
    private var side: CGFloat { min(c.size.width-32,c.size.height-152) }
    private var feedback: String { c.isPreview ? "" : session.feedback }

    var body: some View {
        VStack(spacing:0) {
            header.frame(height:50)
            if state == .ready && !help, let run = journal.run {
                stats(run).frame(height:42)
            }
            Spacer(minLength:0)
            ZStack {
                CaveRim()
                if state != .ready { recovery }
                else if help { instructions }
                else if let run = journal.run {
                    if run.outcome == .flying {
                        EchoField(c:c,run:run).padding(side*0.055)
                    } else { conclusion(run) }
                } else { welcome }
            }
            .frame(width:side,height:side)
            Spacer(minLength:0)
            if active { controls.frame(height:60) }
            else if state == .ready && !help, let run = journal.run {
                startButton(run.outcome == .escaped ? "Next cave" : "Try again").frame(height:60)
            } else if state == .ready && !help {
                Text("Arrow keys to fly   ·   Space to chirp")
                    .font(.system(size:14)).foregroundStyle(pearl.opacity(0.78)).frame(height:54)
            } else if help {
                Button("Back to cave") { toggleHelp() }
                    .frame(height:56).keyboardShortcut(.return,modifiers:[])
            }
        }
        .font(.system(size:15,weight:.medium))
        .buttonStyle(ContourButton(outlined:false))
        .foregroundStyle(pearl)
        .padding(.horizontal,16)
        .frame(width:c.size.width,height:c.size.height)
        .background(.black)
        .focusable().focusEffectDisabled().focused($focused)
        .onAppear {
            if !c.isPreview { focused = true; session.resume() }
        }
        .onChange(of:c.isKey) { _, key in
            if key && !c.isPreview { focused = true; session.resume() }
        }
        .onKeyPress(phases:[.down,.repeat]) { key in
            guard !c.isPreview, !key.modifiers.contains(.command), active else { return .ignored }
            switch key.key {
            case .upArrow: play(.north)
            case .downArrow: play(.south)
            case .leftArrow: play(.west)
            case .rightArrow: play(.east)
            case .space:
                if key.phase == .down { play(nil) }
            default: return .ignored
            }
            return .handled
        }
    }

    private var header: some View {
        HStack(spacing:6) {
            BatInk().frame(width:42,height:32)
            Text("Echo Cavern").font(.system(size:23,weight:.medium,design:.serif)).tracking(0.7)
            Spacer()
            if state == .ready {
                Button { session.toggle(); focused = true } label: {
                    Image(systemName:journal.muted ? "speaker.slash" : "speaker.wave.1")
                        .font(.system(size:17,weight:.regular)).frame(width:36,height:36)
                }.accessibilityLabel(journal.muted ? "Unmute click" : "Mute click")
                Button { toggleHelp() } label: {
                    Image(systemName:help ? "xmark.circle" : "questionmark.circle")
                        .font(.system(size:19,weight:.regular)).frame(width:36,height:36)
                }.accessibilityLabel(help ? "Close instructions" : "How to play")
            }
        }
    }

    private func stats(_ run: Run) -> some View {
        HStack(spacing:8) {
            Text("Level " + levelText(run.level)).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength:0)
            if feedback.isEmpty {
                HStack(spacing:4) {
                    ForEach(0..<12,id:\.self) { i in
                        let heights: [CGFloat] = [6,11,17,11,7,13,20,14,8,13,9,6]
                        Capsule().fill(pearl.opacity(i < run.chirps ? 1 : 0.25))
                            .frame(width:1.5,height:heights[i])
                    }
                }.accessibilityHidden(true)
            } else { Text(feedback).font(.system(size:12)) }
            Text("\(run.chirps) " + (run.chirps == 1 ? "chirp" : "chirps"))
            Spacer(minLength:0)
            Text("Best " + levelText(journal.deepest)).foregroundStyle(pearl.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .monospacedDigit().font(.system(size:14,weight:.medium))
        .overlay(alignment:.top) { Rectangle().fill(pearl.opacity(0.23)).frame(height:0.7) }
    }

    private func title(_ text: String) -> some View {
        Text(text).font(.system(size:side*0.069,weight:.regular,design:.serif)).tracking(0.6)
    }

    private var welcome: some View {
        VStack(spacing:side*0.039) {
            Frontispiece().frame(width:side*0.83,height:side*0.41)
            title("Find the way out")
            Text("You have 12 chirps. Each echo reveals\nthe walls for two seconds.")
                .font(.system(size:15)).lineSpacing(3).multilineTextAlignment(.center)
            startButton("Enter cave")
        }
    }

    private func conclusion(_ run: Run) -> some View {
        let won = run.outcome == .escaped
        return VStack(spacing:16) {
            Frontispiece().frame(width:side*0.75,height:side*0.36)
            title(won ? "You escaped" : "Lost in the dark")
            if won {
                Text("\(run.chirps) " + (run.chirps == 1 ? "chirp" : "chirps") + "  ×  \(run.cave.passages.count) cells  =  \(run.score) points")
            } else {
                Text("No chirps left and no exit in sight.")
            }
        }
    }

    private var instructions: some View {
        VStack(alignment:.leading,spacing:side*0.032) {
            title("How to play")
            Text("Fly with the arrow keys. Press Space to send one of 12 chirps. Lit walls fade after two seconds.")
            HStack(spacing:12) { LegendInk(isExit:true); Text("Fly into the arch to escape.") }
            HStack(spacing:12) { LegendInk(isExit:false); Text("A moth gives you two more chirps.") }
            Text("A wall costs one chirp. At zero, reach the exit before it disappears or you lose.")
            Text("Score = chirps left × cells in the cave.")
        }
        .font(.system(size:side > 430 ? 16 : 14)).lineSpacing(2)
        .fixedSize(horizontal:false,vertical:true).frame(width:side*0.8)
    }

    private var recovery: some View {
        VStack(spacing:16) {
            EchoEyes().frame(width:64,height:52)
            if state == .loading { Text("Opening the cave") }
            else {
                Text(state == .unsaved ? "Progress hasn’t saved" : "Couldn’t read the saved cave")
                Button("Retry") { Task { await session.load() } }
                    .padding(.horizontal,18).padding(.vertical,6)
                if state == .damaged {
                    Button("Keep a backup and start over") { Task { await session.load(recover:true) } }
                }
            }
        }
    }

    private func startButton(_ text: String) -> some View {
        Button { session.enter(); focused = true } label: {
            HStack(spacing:12) {
                Text(text)
                Image(systemName:"return").font(.system(size:13))
            }.frame(width:160,height:40)
        }.buttonStyle(ContourButton()).keyboardShortcut(.return,modifiers:[])
    }

    private func toggleHelp() {
        showingHelp.toggle()
        focused = true
        session.resume()
    }

    private func play(_ direction: Flight?) {
        focused = true
        session.play(direction,reduced:reduced)
    }

    private func arrow(_ d: Flight,_ name: String) -> some View {
        Button { play(d) } label: {
            Image(systemName:"arrow."+name).frame(width:38,height:36)
        }.accessibilityLabel("Fly "+name)
    }

    private var controls: some View {
        HStack(spacing:6) {
            arrow(.west,"left")
            arrow(.north,"up")
            arrow(.south,"down")
            arrow(.east,"right")
            Spacer()
            Button { play(nil) } label: {
                HStack(spacing:10) {
                    Text("Chirp")
                    Text("Space").font(.system(size:12)).foregroundStyle(pearl.opacity(0.7))
                }.frame(width:128,height:36)
            }.disabled(journal.run?.chirps == 0).opacity(journal.run?.chirps == 0 ? 0.5 : 1)
        }.buttonStyle(ContourButton())
    }
}
