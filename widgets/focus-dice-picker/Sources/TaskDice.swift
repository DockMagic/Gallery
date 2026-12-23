import Combine
import DockMagicKit
import SwiftUI

struct TaskDice: DockWidget {
    let id = "task-dice"
    let name = "Task Dice"
    let symbol = "die.face.5.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 368, height: 500)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty] }
    var previewExamples: [String] { ["Timer","Lift","Bounce"] }
    func tile(_ c: TileContext) -> some View { DiceTile(c: c, model: c.isPreview ? .preview : .shared) }
    func popup(_ c: PopupContext) -> some View { DicePopup(c: c, model: c.isPreview ? .preview : .shared) }
}

struct Round: Codable, Equatable {
    var tasks = Array(repeating: "", count: 6)
    var pick: Int?
    var session: String?
    var end: Date?
    func name(_ i: Int) -> String { tasks[i].trimmingCharacters(in: .whitespacesAndNewlines) }
    var available: [Int] { tasks.indices.filter { !name($0).isEmpty } }
    var title: String { pick.map(name) ?? (available.isEmpty ? "Add tasks" : "Roll") }
    mutating func edit(_ i: Int, _ value: String) {
        tasks[i] = String(value.prefix(120))
        if pick == i && name(i).isEmpty { pick = nil }
    }
    mutating func start(_ now: Date) {
        guard let pick, end == nil else { return }
        session = name(pick)
        end = now.addingTimeInterval(900)
    }
    func clock(_ now: Date) -> String {
        let seconds = Int(min(900, max(0, (end?.timeIntervalSince(now) ?? 0).rounded(.up))))
        return seconds == 0 ? "Done" : String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
    func encode() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func decode(_ raw: String) throws -> Round {
        let r = try JSONDecoder().decode(Self.self, from: Data(raw.utf8))
        guard r.tasks.count == 6, r.pick.map(r.available.contains) ?? true,
              (r.end == nil) == (r.session == nil) else { throw CocoaError(.coderInvalidValue) }
        return r
    }
    static func sample(_ empty: Bool, _ timer: Bool) -> Round {
        if empty { return Round() }
        var r = Round(tasks: ["Plan the week", "Clear inbox", "Read a chapter", "Sketch ideas", "Review notes", "Water plants"], pick: 3)
        if timer { r.start(Date(timeIntervalSince1970: 0)) }
        return r
    }
}

final class DiceModel: ObservableObject {
    static let shared = DiceModel(live: true)
    static let preview = DiceModel(live: false)
    @Published var round = Round()
    @Published var ready = false
    @Published var error = false
    @Published var thrown: Date?
    @Published var previous: Int??
    private var listener: AnyCancellable?
    private var writing = false
    private init(live: Bool) {
        guard live else { ready = true; return }
        listener = DM.tileActions.filter { $0.widget == "task-dice" && $0.action == "roll" }
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.roll() }
        load()
    }
    func load() {
        error = false
        Task { @MainActor in
            do {
                if let raw = try await DM.storageGet("dice") { round = try Round.decode(raw) }
                ready = true
            } catch { self.error = true }
        }
    }
    func save() {
        guard ready, !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            repeat {
                let snapshot = round
                do { try await DM.storageSet("dice", snapshot.encode()); self.error = false }
                catch { self.error = true; return }
                if snapshot == round { return }
            } while true
        }
    }
    func roll() {
        guard ready, thrown == nil, let i = round.available.randomElement() else { return }
        previous = .some(round.pick)
        thrown = Date()
        round.pick = i
        save()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(740))
            thrown = nil
        }
    }
    func undo() {
        guard let previous, thrown == nil else { return }
        round.pick = previous
        self.previous = nil
        save()
    }
}

private let cream = Color(red: 1, green: 0.95, blue: 0.81)
private let gold = Color(red: 0.97, green: 0.79, blue: 0.46)
private let ink = Color(red: 0.08, green: 0.13, blue: 0.12)

