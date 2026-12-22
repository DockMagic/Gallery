import DockMagicKit
import SwiftUI

struct CapsuleOracle: DockWidget {
    let id = "capsule-oracle"
    let name = "Capsule Oracle"
    let symbol = "circle.hexagongrid.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 368, height: 514)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading] }
    var previewExamples: [String] { ["Twist", "Slip", "Shelf", "Extra", "Full shelf", "Empty shelf", "Drop"] }
    func tile(_ c: TileContext) -> some View {
        Cabinet(turn: 0, elapsed: nil, tiny: c.tier != .full, color: 0)
            .padding(1)
            .scaleEffect(c.isPressed ? 0.84 : c.isHovered ? 1 : 0.95)
            .brightness(c.isHovered ? 0.09 : 0)
            .background(RoundedRectangle(cornerRadius: 9).fill(mint.opacity(c.isPopupOpen ? 0.55 : 0)))
            .accessibilityLabel(name)
    }
    func popup(_ c: PopupContext) -> some View { Oracle(c: c) }
}

let ink = Color(red: 0.18, green: 0.10, blue: 0.27)
let mint = Color(red: 0.72, green: 0.97, blue: 0.91)
let cream = Color(red: 1, green: 0.97, blue: 0.84)
let pink = Color(red: 1, green: 0.24, blue: 0.43)
let gold = Color(red: 1, green: 0.79, blue: 0.12)
let candy = [pink, gold, Color(red: 0.17, green: 0.84, blue: 0.76),
             Color(red: 0.65, green: 0.49, blue: 1), Color.orange, Color.cyan]
let names = ["Pip", "Sunny", "Sprout", "Mochi", "Peach", "Bubble"]
let notes = [
    "A little detour will lead you to a favorite new place.",
    "Someone still smiles about a kind thing you did.",
    "An idea you tucked away is ready to bloom.",
    "A friend will hear your laugh and feel at home.",
    "Your next small step will be easier than you think.",
    "A familiar song will find you at just the right time.",
    "Give the nearest spoon a very important job title.",
    "Wave at a plant like an old friend across a station.",
    "Draw a duck with your eyes closed. Give it a hat.",
    "Narrate your next sip like a sports commentator.",
    "Invent a tiny victory dance for finishing a task.",
    "Name a cloud after your favorite snack."
]

struct Ticket: Codable, Equatable {
    var figure: Int
    var note: Int
}
struct Book: Codable, Equatable {
    var found = Set<Int>()
    var next = Date.distantPast
    var ticket: Ticket?
    var opened = false
    var previous: Int?
    func ready(_ date: Date) -> Bool { date >= next }
    mutating func draw(_ date: Date, extra: Bool) {
        guard ticket == nil, ready(date) || extra else { return }
        if ready(date) { next = date.addingTimeInterval(3600) }
        let unseen = names.indices.filter { !found.contains($0) }
        let figure = unseen.randomElement() ?? names.indices.randomElement()!
        let note = notes.indices.filter { $0 != previous }.randomElement()!
        ticket = Ticket(figure: figure, note: note)
        previous = note
        opened = false
    }
    mutating func reveal() {
        guard let ticket else { return }
        found.insert(ticket.figure)
        opened = true
    }
    mutating func finish() {
        guard opened else { return }
        ticket = nil
        opened = false
    }
    static func parse(_ raw: String?) throws -> Book {
        guard let raw else { return Book() }
        let b = try JSONDecoder().decode(Book.self, from: Data(raw.utf8))
        guard b.found.allSatisfy(names.indices.contains),
              b.ticket.map({ names.indices.contains($0.figure) && notes.indices.contains($0.note) && (!b.opened || b.found.contains($0.figure)) }) ?? !b.opened
        else { throw CocoaError(.fileReadCorruptFile) }
        return b
    }
}

@MainActor final class Store: ObservableObject {
    static let shared = Store()
    @Published var book = Book()
    @Published var loaded = false
    @Published var error = false
    private var saving = false
    private let key = "oracle.book"
    func load() async {
        guard !loaded else { return }
        error = false
        do {
            let saved = try await DM.storageGet(key)
            if !loaded { book = try Book.parse(saved); loaded = true }
        } catch { self.error = true }
    }
    func save() {
        guard !saving else { return }
        saving = true
        error = false
        Task {
            defer { saving = false }
            do {
                var snapshot: Book
                repeat {
                    snapshot = book
                    let raw = String(decoding: try JSONEncoder().encode(snapshot), as: UTF8.self)
                    try await DM.storageSet(key, raw)
                } while snapshot != book
            } catch { self.error = true }
        }
    }
}

