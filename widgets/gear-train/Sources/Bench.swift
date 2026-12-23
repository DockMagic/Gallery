import SwiftUI
import DockMagicKit

struct Board {
    static func pointFor(_ x: Int,_ y: Int) -> CGPoint {
        CGPoint(x:35+13*x,y:38+13*y)
    }
    static func center(_ wheel: Wheel) -> CGPoint { pointFor(wheel.x,wheel.y) }
    static func nearby(_ p: CGPoint, teeth: Int, front: Bool, others: [Wheel]) -> Wheel? {
        guard p.x >= 0, p.x <= 668, p.y >= 0, p.y <= 336 else { return nil }
        let x = Int(((p.x-35)/13).rounded()), y = Int(((p.y-38)/13).rounded())
        var best: Wheel?, cost = 19.0
        for u in x-1...x+1 {
            for v in y-1...y+1 {
                let w = Wheel(u,v,teeth,front)
                let d = hypot(p.x-center(w).x,p.y-center(w).y)
                guard d <= 16, w.fits(others) else { continue }
                let score = d - (others.contains(where:{ w.touches($0) || w.shares($0) }) ? 10 : 0)
                if score < cost { best = w; cost = score }
            }
        }
        return best
    }
}

struct Keycap: ButtonStyle {
    var active = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:13,weight:.bold,design:.rounded))
            .foregroundStyle(active ? ink : cream)
            .padding(.horizontal,10).frame(minHeight:29)
            .background {
                RoundedRectangle(cornerRadius:6)
                    .fill(LinearGradient(colors:active ? [cream,gold,Color(0xD99B45)] : [Color(0x43646A),Color(0x213B42)],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(.white.opacity(0.2)))
                    .shadow(color:.black.opacity(0.65),radius:0.6,y:2)
            }
            .brightness(configuration.isPressed ? -0.18 : 0)
            .opacity(enabled ? 1 : 0.46)
    }
}

struct Assembly: View {
    let wheels: [Wheel]
    let drive: Drive
    let front: Bool
    let selected: Wheel?
    let blanks: [Int:Blank]
    let time: Double
    var body: some View {
        Canvas { g,_ in
            for deck in [!front,front] {
                for w in wheels where w.front == deck {
                    var layer = g
                    if deck != front && wheels.contains(where:{ $0.front != deck && $0.squaredDistance(w) < (w.radius+$0.radius)*(w.radius+$0.radius) }) {
                        layer.opacity = 0.65
                    }
                    let pose = drive.pose(w,at:Board.center(w),time:time)
                    let p = pose.center
                    let metal: Alloy = w == wheels.first ? .brass : w == wheels[1] ? .enamel : .part(w.teeth)
                    blanks[w.teeth]?.paint(&layer,p,pose.angle,metal,number:w.teeth,jam:drive.jam.contains(w))
                    if deck == front && wheels.contains(where:{ w.shares($0) }) {
                        g.stroke(circlePath(p,14),with:.color(gold),style:StrokeStyle(lineWidth:2.5,dash:[4,2]))
                    }
                    if w == selected {
                        g.stroke(circlePath(p,CGFloat(w.radius*13)+7.5),with:.color(gold),style:StrokeStyle(lineWidth:2.5,dash:[6,4]))
                    }
                }
            }
        }
    }
}