struct Table: View {
    var rim: CGFloat
    var body: some View {
        let outer = RoundedRectangle(cornerRadius: rim * 1.6, style: .continuous)
        ZStack {
            outer.fill(LinearGradient(colors: [Color(red: 0.53, green: 0.29, blue: 0.16), Color(red: 0.24, green: 0.105, blue: 0.065)], startPoint: .topLeading, endPoint: .bottomTrailing))
            outer.inset(by: rim/2).stroke(gold.opacity(0.74), style: StrokeStyle(lineWidth: min(1,rim/5), lineCap: .round, dash: [rim*0.36,rim*0.35]))
            GeometryReader { geo in
                let shape = RoundedRectangle(cornerRadius: rim, style: .continuous)
                shape.fill(RadialGradient(colors: [Color(red: 0.065, green: 0.39, blue: 0.28), Color(red: 0.015, green: 0.15, blue: 0.125)], center: UnitPoint(x: 0.5,y: 0.26), startRadius: 0, endRadius: geo.size.height*0.85))
                    .overlay {
                        Canvas { ctx, size in
                            var fibers = Path()
                            var seed: UInt64 = 57
                            func next() -> CGFloat {
                                seed = seed &* 6364136223846793005 &+ 1
                                return CGFloat(seed >> 48)/65536
                            }
                            for _ in 0..<Int(size.width*size.height/9) {
                                let x = next()*size.width, y = next()*size.height
                                fibers.move(to: CGPoint(x:x,y:y))
                                fibers.addLine(to: CGPoint(x:x+1,y:y+0.5))
                            }
                            ctx.stroke(fibers, with: .color(.white.opacity(0.085)), lineWidth: 0.7)
                        }.clipShape(shape)
                    }
                    .overlay(shape.strokeBorder(.black.opacity(0.35), lineWidth: 1.5))
            }.padding(rim)
        }
    }
}

struct Die: View {
    let face: Int
    var pose: Pose? = nil
    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let a = pose?.yaw ?? 0, b = pose?.pitch ?? 0
            typealias V = SIMD3<Double>
            func rotate(_ v: V) -> V {
                let x = v.x*cos(a)+v.z*sin(a), z = v.z*cos(a)-v.x*sin(a)
                return V(x,v.y*cos(b)-z*sin(b),v.y*sin(b)+z*cos(b))
            }
            let x = rotate(V(1,0,0)), y = rotate(V(0,1,0)), z = rotate(V(0,0,1))
            // Keep the same handedness as each face comes to the front.
            let side = [[2,3],[6,3],[1,2],[6,2],[1,3],[5,3]][face-1]
            let faces: [(V,V,V,Int)] = [(z,x,y,face),(-z,-x,y,7-face),(x,-z,y,side[0]),(-x,z,y,7-side[0]),(y,x,-z,side[1]),(-y,x,z,7-side[1])]
            let s = w * (pose?.scale ?? 0.46)
            for (n,u,v,f) in faces where n.z > 0.001 {
                var g = ctx
                g.translateBy(x:w/2+n.x*s,y:w/2+n.y*s)
                g.concatenate(CGAffineTransform(a:u.x,b:u.y,c:v.x,d:v.y,tx:0,ty:0))
                g.scaleBy(x:s,y:s)
                let rect = CGRect(x:-1,y:-1,width:2,height:2)
                let path = Path(roundedRect: rect, cornerRadius: pose == nil ? 0.36 : 0.16)
                let shade = Color(red:0.68,green:0.53,blue:0.34)
                if pose != nil {
                    g.fill(Path(rect),with:.color(shade))
                    g.stroke(Path(rect),with:.color(shade),style:StrokeStyle(lineWidth:0.035,lineJoin:.round))
                }
                else { g.translateBy(x:0,y:0.09); g.fill(path,with:.color(shade)); g.translateBy(x:0,y:-0.09) }
                g.fill(path,with:.linearGradient(Gradient(colors:[.white,cream,Color(red:0.89,green:0.8,blue:0.64)]),startPoint:CGPoint(x:-0.4,y:-1),endPoint:CGPoint(x:0.6,y:1)))
                g.fill(path,with:.color(ink.opacity(pose == nil ? 0 : max(0,0.32-0.26*n.z+0.13*n.x+0.28*n.y))))
                g.stroke(path,with:.color(.white.opacity(0.58)),lineWidth:0.035)
                let marks = [[],[4],[2,6],[2,4,6],[0,2,6,8],[0,2,4,6,8],[0,2,3,5,6,8]][f]
                for m in marks {
                    let dot = CGRect(x:Double(m%3-1)*0.54-0.174,y:Double(m/3-1)*0.54-0.174,width:0.348,height:0.348)
                    g.fill(Path(ellipseIn:dot.offsetBy(dx:0,dy:0.04)),with:.color(.white))
                    g.fill(Path(ellipseIn:dot),with:.color(ink))
                }
            }
        }.aspectRatio(1,contentMode:.fit)
    }
}

