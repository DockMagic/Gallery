import DockMagicKit
import SwiftUI
import Combine

let brass = Color(red: 0.96, green: 0.78, blue: 0.49)
let floss: [Color] = [.white, Color(red:1,green:0.32,blue:0.38), Color(red:1,green:0.72,blue:0.24), Color(red:0.21,green:0.92,blue:0.79), Color(red:0.28,green:0.66,blue:1), Color(red:0.8,green:0.54,blue:1)]
let dyes = ["Spectrum","Coral","Honey","Jade","Sky","Lilac"]
let pins = 96
let patterns = ["Blossom","Heart","Orbit","Star"]
let factors = [5,2,1,9]
let shifts = [0,48,31,6]

struct Strand: Codable, Equatable {
    let a,b,dye: Int
    var color: Color {
        dye == 0 ? Color(hue: (Double(a)/Double(pins)+0.94).truncatingRemainder(dividingBy:1), saturation:0.72, brightness:1) : floss[dye]
    }
}

struct Piece: Codable, Equatable {
    var multiplier = 2
    var offset = 48
    var dye = 0
    var rule = true
    var hand = [Strand]()
    var threads: [Strand] {
        var result = [Strand]()
        if rule {
            for i in 0..<pins {
                let j = (i * multiplier + offset) % pins
                if i != j { result.append(Strand(a:i,b:j,dye:dye)) }
            }
        }
        return result + hand
    }
    static let blank = Piece(rule:false)
    static func decode(_ raw:String?) -> Piece {
        guard let raw else { return Piece() }
        guard let p = try? JSONDecoder().decode(Piece.self, from:Data(raw.utf8)),
              (1...16).contains(p.multiplier), (0...95).contains(p.offset),
              floss.indices.contains(p.dye), p.hand.count <= 1000,
              p.hand.allSatisfy({ (0..<pins).contains($0.a) && (0..<pins).contains($0.b) && $0.a != $0.b && floss.indices.contains($0.dye) })
        else { return .blank }
        return p
    }
    var encoded:String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
}

final class Loom: ObservableObject {
    static let shared = Loom()
    @Published var piece = Piece()
    @Published var ready = false
    @Published var error = false
    @Published var history = [Piece]()
    private var writer:Task<Void,Never>?
    @MainActor func load() async {
        guard !ready else { return }
        do {
            let raw = try await DM.storageGet("loom")
            guard !ready else { return }
            piece = Piece.decode(raw)
            ready = true
            error = false
        } catch { if !ready { self.error = true } }
    }
    @MainActor func save(_ next:Piece, previous:Piece? = nil) {
        if let previous, previous != next {
            history.append(previous)
            if history.count > 60 { history.removeFirst() }
        }
        piece = next
        let prior = writer
        writer = Task {
            await prior?.value
            do { try await DM.storageSet("loom", next.encoded); error = false }
            catch { self.error = true }
        }
    }
}

struct ThreadLoom: DockWidget {
    let id = "thread-loom"
    let name = "Thread Loom"
    let symbol = "circle.hexagongrid"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:620,height:434)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View {
        LoomTile(c:c)
    }
    func popup(_ c: PopupContext) -> some View { Studio(c:c) }
}

func point(_ index:Int,_ side:CGFloat) -> CGPoint {
    let t:Double = Double(index)*2 * .pi / Double(pins)
    let r:Double = side * (side < 100 ? 0.425 : 0.452)
    return CGPoint(x:side/2+sin(t)*r,y:side/2-cos(t)*r)
}
func nearest(_ p:CGPoint,_ side:CGFloat) -> Int? {
    let dx = p.x-side/2, dy = p.y-side/2
    guard abs(hypot(dx,dy)-side*0.452) < 20 else { return nil }
    return (Int((atan2(dx,-dy)*Double(pins)/(2 * .pi)).rounded())+pins)%pins
}

func tension(_ age:Double) -> Double {
    let u = age - 0.75
    if u < 0 { return 11 * sin(.pi * age / 0.75) }
    return u < 2 ? 7 * exp(-2*u) * sin(8*u) : 0
}

