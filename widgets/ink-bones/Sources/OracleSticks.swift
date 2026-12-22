import SwiftUI
import DockMagicKit
import Combine

private let ink = Color(red:0.12,green:0.15,blue:0.15)
private let redInk = Color(red:0.71,green:0.19,blue:0.12)
private let paper = Color(red:0.977,green:0.949,blue:0.87)

struct OracleSticks: DockWidget {
    let id = "oracle-sticks", name = "Oracle Sticks", symbol = "cup.and.saucer"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Shaking"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:412,height:428)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { OracleTile(c:c) }
    func popup(_ c:PopupContext) -> some View { Reading(c:c) }
}

let poems = [
    "Let the kettle sing before you answer.",
    "Follow the rain to its smallest pool.",
    "Leave a little sky between your plans.",
    "Lend your silence to a quiet voice.",
    "Plant one seed before you count the fields.",
    "Walk home by the longer road.",
    "Let a small kindness travel without a name.",
    "Open a window for an old idea.",
    "Rest your oars. The tide has work to do.",
    "Mend one thread and let the loom wait.",
    "Give the slow bud another morning.",
    "Take the first step while the mist is low.",
    "Share the peach before it softens.",
    "Let a bent branch teach you how to yield.",
    "Stop where the light falls on the stairs.",
    "Leave a blank page for the unexpected.",
    "Cross one bridge. Let the next one wait.",
    "Carry a little dawn into the evening.",
    "Write in sand what you wish to let go.",
    "Make room at the table for a new story.",
    "Look for the moon in an ordinary bowl.",
    "Water the roots you cannot see.",
    "Speak gently where the echo is long.",
    "Take one stone out of your pocket."
]
struct Draw: Codable, Equatable {
    let number:Int
    let date:Date
    var verse:String { poems[number-1] }
    static func read(_ raw:String?) throws -> [Draw] {
        let rows = try JSONDecoder().decode([Draw].self,from:Data((raw ?? "[]").utf8))
        return Array(rows.filter { (1...poems.count).contains($0.number) }.prefix(4))
    }
    static func choose(_ rows:[Draw]) -> Int {
        let choices = (1...poems.count).filter { n in !rows.contains { $0.number == n } }
        return choices.randomElement() ?? 1
    }
    static func next(_ rows:[Draw], number:Int, at date:Date) -> [Draw] {
        return [Draw(number:number,date:date)] + rows.prefix(3)
    }
    func today(_ now:Date, calendar:Calendar = .current) -> Bool {
        calendar.isDate(date,inSameDayAs:now)
    }
    static var sample:[Draw] { [24,7,22,9].map { Draw(number:$0,date:.now) } }
}

final class Journal: ObservableObject {
    static let shared = Journal()
    @Published var rows:[Draw] = []
    @Published var ready = false
    @Published var failed = false
    let key = "oracle-sticks.draws"
    private init() { Task { await load() } }
    @MainActor func load() async {
        failed = false
        do {
            rows = try Draw.read(try await DM.storageGet(key))
            ready = true
        } catch { failed = true }
    }
    @MainActor func draw(_ number:Int) {
        guard ready else { return }
        rows = Draw.next(rows,number:number,at:.now)
        save()
    }
    @MainActor func save() {
        ready = false
        failed = false
        Task {
            do {
                let value = String(decoding:try JSONEncoder().encode(rows),as:UTF8.self)
                try await DM.storageSet(key,value)
                ready = true
            } catch { failed = true }
        }
    }
}

private struct OracleTile: View {
    let c:TileContext
    @ObservedObject var book = Journal.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { clock in
            let first = c.isPreview ? (![PreviewState.empty,.loading,.failed].contains(c.previewState) ? Draw.sample.first : nil) : book.rows.first
            let n = first.flatMap { $0.today(clock.date) ? $0.number : nil }
            let h = min(c.size.height,c.size.width)
            let shape = RoundedRectangle(cornerRadius:h*0.21)
            HStack(spacing:0) {
                Cup().frame(width:min(h*0.83,c.size.width*(n == nil ? 0.86 : 0.41)),height:h*0.87)
                if let n {
                    Text(String(n)).font(.system(size:min(h*0.58,c.size.width*0.325),weight:.bold,design:.serif))
                        .foregroundStyle(redInk).padding(.trailing,2)
                }
            }
            .frame(width:c.size.width-3,height:c.size.height-3)
            .background { Sheet().clipShape(shape).opacity(c.isPressed || c.isHovered ? 0.26 : 1) }
            .background(c.isPressed ? Color(red:0.86,green:0.75,blue:0.58) : (c.isHovered ? .white : paper),in:shape)
            .overlay(shape.strokeBorder(redInk.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.65 : 0.17),lineWidth:c.isPopupOpen ? 2 : 1))
            .scaleEffect(c.isPressed ? 0.93 : 1)
            .tileValue(n.map { "Today’s stick \($0)" } ?? "Open to draw a stick")
        }
    }
}