struct Pose {
    let yaw, pitch, scale, offset, lift: Double
    init(_ time: Double) {
        let t = min(1,max(0,time))
        let remaining = pow(1-t,1.55)
        yaw = -0.34 - 2 * .pi * remaining
        pitch = -0.32 + .pi * remaining
        offset = -(1-t)*(1-t)
        // Three successively shorter flights between impacts.
        let (start, duration, height): (Double,Double,Double) =
            t < 0.48 ? (0,0.48,1) : t < 0.80 ? (0.48,0.32,0.39) : (0.80,0.20,0.105)
        let phase = (t-start)/duration
        lift = 4*phase*(1-phase)*height
        scale = 0.28 + 0.065*max(0,(t-0.8)*5)
    }
}

struct Toss: View {
    let face: Int
    let start: Date?
    var travel: CGFloat = 0
    var tile: TileContext?
    var popup: PopupContext?
    @Environment(\.accessibilityReduceMotion) var reduce

    var body: some View {
        if let start, !reduce {
            if let tile {
                DMAnimation(tile,fps:30) { _ in frameAt(Date().timeIntervalSince(start)/0.72) }
            } else if let popup {
                DMAnimation(popup,fps:30) { _ in frameAt(Date().timeIntervalSince(start)/0.72) }
            }
        } else {
            let example = popup?.previewExample ?? tile?.previewExample
            frameAt(example == "Lift" ? 0.21 : example == "Bounce" ? 0.58 : 1)
        }
    }

    func frameAt(_ t: Double) -> some View {
        let pose = Pose(t)
        return GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                Ellipse().fill(.black.opacity(0.42-pose.lift*0.23))
                    .frame(width:w*0.78,height:w*0.16)
                    .blur(radius:w*0.05).offset(y:w*0.38)
                Die(face:face,pose:pose)
                    .offset(y:-pose.lift*w*(travel > 0 ? 0.16 : 0.10))
            }.frame(width:w,height:w).offset(x:travel*pose.offset,y:travel > 0 ? 3 : 0)
        }
    }
}

struct TileName: View {
    let title: String
    let size: CGFloat
    let wrap: Bool
    var body: some View {
        let words = title.split(separator:" ")
        ViewThatFits(in:.horizontal) {
            label(title,size)
            if wrap && words.count > 1 {
                let mid = words.count/2
                label(words.prefix(mid).joined(separator:" ")+"\n"+words.dropFirst(mid).joined(separator:" "),max(10,size*0.88))
            }
            label(title,10)
            Text(title).font(.system(size:10,weight:.bold,design:.rounded))
                .lineLimit(wrap ? 2 : 1).truncationMode(.tail).multilineTextAlignment(.center)
        }
    }
    func label(_ text:String,_ point:CGFloat) -> some View {
        Text(text).font(.system(size:point,weight:.bold,design:.rounded))
            .lineLimit(2).multilineTextAlignment(.center).fixedSize()
    }
}