struct Board: View {
    @Environment(\.accessibilityReduceMotion) var reduce
    let strands:[Strand]
    var compact = false
    var cursor:CGPoint?
    var start:Int?
    var ink:Color = brass
    var progress:Double?
    var body:some View {
        Canvas { ctx,size in
            let s = min(size.width,size.height)
            ctx.translateBy(x:(size.width-s)/2,y:(size.height-s)/2)
            let mid = CGPoint(x:s/2,y:s/2)
            func disk(_ p:CGPoint,_ r:CGFloat)->Path {
                Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
            }
            if !compact {
                ctx.stroke(disk(mid,s*0.476),with:.color(brass.opacity(0.27)),lineWidth:0.8)
                ctx.stroke(disk(mid,s*0.452),with:.color(brass.opacity(0.19)),lineWidth:1)
            }
            let width:CGFloat = compact ? max(0.48,s*0.012) : 1.32
            func string(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ bend:Double) {
                var line = Path()
                line.move(to:a)
                if bend == 0 { line.addLine(to:b) }
                else {
                    let dx = b.x-a.x, dy = b.y-a.y
                    let k = bend/max(1,hypot(dx,dy))
                    line.addQuadCurve(to:b,control:CGPoint(x:(a.x+b.x)/2-dy*k,y:(a.y+b.y)/2+dx*k))
                }
                if !compact {
                    ctx.stroke(line.offsetBy(dx:0.4,dy:1),with:.color(.black.opacity(0.55)),lineWidth:2)
                }
                ctx.stroke(line,with:.color(color.opacity(compact ? 0.77 : 0.93)),lineWidth:width)
                if !compact {
                    ctx.stroke(line.offsetBy(dx:0,dy:-0.28),with:.color(.white.opacity(0.38)),lineWidth:0.42)
                }
            }
            for (i,t) in strands.enumerated() {
                let age = (progress ?? Double(strands.count+4))-Double(i)
                if age <= 0 { break }
                let a = point(t.a,s), end = point(t.b,s)
                let f = reduce ? 1 : min(1,age/0.75)
                let b = CGPoint(x:a.x+(end.x-a.x)*f,y:a.y+(end.y-a.y)*f)
                let bend = reduce ? 0 : tension(age)
                string(a,b,t.color,bend)
            }
            if let start, let cursor {
                string(point(start,s),nearest(cursor,s).map { point($0,s) } ?? cursor,ink,6)
            }
            let r:CGFloat = compact ? max(0.78,s*0.021) : 3.2
            let target = cursor.flatMap { nearest($0,s) }
            for i in stride(from:0,to:pins,by:compact ? (s<42 ? 8 : 4) : 1) {
                let p = point(i,s)
                if !compact {
                    if i == start || target == i {
                        ctx.stroke(disk(p,5.6),with:.color(.white),lineWidth:1.5)
                    }
                    ctx.fill(disk(CGPoint(x:p.x+0.6,y:p.y+1.6),r+0.7),with:.color(.black))
                    ctx.fill(disk(p,r),with:.linearGradient(Gradient(colors:[.white,brass,Color.brown,brass]),startPoint:CGPoint(x:p.x-1,y:p.y-r),endPoint:CGPoint(x:p.x+1,y:p.y+r)))
                } else { ctx.fill(disk(p,r),with:.color(brass)) }
            }
        }
    }
}
struct LoomTile:View {
    let c:TileContext
    @ObservedObject var loom = Loom.shared
    var body:some View {
        let piece = c.isPreview ? (c.previewState == .empty ? Piece.blank : Piece()) : loom.piece
        let side = min(c.size.width,c.size.height)*0.94
        let shape = RoundedRectangle(cornerRadius:side*0.21)
        Board(strands:piece.threads,compact:true)
            .frame(width:side,height:side)
            .background(Color(white:0.065),in:shape)
            .overlay(shape.strokeBorder(brass.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.72 : 0.22),lineWidth:c.isPopupOpen ? 2 : 1))
            .brightness(c.isHovered ? 0.1 : 0)
            .scaleEffect(c.isPressed ? 0.86 : 1)
            .frame(width:c.size.width,height:c.size.height)
            .tileValue("\(piece.threads.count) threads")
            .task { if !c.isPreview { await loom.load() } }
    }
}