// Fixed pigment patterns move with each object, so the grain never flickers.
private struct Brush {
    var state:UInt64 = 713
    mutating func noise() -> Double {
        state = state &* 6364136223846793005 &+ 1
        return Double(state >> 40)/8388608 - 1
    }
    mutating func edge(_ vertices:[CGPoint], _ rough:Double) -> Path {
        var p = Path()
        p.move(to:vertices[0])
        for i in vertices.indices {
            let a = vertices[i], b = vertices[(i+1)%vertices.count]
            let steps = max(1,Int(hypot(b.x-a.x,b.y-a.y)))
            for j in 1...steps {
                let f = Double(j)/Double(steps)
                p.addLine(to:CGPoint(x:a.x+(b.x-a.x)*f+noise()*rough,y:a.y+(b.y-a.y)*f+noise()*rough))
            }
        }
        p.closeSubpath()
        return p
    }
    mutating func wash(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ rough:Double) -> Path {
        let points = (0..<48).map { i -> CGPoint in
            let a = Double(i)*Double.pi/24
            return CGPoint(x:x+(w+noise()*rough)*cos(a),y:y+(h+noise()*rough)*sin(a))
        }
        return edge(points,rough*0.63)
    }
    mutating func flecks(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ count:Int,_ radius:Double) -> Path {
        var p = Path()
        for _ in 0..<count {
            let r = radius*(0.12+pow(abs(noise()),4))
            p.addEllipse(in:CGRect(x:x+w*noise(),y:y+h*noise(),width:r,height:r*0.78))
        }
        return p
    }
    mutating func streaks(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ length:Double,_ count:Int,_ slope:Double = 0) -> Path {
        var p = Path()
        for _ in 0..<count {
            let u = x+w*noise(), v = y+h*noise(), l = length*noise()
            p.move(to:CGPoint(x:u,y:v))
            p.addLine(to:CGPoint(x:u+l,y:v+l*slope+noise()*0.7))
        }
        return p
    }
}