// Replay a short, deterministic rigid-disc simulation as the handle turns.
struct Marble {
    var x, y: Double
    var vx = 0.0, vy = 0.0, angle = 0.0
    static let frames: [[Marble]] = {
        var balls = (0..<12).map { i in
            Marble(x: 46 + Double(i % 5)*47 + (i >= 10 ? 70 : 0),
                   y: 167 - Double(i/5)*41, angle: Double(i)*1.7)
        }
        var result = [balls]
        for step in 0..<240 {
            for i in balls.indices {
                var b = balls[i]
                if step < 125 && step % 40 == 0 && b.y > 130 {
                    b.vy = -Double(38 + (i*17+step)%19)/10
                    b.vx += sin(Double(i+step))*2.6
                }
                b.vy += 0.115
                b.x += b.vx
                b.y += b.vy
                b.angle += b.vx/23 + b.vy*0.009
                balls[i] = b
            }
            for _ in 0..<4 {
                for i in balls.indices {
                    var a = balls[i]
                    for j in 0..<i {
                        var b = balls[j]
                        let dx = a.x-b.x, dy = a.y-b.y
                        let d = max(0.001,hypot(dx,dy))
                        if d >= 46 { continue }
                        let nx = dx/d, ny = dy/d
                        let push = (46-d)*0.5
                        let impact = max(0, ((b.vx-a.vx)*nx+(b.vy-a.vy)*ny)*0.72)
                        a.x += nx*push; a.y += ny*push
                        b.x -= nx*push; b.y -= ny*push
                        a.vx += impact*nx; a.vy += impact*ny
                        b.vx -= impact*nx; b.vy -= impact*ny
                        balls[j] = b
                    }
                    if a.x < 44 || a.x > 236 { a.vx *= -0.55; a.x = min(236,max(44,a.x)) }
                    if a.y < 62 || a.y > 167 {
                        a.vy *= -0.42; a.vx *= 0.93
                        a.y = min(167,max(62,a.y))
                    }
                    balls[i] = a
                }
            }
            for i in balls.indices {
                balls[i].x = max(44,min(236,balls[i].x))
                balls[i].y = max(62,min(167,balls[i].y))
            }
            result.append(balls)
        }
        return result
    }()
}

struct Cabinet: View {
    var turn: Double
    var elapsed: Double?
    var tiny = false
    var color: Int
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width/280,size.height/324)
            ctx.translateBy(x: (size.width-280*s)/2,y: (size.height-324*s)/2)
            ctx.scaleBy(x: s,y: s)
            let line = min(10,max(4,0.85/s))
            func box(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ r: Double,_ fill: Color,_ border: Double = 0) {
                let p = Path(roundedRect: CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
                ctx.fill(p,with:.color(fill))
                if border > 0 { ctx.stroke(p,with:.color(ink),lineWidth:border) }
            }
            func ball(_ x: Double,_ y: Double,_ radius: Double,_ angle: Double,_ id: Int) {
                var g = ctx
                g.translateBy(x:x,y:y)
                g.rotate(by:.radians(angle))
                let r = radius
                let p = Path(ellipseIn:CGRect(x:-r,y:-r,width:r*2,height:r*2))
                g.fill(p,with:.color(candy[id%6]))
                if !tiny {
                    var half = Path()
                    half.move(to:CGPoint(x:-r,y:0))
                    half.addQuadCurve(to:CGPoint(x:r,y:0),control:CGPoint(x:0,y:r*0.45))
                    half.addArc(center:.zero,radius:r,startAngle:.zero,endAngle:.degrees(180),clockwise:false)
                    g.fill(half,with:.color(cream))
                    g.stroke(half,with:.color(ink),lineWidth:2)
                    g.fill(Path(ellipseIn:CGRect(x:-r*0.52,y:-r*0.68,width:r*0.46,height:r*0.28)),with:.color(.white))
                }
                g.stroke(p,with:.color(ink),lineWidth:line*0.75)
            }
            box(15,20,250,192,43,mint,line)
            if tiny {
                ball(87,93,46,0,0); ball(191,96,46,0,3); ball(141,156,46,0,1)
            } else {
                let frame = min(240,Int(turn*140+(elapsed ?? 0)*120))
                for (i,b) in Marble.frames[frame].enumerated() {
                    ball(b.x,b.y,23,b.angle,i)
                }
                box(24,54,9,74,5,.white.opacity(0.67))
            }
            box(9,7,262,35,17,pink,line)
            box(31,13,124,6,3,.white.opacity(0.65))
            box(6,188,268,129,27,pink,line)
            box(12,289,256,22,11,ink.opacity(0.22))
            box(19,195,242,6,3,.white.opacity(0.58))
            box(149,215,103,79,19,ink)
            box(155,222,91,64,15,Color.purple.opacity(0.38))
            if let t = elapsed, t >= 0.18 {
                let u = min(1,(t-0.18)/0.72)
                let fall = min(1,u*2.4)
                let bounce = max(0,(u-1/2.4)*1.714)
                let y = 161+99*fall*fall-30*abs(sin(bounce*6.283))*(1-bounce)
                ball(202+sin(10*u)*13*(1-u),y,23,7*u,color)
            }
            box(27,205,98,98,49,cream,line)
            box(36,214,80,80,40,gold,line)
            ctx.translateBy(x:76,y:254)
            ctx.rotate(by:.degrees(turn*360-35))
            box(-46,-14,92,28,14,cream,line)
            box(16,-9,18,18,9,pink)
        }
    }
}