struct Bench: View {
    let c: PopupContext
    @ObservedObject private var cabinet = Cabinet.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var front = false
    @State private var part: Int?
    @State private var selected: Wheel?
    @State private var drag: CGPoint?
    @State private var hint: Wheel?
    @State private var note = ""
    @State private var picker = false
    @State private var paused = false
    @State private var accumulated: TimeInterval = 0
    @State private var started = Date()
    init(c: PopupContext) {
        self.c = c
        if c.isPreview && c.previewExample == "Hint" {
            let next = Challenge.levels[0].solution.dropFirst().first
            _hint = State(initialValue:next)
            _part = State(initialValue:next?.teeth)
        }
        _picker = State(initialValue:c.isPreview && c.previewExample == "Level picker")
    }
    static let blanks = Dictionary(uniqueKeysWithValues:Wheel.sizes.map { ($0,Blank(radius:CGFloat($0)*3.25,teeth:$0,compact:false)) })
    private var face: (Workshop,Load) { cabinet.face(c.isPreview,c.previewState,c.previewExample) }
    private func reset() {
        part = nil
        selected = nil
        hint = nil
        drag = nil
        note = ""
    }
    private func navigate(_ index: Int) {
        var book = face.0
        book.go(index)
        cabinet.store(book)
        reset()
        picker = false
        front = false
    }
    private func replace(_ parts: [Wheel]) {
        var book = face.0
        if book.change(parts) { cabinet.store(book) }
        reset()
    }
    private func place(_ p: CGPoint,_ book: Workshop) {
        defer { drag = nil }
        guard let teeth = part ?? selected?.teeth else { return }
        let keep = book.parts.filter { $0 != selected }
        if let w = Board.nearby(p,teeth:teeth,front:front,others:book.kit.fixed+keep) {
            if w != selected { replace(keep+[w]) }
        } else { note = "No room here. Try a clear peg on this layer." }
    }
    private func find(_ p: CGPoint, _ book: Workshop) -> Wheel? {
        book.wheels.first { w in
            let center = Board.center(w)
            return w.front == front && hypot(center.x-p.x,center.y-p.y) <= CGFloat(w.radius*13)+3
        }
    }
    private func showHint(_ book: Workshop) {
        reset()
        if let extra = book.parts.first(where:{ !book.kit.solution.contains($0) }) {
            front = extra.front
            selected = extra
            note = "Remove this gear to follow the hint route."
        } else if let w = book.kit.solution.first(where:{ !book.parts.contains($0) }) {
            front = w.front
            hint = w
            part = w.teeth
        }
    }
    var body: some View {
        let (book,state) = face
        let drive = Drive(book.wheels)
        let speed = drive.speed(book.kit.output)
        let won = book.kit.solved(book.parts)
        ZStack {
            LinearGradient(colors:[Color(0x2B454B),Color(0x142A30),Color(0x21393E)],startPoint:.topLeading,endPoint:.bottomTrailing)
            VStack(spacing:10) {
                header(book,won)
                    .frame(height:36)
                readouts(book,drive,speed,won)
                    .frame(height:56)
                controls(book).frame(height:30)
                VStack(spacing:10) {
                    field(book,drive)
                        .frame(width:668,height:336)
                    tools(book,drive,won)
                        .frame(height:32)
                    HStack(spacing:12) {
                        ForEach(Wheel.sizes,id:\.self) { size in
                            bin(size,book)
                        }
                    }.frame(height:106)
                }
                .overlay(alignment:.topLeading) {
                    if let drag, let n = part ?? selected?.teeth {
                        Canvas { g,_ in
                            g.opacity = 0.85
                            Blank(radius:25,teeth:n,compact:true).paint(&g,drag,0,.part(n))
                        }.allowsHitTesting(false)
                    }
                }.coordinateSpace(name:"worktop")
            }.frame(width:668)
                .disabled(state != .ready || picker)
            if picker { levels(book) }
            if state != .ready { warning(book,state) }
        }
        .font(.system(size:13,weight:.semibold,design:.rounded))
        .foregroundStyle(cream)
        .buttonStyle(Keycap())
        .task { if !c.isPreview { await cabinet.load() } }
    }
    private func header(_ book: Workshop,_ won: Bool) -> some View {
        HStack(spacing:8) {
            HStack(spacing:3) {
                ForEach(0..<3,id:\.self) { i in
                    Rectangle().fill([gold,Color(0xDA7D42),mint][i]).frame(width:5,height:22)
                }
            }.rotationEffect(.degrees(12)).padding(.trailing,3)
            Text("GEAR TRAIN").font(.system(size:24,weight:.black,design:.rounded)).tracking(1.4)
            Spacer()
            Text("\(book.completed.count) of 20 solved").foregroundStyle(pale)
            Button { navigate(book.level-1) } label: { Image(systemName:"chevron.left") }
                .disabled(book.level==0).accessibilityLabel("Previous level")
            Button { picker = true } label: {
                HStack { Text(book.title); Image(systemName:"chevron.down") }.frame(width:96)
            }
            Button { navigate(book.level+1) } label: {
                HStack {
                    if won { Text(book.level==19 ? "Free build" : "Next") }
                    Image(systemName:"chevron.right")
                }
            }.buttonStyle(Keycap(active:won)).disabled(book.level==20).accessibilityLabel("Next board")
        }
    }
    private func readouts(_ book: Workshop, _ drive: Drive, _ speed: Double, _ won: Bool) -> some View {
        HStack(spacing:14) {
            meter("GOAL",book.kit.target, gold)
            Rectangle().fill(pale.opacity(0.25)).frame(width:1,height:32)
            meter(won ? "MATCH" : "OUTPUT",speed,won ? mint : cream)
            if !drive.jam.isEmpty {
                Label("Jammed",systemImage:"exclamationmark.triangle.fill").foregroundStyle(rust)
            } else if won {
                Image(systemName:"checkmark.seal.fill").font(.title).foregroundStyle(mint)
            }
        }.padding(.horizontal,16).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(RoundedRectangle(cornerRadius:9).fill(ink))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(pale.opacity(0.25)))
    }
    private func meter(_ label: String,_ speed: Double?,_ color: Color) -> some View {
        HStack(spacing:9) {
            if let speed, speed != 0 {
                Image(systemName:speed > 0 ? "arrow.clockwise" : "arrow.counterclockwise").font(.system(size:24,weight:.bold))
            }
            VStack(alignment:.leading,spacing:1) {
                Text(label).font(.system(size:11,weight:.bold)).tracking(1.3).foregroundStyle(pale)
                Text(speed.map(Drive.description) ?? "Free build").font(.system(size:17,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.76)
            }
            Spacer(minLength:0)
        }.foregroundStyle(color).frame(maxWidth:.infinity,alignment:.leading)
    }
    private func controls(_ book: Workshop) -> some View {
        HStack(spacing:6) {
            Text("Motor  ↻  \(book.kit.motor.teeth) teeth · Rear").foregroundStyle(gold)
            Spacer()
            ForEach([false,true],id:\.self) { f in
                Button(f ? "Front layer" : "Rear layer") {
                    reset()
                    front = f
                }.buttonStyle(Keycap(active:f == front))
            }
            Spacer()
            Text("Output  ·  \(book.kit.output.teeth) teeth · \(book.kit.output.front ? "Front" : "Rear")").foregroundStyle(mint)
        }
    }
    private func field(_ book: Workshop, _ drive: Drive) -> some View {
        let wheels = book.wheels
        let focus = selected
        let deck = front
        let active = !reduce && !paused && !picker && drive.hasMotion(book.kit.motor) && face.1 == .ready
        let offset = reduce ? 0 : accumulated
        let start = started
        return ZStack {
            PegPlate()
            if active {
                DMAnimation(c,fps:20) { _ in
                    let t = c.isPreview ? 0 : offset + max(0,Date().timeIntervalSince(start))
                    Assembly(wheels:wheels,drive:drive,front:deck,selected:focus,blanks:Self.blanks,time:t)
                }
            } else {
                Assembly(wheels:wheels,drive:drive,front:deck,selected:focus,blanks:Self.blanks,time:offset)
            }
            if let n = part ?? selected?.teeth {
                guides(n, wheels.filter { $0 != selected })
            }
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:0,coordinateSpace:.named("worktop"))
            .onChanged { e in
                guard hypot(e.translation.width,e.translation.height) > 3 else { return }
                if drag == nil, let w = find(e.startLocation,book), book.parts.contains(w) {
                    reset()
                    selected = w
                }
                if part != nil || selected != nil { drag = e.location }
            }
            .onEnded { e in
                if drag != nil { place(e.location,book); return }
                if let w = find(e.location,book) {
                    reset()
                    if book.parts.contains(w) { selected = w }
                    else { note = "Fixed wheel. Switch layers to stack a gear here." }
                } else if selected != nil || part != nil {
                    place(e.location,book)
                } else { note = "Choose a size below, then click a peg." }
            })
    }
    private func guides(_ n: Int,_ others: [Wheel]) -> some View {
        Canvas { g,_ in
            for w in others {
                let d = n/4 + w.radius
                for i in -d...d {
                    let delta = d*d-i*i
                    let j = Int(sqrt(Double(delta)))
                    guard j*j == delta else { continue }
                    for y in Set([j,-j]) {
                        let v = Wheel(w.x+i,w.y+y,n,front)
                        guard v.front == w.front && v.fits(others) else { continue }
                        let p = Board.center(v)
                        g.fill(circlePath(p,4),with:.color(mint))
                        g.stroke(circlePath(p,6),with:.color(mint.opacity(0.8)),lineWidth:1.5)
                    }
                }
                if w.front != front && Wheel(w.x,w.y,n,front).fits(others) {
                    g.stroke(circlePath(Board.center(w),14),with:.color(gold),lineWidth:2.5)
                }
            }
            if let candidate = drag.flatMap({ Board.nearby($0,teeth:n,front:front,others:others) }) ?? hint {
                let p = Board.center(candidate)
                let radius = CGFloat(n)*3.25
                g.fill(circlePath(p,radius),with:.color(gold.opacity(0.19)))
                g.stroke(circlePath(p,radius),with:.color(gold),style:StrokeStyle(lineWidth:2.4,dash:[7,3]))
                g.fill(circlePath(p,6),with:.color(gold))
            }
        }
    }
    private func guidance(_ book: Workshop,_ drive: Drive,_ won: Bool) -> String {
        if !note.isEmpty { return note }
        if hint != nil { return "Click the gold dot to fit the suggested gear." }
        if selected != nil { return "Click a peg to move, or remove the gear." }
        if part != nil { return "Mint pegs mesh. Gold rings share a shaft." }
        if !drive.jam.isEmpty { return "Red rings mark a jam. Move or remove a gear." }
        if won { return "Goal reached. Try the next board." }
        if book.level >= 10 { return "Stack on the other layer to share a shaft." }
        return "Drag a gear to a peg. Click a gear to edit."
    }
    private func tools(_ book: Workshop,_ drive: Drive,_ won: Bool) -> some View {
        HStack(spacing:7) {
            Text(guidance(book,drive,won)).lineLimit(1).minimumScaleFactor(0.85).foregroundStyle(won ? mint : pale)
            Spacer(minLength:0)
            if selected != nil || part != nil {
                Button("Cancel") { reset() }
                if let selected {
                    Button("Remove") { replace(book.parts.filter { $0 != selected }) }.buttonStyle(Keycap(active:true))
                }
            } else {
                if !reduce && drive.hasMotion(book.kit.motor) {
                    Button {
                        if paused { started = Date() }
                        else { accumulated += max(0,Date().timeIntervalSince(started)) }
                        paused.toggle()
                    } label: { Image(systemName:paused ? "play.fill" : "pause.fill") }
                        .accessibilityLabel(paused ? "Run" : "Pause")
                }
                if book.kit.target != nil && !won { Button("Hint") { showHint(book) } }
            }
            Button("Undo") {
                var value = book
                value.undo()
                cabinet.store(value)
                reset()
            }.disabled(book.previous[book.level]==nil)
            Button("Clear") { replace([]) }.disabled(book.parts.isEmpty)
        }
    }
    private func bin(_ n: Int,_ book: Workshop) -> some View {
        let count = book.kit.left(n,book.parts)
        let chosen = part == n
        return VStack(spacing:4) {
            Canvas { g,s in
                let p = CGPoint(x:s.width/2,y:s.height/2-1)
                Blank(radius:CGFloat(9+n/2),teeth:n,compact:false).paint(&g,p,0,.part(n))
            }.frame(height:60)
            HStack(spacing:5) {
                Text("\(n) teeth")
                Text(count == Int.max ? "∞" : "×\(count)").foregroundStyle(gold).monospacedDigit()
            }
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(RoundedRectangle(cornerRadius:9).fill(LinearGradient(colors:[ink,Color(0x20383C)],startPoint:.top,endPoint:.bottom)))
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(chosen ? gold : pale.opacity(0.32),lineWidth:chosen ? 2 : 1))
        .opacity(count == 0 ? 0.49 : 1)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:0,coordinateSpace:.named("worktop"))
            .onChanged { e in
                guard count>0 else { return }
                if part != n || drag == nil {
                    reset()
                    part = n
                }
                if hypot(e.translation.width,e.translation.height)>3 { drag = e.location }
            }
            .onEnded { e in
                if count>0 && drag != nil { place(e.location,book) }
            })
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if count>0 { reset(); part = n } }
    }
    private func levels(_ book: Workshop) -> some View {
        ZStack {
            ink.opacity(0.86).onTapGesture { picker = false }
            VStack(spacing:16) {
                Text("Choose a level").font(.title2.bold())
                ForEach(0..<4,id:\.self) { row in
                    HStack(spacing:10) {
                        ForEach(0..<5,id:\.self) { col in
                            let i = row*5+col
                            Button { navigate(i) } label: {
                                Text("\(i+1)" + (book.completed.contains(i) ? " ✓" : "")).frame(width:45,height:38)
                            }.buttonStyle(Keycap(active:book.level==i))
                        }
                    }
                }
                HStack {
                    Button("Close") { picker = false }
                    Button("Free build") { navigate(Challenge.free) }.buttonStyle(Keycap(active:true))
                }
            }.padding(26).background(Color(0x203E43),in:RoundedRectangle(cornerRadius:16))
        }
    }
    private func warning(_ book: Workshop,_ state: Load) -> some View {
        VStack(spacing:10) {
            Text(state == .loading ? "Opening the workshop" : state == .failed ? "Couldn’t read your boards" : "Changes haven’t saved yet")
                .font(.headline)
            if state != .loading {
                Text(state == .failed ? "Your stored boards are untouched." : "Keep this machine open and retry.")
                Button("Retry") {
                    if state == .failed { Task { await cabinet.load() } }
                    else { cabinet.store(book) }
                }.buttonStyle(Keycap(active:true))
            }
        }.padding(24).background(ink,in:RoundedRectangle(cornerRadius:12))
    }
}