struct DiceTile: View {
    let c: TileContext
    @ObservedObject var model: DiceModel
    var body: some View {
        let r = c.isPreview ? Round.sample(c.previewState == .empty,c.previewExample == "Timer") : model.round
        let small = c.tier == .glyph
        let w = c.size.width, h = c.size.height
        let stacked = w < h*1.45
        let d = min(w*0.70,h*(small ? 0.73 : stacked ? 0.40 : 0.64))
        let layout = stacked ? AnyLayout(VStackLayout(spacing:1)) : AnyLayout(HStackLayout(spacing:3))
        ZStack {
            // Keep the stitch dash lengths positive during initial layout.
            Table(rim:max(1,min(5,h*0.079)))
            if c.tier == .compact {
                if c.edge == .bottom {
                    HStack(spacing:2) {
                        compactDie(r,h*0.54)
                        TileName(title:r.title,size:10,wrap:true)
                            .frame(maxWidth:.infinity)
                    }.padding(.horizontal,5)
                } else {
                    let word = String(r.title.prefix { !$0.isWhitespace })
                    ViewThatFits(in:.horizontal) {
                        HStack(spacing:3) {
                            compactDie(r,h*0.66)
                            Text(word + (word == r.title ? "" : "…"))
                                .font(.system(size:11,weight:.bold,design:.rounded)).fixedSize()
                        }.fixedSize()
                        compactDie(r,h*0.78)
                    }.padding(.horizontal,5)
                }
            } else {
            layout {
                let die = Toss(face:(r.pick ?? 4)+1,start:c.isPreview ? nil : model.thrown,tile:c)
                    .frame(width:d,height:d)
                if !small && !r.available.isEmpty {
                    die.tileAction("roll",label:"Roll again")
                } else { die }
                if !small {
                    VStack(spacing:0) {
                        TileName(title:r.title, size:min(16,max(10,h*(stacked ? 0.19 : 0.21))), wrap:stacked || r.end == nil || h >= 60)
                        if let end = r.end, r.session == r.title, !stacked, h >= 52 {
                            Clock(end:end, sample:c.isPreview).font(.system(size:11,weight:.bold)).foregroundStyle(gold)
                        }
                    }.frame(maxWidth:.infinity)
                }
            }.padding(.horizontal,max(5,h*(stacked ? 0.15 : 0.115)))
            }
        }
        .foregroundStyle(cream)
        .overlay(RoundedRectangle(cornerRadius:min(8,h*0.13)).strokeBorder(gold.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.65 : 0),lineWidth:1.5))
        .brightness(c.isPressed ? -0.13 : c.isHovered ? 0.07 : 0)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .frame(width:w,height:h)
        .tileValue(r.title)
    }
    @ViewBuilder func compactDie(_ r: Round,_ d: CGFloat) -> some View {
        let die = Toss(face:(r.pick ?? 4)+1,start:c.isPreview ? nil : model.thrown,tile:c)
            .frame(width:d,height:d)
        if r.available.isEmpty { die }
        else { die.tileAction("roll",label:"Roll again") }
    }
}

struct Clock: View {
    let end: Date
    let sample: Bool
    var body: some View {
        let r = Round(end:end)
        if sample { Text("12:34") }
        else if end <= Date() { Text("Done") }
        else {
            TimelineView(.explicit((0...900).lazy.map { end.addingTimeInterval(-Double(900-$0)) })) { t in
                Text(r.clock(t.date)).monospacedDigit()
            }
        }
    }
}