struct Friend: View {
    let id: Int
    var body: some View {
        Canvas { g,size in
            let scale = min(size.width,size.height)/100
            g.scaleBy(x:scale,y:scale)
            func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color,_ stroke:Bool = true) {
                let path = Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h))
                g.fill(path,with:.color(color))
                if stroke { g.stroke(path,with:.color(ink),lineWidth:3) }
            }
            let hue = candy[id]
            for x in [21.0,55] { oval(x,77,24,15,cream) }
            switch id {
            case 0:
                for x in [13.0,59] { oval(x,15,28,30,hue) }
            case 1:
                for i in 0..<10 {
                    let a = Double(i)*Double.pi/5
                    oval(39+36*cos(a),42+36*sin(a),22,22,.orange)
                }
            case 2:
                oval(19,8,31,20,.green); oval(49,5,28,22,.green)
            case 3:
                for x in [25.0,56] { oval(x,3,19,44,hue); oval(x+5,10,9,25,cream,false) }
            case 4:
                oval(4,33,92,39,pink); oval(31,9,38,32,pink)
            default:
                oval(2,49,21,24,hue); oval(77,49,21,24,hue); oval(39,9,22,30,hue)
            }
            oval(13,24,74,62,hue)
            oval(24,41,52,36,cream,false)
            for x in [33.0,59] { oval(x,50,8,11,ink,false); oval(x+1,51,3,3,.white,false) }
            for x in [26.0,64] { oval(x,62,10,5,pink,false) }
            var smile = Path()
            smile.move(to:.init(x:44,y:62))
            smile.addQuadCurve(to:.init(x:56,y:62),control:.init(x:50,y:71))
            g.stroke(smile,with:.color(ink),lineWidth:3)
        }
    }
}

struct Rotation {
    var value = 0.0
    var last: Double?
    mutating func track(_ point: CGPoint, center: Double, target: Double) {
        let x = point.x-center, y = point.y-center
        guard hypot(x,y) > center*0.22 else { last = nil; return }
        let angle = atan2(y,x)
        defer { last = angle }
        guard let last else { return }
        let delta = angle-last
        value = max(0,min(1,value+atan2(sin(delta),cos(delta))/target))
    }
}