private struct Paint {
    var fills:[(Path,Color)] = []
    mutating func add(_ p:Path,_ c:Color) { fills.append((p,c)) }
    mutating func stroke(_ p:Path,_ c:Color,_ w:Double) {
        add(p.strokedPath(StrokeStyle(lineWidth:w)),c)
    }
    func apply(_ g:inout GraphicsContext) {
        for (p,c) in fills { g.fill(p,with:.color(c)) }
    }
    static let scenery:Paint = {
        var b = Brush(), p = Paint()
        for i in 0..<6 {
            p.add(b.wash(44+b.noise(),85+b.noise(),35,34,i == 0 ? 4 : 1.4),redInk.opacity(i == 0 ? 0.14 : 0.34))
        }
        for _ in 0..<12 {
            p.add(b.wash(42+b.noise()*16,84+b.noise()*19,15,6,2),Color.orange.opacity(0.08))
        }
        p.stroke(b.streaks(43,84,31,32,13,220,-0.21),paper.opacity(0.32),0.68)
        p.add(b.flecks(44,83,38,38,530,1.9),paper.opacity(0.38))
        p.add(b.flecks(39,85,36,39,74,2.1),redInk.opacity(0.54))
        for _ in 0..<5 {
            p.add(b.wash(79+b.noise()*9,193+b.noise()*2,56,6,2.2),ink.opacity(0.105))
        }
        p.stroke(b.streaks(76,194,53,8,24,85,-0.04),ink.opacity(0.36),0.69)
        p.add(b.flecks(76,189,70,14,130,2.5),ink.opacity(0.55))
        return p
    }()
    static let vessel:Paint = {
        var b = Brush(), p = Paint()
        let outline:[CGPoint] = [.init(x:29,y:110),.init(x:58,y:117),.init(x:93,y:119),.init(x:132,y:111),.init(x:119,y:189),.init(x:93,y:196),.init(x:61,y:195),.init(x:40,y:189)]
        for a in [3.4,2.0,1.3,0.9] {
            p.add(b.edge(outline,a),ink.opacity(0.76/a))
        }
        for i in 0..<10 {
            let x = 37+Double(i)*9
            let end = x+(80-x)*0.2
            let strip:[CGPoint] = [.init(x:x-8,y:117),.init(x:x+8,y:119),.init(x:end+5,y:187),.init(x:end-7,y:191)]
            p.add(b.edge(strip,2),i == 7 || i == 3 ? paper.opacity(0.11) : Color.black.opacity(0.44))
        }
        for _ in 0..<16 {
            p.add(b.wash(80+b.noise()*31,157+b.noise()*24,10,12,4),Color.black.opacity(0.18))
        }
        for side in [-1.0,1.0] {
            for _ in 0..<18 {
                let x = 80+side*50+b.noise()*4
                var line = Path()
                line.move(to:.init(x:x,y:113+5*b.noise()))
                line.addLine(to:.init(x:x-side*11,y:182+12*b.noise()))
                p.stroke(line,ink.opacity(0.52),abs(b.noise())*1.8)
            }
        }
        p.stroke(b.streaks(80,155,41,34,9,340,-0.08),paper.opacity(0.17),0.57)
        p.add(b.flecks(82,155,45,40,630,1.6),paper.opacity(0.27))
        p.add(b.flecks(79,145,61,49,130,2.2),ink.opacity(0.64))
        for i in 0..<14 {
            let y = 111+b.noise()*4
            var lip = Path()
            lip.move(to:.init(x:28+b.noise()*5,y:y))
            lip.addQuadCurve(to:.init(x:132+b.noise()*5,y:y+1),control:.init(x:80,y:y+20+b.noise()*3))
            p.stroke(lip,i < 10 ? .black.opacity(0.57) : paper.opacity(0.45),i < 10 ? 1.9 : 0.66)
        }
        // A single unloaded brush, turning on the paper.
        for _ in 0..<49 {
            var hair = Path()
            let offset = b.noise()
            let steps = Int(87+b.noise()*12)
            for j in 0...steps {
                let f = Double(j)/100
                let a = -1.33+f*6.23
                let radius = 22+offset*(1+5*sin(f*3.6))+b.noise()*0.56
                let pt = CGPoint(x:80+radius*cos(a),y:158+radius*sin(a)*1.06)
                if j == 0 || b.noise() > 0.96-f*0.15 { hair.move(to:pt) }
                else { hair.addLine(to:pt) }
            }
            p.stroke(hair,paper.opacity(0.48),0.74)
        }
        p.add(b.wash(79,157,6,6,1),redInk)
        return p
    }()
    static let slats:[Paint] = (0...8).map { i in
        var b = Brush(state:UInt64(120+i)), p = Paint()
        let w = i == 8 ? 12.0 : 6.8+b.noise()*1.2
        let tip = b.noise()*2
        let outline:[CGPoint] = [.init(x:-w,y:2+tip),.init(x:-w+2,y:tip),.init(x:w-1,y:-tip),.init(x:w,y:2-tip),.init(x:w-0.6,y:140),.init(x:-w+0.8,y:140)]
        let shape = b.edge(outline,0.44)
        p.stroke(b.edge(outline,1.1),ink.opacity(0.33),2.4)
        p.add(shape,Color(red:0.96,green:0.82+0.055*b.noise(),blue:0.55))
        p.stroke(shape,ink.opacity(0.84),1.35)
        let ochre = Color(red:0.53,green:0.31,blue:0.08)
        for side in [-1.0,1.0] {
            let x = side*(w-1.4)
            for _ in 0..<3 {
                let band:[CGPoint] = [.init(x:x-1,y:2),.init(x:x+1,y:3),.init(x:x,y:129)]
                p.add(b.edge(band,1.1),ochre.opacity(0.24))
            }
        }
        let base = i == 8 ? 28.0 : 4.0
        p.add(b.flecks(0,base+45,w-1,45,98,1.2),ochre.opacity(0.32))
        for _ in 0..<20 {
            let x = b.noise()*(w-1), y = base+abs(b.noise())*71
            var grain = Path()
            grain.move(to:.init(x:x,y:y))
            grain.addLine(to:.init(x:x+b.noise(),y:y+abs(b.noise())*34))
            p.stroke(grain,ochre.opacity(0.42),0.46)
        }
        for y in [base+12+b.noise()*9,base+51+b.noise()*8] {
            var node = Path()
            node.move(to:.init(x:-w,y:y))
            node.addQuadCurve(to:.init(x:w,y:y+1),control:.init(x:2,y:y-4))
            p.stroke(node,ochre.opacity(0.41),4)
            p.stroke(node,ink.opacity(0.76),1.2)
            p.stroke(node.offsetBy(dx:0,dy:2),paper.opacity(0.73),1.2)
            p.add(b.wash(-w+1,y,1.6,2,0.6),ink.opacity(0.84))
            for j in 0...(i%3) {
                let mark = y+7+Double(j)*4
                p.add(b.edge([.init(x:-3,y:mark),.init(x:3,y:mark-2),.init(x:-2,y:mark+2)],0.42),ink)
            }
        }
        return p
    }
    static let mouth:Paint = {
        var b = Brush(), p = Paint()
        p.add(b.wash(80,112,51,11,1.6),ink)
        return p
    }()
}