struct DicePopup: View {
    let c: PopupContext
    @ObservedObject var model: DiceModel
    @FocusState private var focus: Int?
    var r: Round { c.isPreview ? Round.sample(c.previewState == .empty,c.previewExample == "Timer") : model.round }
    var busy: Bool { c.isPreview ? ["Lift","Bounce"].contains(c.previewExample ?? "") : model.thrown != nil }
    var body: some View {
        ZStack {
            Table(rim:11)
            VStack(spacing:0) {
                HStack(spacing:10) {
                    rule
                    Text("Task Dice").font(.system(size:26,weight:.bold,design:.serif)).fixedSize()
                    rule
                }.frame(height:34)
                Button { roll() } label: {
                    Toss(face:(r.pick ?? 4)+1,start:c.isPreview ? nil : model.thrown,travel:104,popup:c)
                        .frame(width:72,height:72)
                }.buttonStyle(.plain).accessibilityLabel("Roll die").disabled(r.available.isEmpty).allowsHitTesting(!busy)
                    .frame(height:86)
                HStack {
                    Text(busy ? "Rolling…" : r.pick != nil ? "Your pick" : r.available.isEmpty ? "Enter up to six tasks" : "Ready to roll")
                        .font(.system(size:13,weight:.semibold))
                    Spacer()
                    if model.error && !c.isPreview {
                        Button(model.ready ? "Retry save" : "Retry load") { if model.ready { model.save() } else { model.load() } }
                    } else if model.previous != nil && !c.isPreview {
                        Button("Undo roll") { model.undo() }.disabled(busy)
                    } else { Text("\(r.available.count) / 6").monospacedDigit() }
                }.foregroundStyle(gold).buttonStyle(.plain).frame(height:26)
                VStack(spacing:5) {
                    ForEach(0..<6,id:\.self) { i in row(i) }
                }.disabled(!model.ready || busy)
                Spacer(minLength:6)
                HStack(spacing:9) {
                    Button { roll() } label: {
                        Label(r.pick == nil ? "Roll die" : "Roll again",systemImage:"arrow.triangle.2.circlepath")
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background(gold,in:RoundedRectangle(cornerRadius:10)).foregroundStyle(ink)
                    }.disabled(r.available.isEmpty || busy).opacity(r.available.isEmpty ? 0.9 : 1)
                        .keyboardShortcut("r",modifiers:.command)
                    if let end = r.end {
                        HStack(spacing:5) {
                            VStack(alignment:.leading,spacing:1) {
                                Clock(end:end,sample:c.isPreview)
                                Text(r.session ?? "").font(.system(size:11)).lineLimit(1)
                            }
                            Spacer(minLength:0)
                            Button {
                                model.round.end = nil
                                model.round.session = nil
                                model.save()
                            } label: { Image(systemName:"xmark.circle.fill").frame(width:26,height:32) }
                                .accessibilityLabel("Clear timer")
                        }.padding(.horizontal,9).frame(width:158,height:44).background(.black.opacity(0.28),in:RoundedRectangle(cornerRadius:10))
                    } else if r.pick != nil {
                        Button {
                            model.round.start(Date())
                            model.save()
                        } label: {
                            Label("Start 15 min",systemImage:"timer")
                                .frame(width:158,height:44).background(cream,in:RoundedRectangle(cornerRadius:10)).foregroundStyle(ink)
                        }.disabled(busy)
                    }
                }.font(.system(size:14,weight:.bold)).buttonStyle(.plain).frame(height:44)
            }.padding(26).foregroundStyle(cream)
        }
    }
    var rule: some View {
        HStack(spacing:5) {
            Rectangle().frame(height:1)
            Rectangle().frame(width:5,height:5).rotationEffect(.degrees(45))
            Rectangle().frame(height:1)
        }.foregroundStyle(gold.opacity(0.68))
    }
    func roll() { focus = nil; model.roll() }
    func row(_ i: Int) -> some View {
        let selected = r.pick == i && !busy
        return HStack(spacing:10) {
            Die(face:i+1).frame(width:22,height:22)
            TextField("",text:Binding(get:{ r.tasks[i] },set:{ value in
                model.previous = nil
                model.round.edit(i,value)
                model.save()
            }),prompt:Text("Task \(i+1)").foregroundColor(cream.opacity(0.64)))
                .textFieldStyle(.plain).focused($focus,equals:i)
                .accessibilityLabel("Task \(i+1)")
                .onSubmit { focus = i == 5 ? nil : i+1 }
                .font(.system(size:15,weight:selected ? .bold : .medium))
            if selected { Image(systemName:"checkmark.circle.fill").accessibilityLabel("Selected") }
        }
        .padding(.horizontal,11).frame(height:37)
        .foregroundStyle(selected ? ink : cream)
        .background(selected ? gold : Color.black.opacity(0.23),in:RoundedRectangle(cornerRadius:8))
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(focus == i ? gold : cream.opacity(0.14),lineWidth:1))
    }
}