struct Oracle: View {
    let c: PopupContext
    @ObservedObject private var store = Store.shared
    @State private var crank = Rotation()
    @State private var twist = Rotation()
    @State private var drop: Date?
    @State private var splitting = false
    @State private var extra = false
    @State private var shelf = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var example: String { c.isPreview ? (c.previewExample ?? "") : "" }
    var book: Book {
        if !c.isPreview { return store.book }
        if c.previewState == .empty || c.previewState == .loading { return Book() }
        var b = Book(found:[0,2,3])
        if example == "Empty shelf" { return Book() }
        if example == "Full shelf" { b.found = Set(names.indices) }
        if example == "Extra" { b.next = Date().addingTimeInterval(2300) }
        if ["Twist","Slip"].contains(example) {
            b.ticket = Ticket(figure:3,note:9)
            b.opened = example == "Slip"
        }
        return b
    }
    var showingShelf: Bool { shelf || example.lowercased().contains("shelf") }
    var loading: Bool { c.isPreview ? c.previewState == .loading : !store.loaded }
    var busy: Bool { drop != nil || splitting || example == "Drop" }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text(showingShelf ? "My shelf" : "Capsule Oracle")
                    .font(.system(size:23,weight:.black,design:.rounded))
                Spacer()
                Button { shelf.toggle() } label: {
                    Label(showingShelf ? "Back" : "Shelf  \(book.found.count)/6",
                          systemImage: showingShelf ? "arrow.left" : "square.grid.2x2.fill")
                        .padding(.horizontal,12).frame(height:36)
                        .background(cream,in:Capsule())
                        .overlay(Capsule().strokeBorder(ink,lineWidth:2))
                }.disabled(busy || loading)
            }.frame(height:48)
            Spacer()
            if !c.isPreview && store.error {
                Cabinet(turn:0,elapsed:nil,color:0).frame(width:220,height:260)
                Text(store.loaded ? "Couldn’t save your shelf." : "Couldn’t read your shelf.").padding()
                action("Try again") {
                    if store.loaded { store.save() } else { Task { await store.load() } }
                }
            } else if showingShelf {
                collection
            } else if let t = book.ticket, drop == nil {
                if book.opened { slip(t) } else { capsule(t) }
            } else {
                if !book.ready(.now) && !extra && !busy {
                    TimelineView(.periodic(from:.now,by:1)) { clock in
                        machine(clock.date)
                    }
                } else {
                    machine(.now)
                }
            }
            Spacer()
        }
        .padding(18).frame(width:368,height:514)
        .font(.system(size:14,weight:.bold,design:.rounded))
        .foregroundStyle(ink).buttonStyle(.plain)
        .background(LinearGradient(colors:[mint,Color(red:0.87,green:0.95,blue:1)],startPoint:.top,endPoint:.bottom))
        .task { if !c.isPreview { await store.load() } }
        .task(id:drop) {
            guard drop != nil else { return }
            try? await Task.sleep(for:.milliseconds(1100))
            if !Task.isCancelled { drop = nil; crank = Rotation() }
        }
        .task(id:splitting) {
            guard splitting else { return }
            try? await Task.sleep(for:.milliseconds(reduced ? 0 : 380))
            if !Task.isCancelled {
                store.book.reveal()
                store.save()
                splitting = false
                twist = Rotation()
            }
        }
    }

    func action(_ label:String, perform:@escaping ()->Void) -> some View {
        Button(action:perform) {
            Text(label).padding(.horizontal,22).frame(height:38)
                .background(gold,in:Capsule()).overlay(Capsule().strokeBorder(ink,lineWidth:2))
        }
    }

    func machine(_ now: Date) -> some View {
        let ready = book.ready(now)
        let enabled = !loading && !busy && (ready || extra)
        let minutes = Int(ceil(min(3600,max(0,book.next.timeIntervalSince(now)))/60))
        return VStack(spacing:12) {
            ZStack(alignment:.topLeading) {
                if example == "Drop" {
                    Cabinet(turn:1,elapsed:0.71,color:2)
                } else if let drop {
                    DMAnimation(c,fps:30) { _ in
                        Cabinet(turn:1,elapsed: max(0,Date().timeIntervalSince(drop)),color:book.ticket?.figure ?? 0)
                    }
                } else {
                    Cabinet(turn:crank.value,elapsed:nil,color:0)
                }
                Color.clear.frame(width:120,height:120).contentShape(Circle())
                    .gesture(drag(opening:false))
                    .allowsHitTesting(enabled)
                    .offset(x:16,y:194)
            }.frame(width:280,height:324)
            VStack(spacing:7) {
                if loading {
                    Text("Getting your shelf ready").font(.headline)
                } else if busy {
                    Text("Here it comes!").font(.headline)
                } else if enabled {
                    Label("Drag the crank clockwise",systemImage:"arrow.clockwise")
                        .font(.system(size:19,weight:.heavy,design:.rounded))
                    Text(crank.value > 0 ? "\(Int(crank.value*100))% turned" : ready ? "One free turn ready" : "Extra turn ready")
                } else {
                    Text("Free turn in \(minutes) \(minutes == 1 ? "minute" : "minutes")")
                    action("Take an extra turn") { extra = true }
                }
            }.frame(height:72)
        }
    }
    func drag(opening:Bool) -> some Gesture {
        DragGesture(minimumDistance:0).onChanged { event in
            guard !busy, !c.isPreview else { return }
            if opening {
                twist.track(event.location,center:108,target:.pi)
                if twist.value >= 0.999 { splitting = true }
            } else {
                crank.track(event.location,center:60,target:2 * .pi)
                if crank.value >= 0.999 {
                    store.book.draw(Date(),extra:extra)
                    guard store.book.ticket != nil else { return }
                    store.save()
                    extra = false
                    if reduced { crank = Rotation() } else { drop = Date() }
                }
            }
        }.onEnded { _ in crank.last = nil; twist.last = nil }
    }
    func capsule(_ t: Ticket) -> some View {
        VStack(spacing:26) {
            ZStack {
                ForEach([false,true],id:\.self) { top in
                    ZStack {
                        Circle().fill(top ? candy[t.figure] : cream)
                        Circle().strokeBorder(ink,lineWidth:5)
                        if top {
                            Capsule().fill(.white.opacity(0.72)).frame(width:58,height:14)
                                .rotationEffect(.degrees(-30)).offset(x:-39,y:-63)
                            Image(systemName:"star.fill").font(.system(size:38)).offset(y:-40)
                        } else {
                            Image(systemName:"arrow.clockwise").font(.system(size:40,weight:.heavy)).offset(y:45)
                        }
                        Rectangle().fill(ink).frame(height:6)
                    }
                    .frame(width:216,height:216)
                    .mask(Rectangle().frame(height:108).offset(y:top ? -54 : 54))
                    .offset(y:splitting ? (top ? -34 : 34) : 0)
                    .animation(reduced ? nil : .easeOut(duration:0.32),value:splitting)
                }
            }
            .rotationEffect(.degrees(twist.value*180))
            .frame(width:216,height:216).contentShape(Circle()).gesture(drag(opening:true))
            .padding(.vertical,36)
            VStack(spacing:8) {
                Text("Twist to open").font(.system(size:24,weight:.black,design:.rounded))
                Text("Drag clockwise half a turn")
            }
        }
    }
    func slip(_ t: Ticket) -> some View {
        VStack(spacing:14) {
            Friend(id:t.figure).frame(width:112,height:112)
            Text(names[t.figure]).font(.system(size:23,weight:.black,design:.rounded))
            VStack(spacing:12) {
                Text(t.note < 6 ? "YOUR FORTUNE" : "SILLY CHALLENGE").tracking(1.5)
                    .font(.system(size:12,weight:.heavy))
                Text(notes[t.note]).font(.system(size:20,weight:.bold,design:.rounded))
                    .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
            }.padding(20).frame(maxWidth:.infinity,minHeight:154)
                .background(cream,in:RoundedRectangle(cornerRadius:14))
                .overlay(RoundedRectangle(cornerRadius:14).stroke(ink,lineWidth:2))

            action("Back to machine") { store.book.finish(); store.save() }.padding(.top,8)
        }
    }
    var collection: some View {
        VStack(spacing:26) {
            ForEach(0..<2) { row in
                VStack(spacing:9) {
                    HStack(spacing:12) {
                        ForEach(0..<3) { column in
                            let i = row*3+column
                            let got = book.found.contains(i)
                            VStack(spacing:8) {
                                if got { Friend(id:i).frame(width:88,height:88) }
                                else {
                                    Image(systemName:"lock.fill").font(.title)
                                        .frame(width:88,height:88).background(.white.opacity(0.48),in:Circle())
                                }
                                Text(got ? names[i] : "Hidden")
                            }
                        }
                    }
                    Capsule().fill(cream).frame(height:13).overlay(Capsule().strokeBorder(ink,lineWidth:2))
                }
            }
            Text(book.found.isEmpty ? "Open a capsule to meet your first friend." :
                 book.found.count == 6 ? "All six friends are home!" : "\(book.found.count) of 6 friends found")
        }
    }
}