private struct Cup:View {
    var progress:Double = 0
    var large = false
    var number:Int?
    var body:some View {
        Canvas { ctx,size in
            let height = large ? 210.0 : 170.0
            let scale = min(size.width/160,size.height/height)
            ctx.translateBy(x:size.width/2,y:size.height/2)
            ctx.scaleBy(x:scale,y:scale)
            ctx.translateBy(x:-80,y:height/2-210)
            Paint.scenery.apply(&ctx)
            let t = progress*2.2
            let strength = min(1,(1-progress)*4)
            let shake = strength*(sin(t*27)+0.48*sin(t*43))
            ctx.translateBy(x:80+shake*3,y:184)
            ctx.rotate(by:.degrees(shake*2.1))
            ctx.translateBy(x:-80,y:-184)
            Paint.mouth.apply(&ctx)
            let angles:[Double] = [-31,30,-17,16,-6,6,-23,24,0]
            let tops:[Double] = [64,61,51,55,58,49,69,67,65]
            for i in angles.indices {
                var stick = ctx
                let phase = Double(i)*2.48
                let jitter = progress == 0 ? 0 : strength*sin(phase+t*(31+Double(i)))*2.6
                let lift = i == 8 ? 54*min(1,progress*1.13)+3*sin(progress*26)*strength : abs(jitter)*1.8
                stick.translateBy(x:80,y:156)
                stick.rotate(by:.degrees(angles[i]+jitter))
                stick.translateBy(x:0,y:tops[i]-156-lift)
                stick.clip(to:Path(CGRect(x:-18,y:-5,width:36,height:158-tops[i]+lift)))
                Paint.slats[i].apply(&stick)
                if i == 8, let number, progress >= 0.65 {
                    let label = Text(String(number)).font(.system(size:14,weight:.bold,design:.serif)).foregroundColor(ink)
                    stick.draw(label,at:CGPoint(x:0,y:14))
                }
            }
            Paint.vessel.apply(&ctx)
        }
    }
}

private struct Sheet:View {
    var body:some View {
        Canvas { g,s in
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.color(paper))
            var fibers = Path()
            for i in 1...max(1,Int(s.width*s.height/38)) {
                let x = abs(sin(Double(i)*78.13)*3921).truncatingRemainder(dividingBy:s.width)
                let y = abs(cos(Double(i)*21.79)*7981).truncatingRemainder(dividingBy:s.height)
                fibers.move(to:CGPoint(x:x,y:y))
                fibers.addLine(to:CGPoint(x:x+Double(i%5),y:y+sin(x)*2))
            }
            g.stroke(fibers,with:.color(.brown.opacity(0.11)),lineWidth:0.55)
        }
    }
}

private struct Reading:View {
    let c:PopupContext
    @ObservedObject var book = Journal.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start:Date?
    @State private var pending = 1
    @State private var held = false
    @State private var job:Task<Void,Never>?
    @State private var stamping = false
    var rows:[Draw] { c.isPreview ? (![PreviewState.empty,.loading,.failed].contains(c.previewState) ? Draw.sample : []) : book.rows }
    var busy:Bool { start != nil || c.previewExample == "Shaking" }
    var error:Bool { c.isPreview ? c.previewState == .failed : book.failed }
    var loading:Bool { c.isPreview ? c.previewState == .loading : !book.ready && !error && rows.isEmpty }