struct Studio:View {
    let c:PopupContext
    @ObservedObject var loom = Loom.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start:Int?
    @State private var cursor:CGPoint?
    @State private var draft:Piece?
    @State private var run:Date?
    @State private var progress:Double?
    @State private var replay = false
    var p:Piece { c.isPreview ? (c.previewState == .empty ? .blank : Piece()) : draft ?? loom.piece }
    var busy:Bool { c.isPreview ? c.previewState == .loading : !loom.ready }
    func stop() { run = nil; progress = nil; replay = false }
    func play(_ full:Bool) {
        stop()
        guard !p.threads.isEmpty, full || !reduce else { return }
        replay = full
        progress = full ? 0 : Double(p.threads.count)-0.25
        run = Date()
    }
    func change(_ next:Piece) {
        stop()
        loom.save(next,previous:loom.piece)
    }
    func slider(_ label:String,_ key:WritableKeyPath<Piece,Int>,_ range:ClosedRange<Double>) -> some View {
        VStack(spacing:2) {
            HStack {
                Text(label)
                Spacer()
                Text(String(p[keyPath:key])).font(.system(size:16,weight:.semibold)).monospacedDigit().foregroundStyle(brass)
            }
            Slider(value:Binding(get:{ Double(p[keyPath:key]) },set:{ value in
                stop()
                var next = p
                next[keyPath:key] = Int(value.rounded())
                next.rule = true
                draft = next
            }),in:range,onEditingChanged:{ editing in
                if !editing, let d = draft { draft = nil; change(d) }
            }).tint(brass)
        }
    }
    var hint:String {
        if busy { return loom.error ? "Couldn’t open design" : "Preparing the loom" }
        if loom.error { return "Changes couldn’t be saved" }
        if replay { return "Weaving your design" }
        if p.hand.count >= 1000 { return "Hand limit reached · Undo or clear" }
        return "Drag from pin to pin"
    }
    var body:some View {
        let threads = p.threads
        HStack(spacing:16) {
            VStack(spacing:6) {
                Board(strands:threads,cursor:cursor,start:start,ink:Strand(a:start ?? 0,b:1,dye:p.dye).color,progress:progress)
                    .frame(width:374,height:374)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:0).onChanged { g in
                        guard !busy, !replay, p.hand.count < 1000, let a = nearest(g.startLocation,374) else { return }
                        stop()
                        start = a
                        cursor = g.location
                    }.onEnded { g in
                        defer { start = nil; cursor = nil }
                        guard let a = start, let b = nearest(g.location,374), a != b else { return }
                        var next = p
                        next.hand.append(Strand(a:a,b:b,dye:p.dye))
                        change(next)
                        play(false)
                    })
                HStack {
                    Text(hint)
                    Spacer()
                    Text("\(threads.count) " + (threads.count == 1 ? "thread" : "threads")).monospacedDigit()
                }.padding(.horizontal,12).foregroundStyle(brass).font(.system(size:12,weight:.medium))
            }
            .frame(width:374)
            VStack(alignment:.leading,spacing:0) {
                Text("Thread Loom").font(.system(size:27,weight:.medium,design:.serif))
                Spacer()
                Menu {
                    ForEach(patterns.indices,id:\.self) { i in
                        Button(patterns[i]) {
                            change(Piece(multiplier:factors[i],offset:shifts[i],dye:p.dye))
                            play(true)
                        }
                    }
                } label: {
                    HStack {
                        Text(patterns.indices.first(where:{ p.rule && p.hand.isEmpty && p.multiplier == factors[$0] && p.offset == shifts[$0] }).map { "Preset · " + patterns[$0] } ?? "Presets")
                        Spacer()
                        Image(systemName:"chevron.down")
                    }.padding(.horizontal,10).frame(height:32).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:8))
                }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize(horizontal:false,vertical:true)
                Spacer()
                slider("Multiplier",\.multiplier,1...16)
                Spacer()
                slider("Offset",\.offset,0...95)
                Spacer()
                Text("Thread colour").padding(.bottom,7)
                HStack(spacing:0) {
                    ForEach(dyes.indices,id:\.self) { i in
                        if i > 0 { Spacer(minLength:0) }
                        Button {
                            var next = p
                            next.dye = i
                            change(next)
                        } label: {
                            Circle().fill(i == 0 ? AnyShapeStyle(AngularGradient(colors:Array(floss.dropFirst())+[floss[1]],center:.center)) : AnyShapeStyle(floss[i]))
                                .frame(width:21,height:21)
                                .frame(width:28,height:28)
                                .overlay(Circle().strokeBorder(.white.opacity(i == p.dye ? 1 : 0),lineWidth:1.6))
                        }.help(dyes[i]).accessibilityLabel(dyes[i])
                    }
                }
                Spacer()
                HStack {
                    Button { if let prev = loom.history.popLast() { stop(); loom.save(prev) } } label: {
                        Label("Undo",systemImage:"arrow.uturn.backward").frame(height:26)
                    }.disabled(loom.history.isEmpty).keyboardShortcut("z")
                    Spacer()
                    Button { change(Piece(dye:p.dye,rule:false)) } label: {
                        Label("Clear",systemImage:"trash").frame(height:26)
                    }.disabled(threads.isEmpty)
                }
                Spacer()
                Button { if replay { stop() } else { play(true) } } label: {
                    Label(replay ? "Stop replay" : "Replay weave",systemImage:replay ? "stop.fill" : "play.fill")
                        .font(.system(size:14,weight:.semibold)).foregroundStyle(.black)
                        .frame(maxWidth:.infinity).frame(height:38).background(brass,in:RoundedRectangle(cornerRadius:10))
                }.disabled(threads.isEmpty)
            }.frame(width:186,height:390).buttonStyle(.plain).disabled(busy)
        }
        .font(.system(size:13,weight:.medium)).foregroundStyle(Color(white:0.95))
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(RadialGradient(colors:[Color(white:0.14),Color(white:0.055)],center:UnitPoint(x:0.30,y:0.48),startRadius:0,endRadius:250))
        .task { if !c.isPreview { await loom.load() } }
        .onDisappear { if let draft { change(draft) } }
        .task(id:run) {
            guard let stamp = run else { return }
            let count = Double(threads.count)
            let initial = replay ? 0 : count-0.25
            while !Task.isCancelled && run == stamp {
                let value = initial + Date().timeIntervalSince(stamp)/0.16
                if value >= count+1.75 { stop(); return }
                progress = reduce ? floor(value) : value
                try? await Task.sleep(for:.milliseconds(reduce ? 160 : 40))
            }
        }
    }
}