    func begin() {
        guard !held,book.ready,!c.isPreview else { return }
        pending = Draw.choose(book.rows)
        held = true
        start = .now
        job = Task { @MainActor in
            do { try await Task.sleep(for:.milliseconds(2200)) } catch { return }
            guard held else { return }
            start = nil
            stamping = !reduce
            book.draw(pending)
        }
    }
    func stop() {
        held = false
        job?.cancel()
        start = nil
    }
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Text("Oracle Sticks").font(.system(size:24,weight:.semibold,design:.serif))
                Spacer()
                Text("Just for fun").font(.system(size:14,design:.serif).italic()).foregroundStyle(redInk)
            }.frame(height:32)
            HStack(spacing:8) {
                Group {
                    if let start, !reduce {
                        DMAnimation(c,fps:24) { _ in
                            Cup(progress:min(1,max(0,Date.now.timeIntervalSince(start)/2.2)),large:true,number:pending)
                        }
                    } else {
                        Cup(progress:busy ? 0.81 : (rows.isEmpty ? 0 : 1),large:true,number:busy ? (c.isPreview ? 18 : pending) : rows.first?.number)
                    }
                }
                .frame(width:160,height:210)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { _ in begin() }.onEnded { _ in stop() })
                .accessibilityLabel("Hold the cup to draw")
                VStack(spacing:12) {
                    if error {
                        Text(rows.isEmpty ? "Couldn’t open the journal." : "Draw not saved.").font(.headline)
                        Button("Try again") {
                            if rows.isEmpty { Task { await book.load() } } else { book.save() }
                        }.buttonStyle(.plain).foregroundStyle(redInk)
                    } else if busy || loading || rows.isEmpty {
                        Image(systemName:busy ? "wind" : "hand.point.up.left")
                            .font(.system(size:29)).foregroundStyle(redInk)
                        Text(loading ? "Opening the journal" : busy ? "Keep holding" : "Hold the cup")
                            .font(.system(size:22,weight:.semibold,design:.serif))
                        Text(loading ? "Gathering your sticks." : busy ? "One stick is rising." : "Shake the bamboo until one stick rises.")
                            .font(.system(size:16,design:.serif).italic())
                    } else if let first = rows.first {
                        Text(String(first.number)).font(.system(size:36,weight:.bold,design:.serif))
                            .foregroundStyle(paper).frame(width:66,height:62)
                            .background(redInk,in:RoundedRectangle(cornerRadius:6))
                            .overlay(RoundedRectangle(cornerRadius:4).inset(by:4).stroke(paper,lineWidth:1.4))
                            .rotationEffect(.degrees(-6))
                            .scaleEffect(stamping ? 1.55 : 1).opacity(stamping ? 0 : 1)
                            .onAppear { if stamping { withAnimation(.spring(response:0.34,dampingFraction:0.63)) { stamping = false } } }
                        Text(first.verse).font(.system(size:19,design:.serif).italic()).fixedSize(horizontal:false,vertical:true)
                        Text("Hold the cup to draw again").font(.system(size:12,weight:.medium)).foregroundStyle(redInk)
                    }
                }.multilineTextAlignment(.center).frame(maxWidth:.infinity)
            }.frame(height:216)
            Divider().overlay(ink.opacity(0.32))
            HStack {
                Text("Recent draws").font(.system(size:16,weight:.semibold,design:.serif))
                Spacer()
                if !rows.isEmpty { Text("Newest first").font(.system(size:12)).foregroundStyle(ink.opacity(0.7)) }
            }.frame(height:36)
            if rows.isEmpty {
                Text(error ? "Your journal is unavailable." : loading ? "Checking for past draws." : "Your last four draws will appear here.")
                    .font(.system(size:15,design:.serif).italic()).foregroundStyle(ink.opacity(0.75))
                    .frame(maxHeight:.infinity)
            } else {
                ForEach(rows.indices,id:\.self) { i in
                    HStack(spacing:9) {
                        Text(String(rows[i].number)).font(.system(size:16,weight:.bold,design:.serif)).foregroundStyle(redInk).frame(width:23)
                        Text(rows[i].verse).font(.system(size:13,design:.serif)).lineLimit(1).minimumScaleFactor(0.87)
                        Spacer(minLength:0)
                    }.frame(height:26)
                }
                Spacer(minLength:0)
            }
        }
        .foregroundStyle(ink).padding(.horizontal,20).padding(.vertical,18)
        .frame(maxWidth:.infinity,maxHeight:.infinity).background(Sheet())
        .onDisappear { stop() }
    }
}
