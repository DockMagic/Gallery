import DockMagicKit
import SwiftUI
import AppKit
import Combine

struct FridgeMagnets: DockWidget {
    let id = "fridge-magnets"
    let name = "Fridge Magnets"
    let symbol = "refrigerator"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 448, height: 488)
        return PopupSizing(preferred:s, min:s, max:s)
    }
    var previewExamples: [String] { ["Note"] }
    var previewStates: [PreviewState] { [.empty, .loading] }
    func tile(_ c: TileContext) -> some View { Mini(c:c) }
    func popup(_ c: PopupContext) -> some View { Door(c:c) }
}

extension Color {
    init(rgb n:Int) {
        self.init(red:Double(n>>16)/255, green:Double(n>>8 & 255)/255, blue:Double(n & 255)/255)
    }
}
let ink = Color(rgb:0x163738)
let candy = [0xf44143,0xffb509,0x2282ec,0xea5393,0x099e70,0x924bdc].map(Color.init(rgb:))

struct Piece: Identifiable, Codable, Equatable {
    var id = UUID()
    var text:String
    var kind:Int // -1 word, 0...5 letters, 6...8 souvenirs
    var x:CGFloat
    var y:CGFloat
    var angle:Double
    var custom = false
    var width:CGFloat {
        if kind == 6 { return 82 }
        if kind >= 0 { return kind >= 7 ? 54 : 38 }
        let font = NSFont(name:"Georgia-Bold",size:19) ?? .boldSystemFont(ofSize:19)
        return max(38,ceil((text as NSString).size(withAttributes:[.font:font]).width)+20)
    }
    var height:CGFloat { kind < 0 ? 34 : 48 }
    func placed(_ point:CGPoint, angle a:Double) -> Piece {
        var p = self
        let t = abs(a) * .pi / 180
        let dx = (width*cos(t)+height*sin(t))/2 + 4
        let dy = (width*sin(t)+height*cos(t))/2 + 5
        p.x = min(378-dx,max(dx,point.x))
        p.y = min(392-dy,max(dy,point.y))
        p.angle = a
        return p
    }
    func hits(_ q:Piece) -> Bool {
        abs(q.y-y) < (height+q.height)/2+6 && abs(q.x-x) < (width+q.width)/2+7
    }
}

struct Board: Codable, Equatable {
    var draft = ""
    var pieces = [
        Piece(text:"H",kind:0,x:55,y:44,angle:-12),
        Piece(text:"E",kind:1,x:105,y:49,angle:7),
        Piece(text:"L",kind:2,x:150,y:43,angle:-6),
        Piece(text:"L",kind:4,x:193,y:47,angle:9),
        Piece(text:"O",kind:3,x:240,y:40,angle:-8),
        Piece(text:"Cherries",kind:7,x:323,y:50,angle:12),
        Piece(text:"the",kind:-1,x:58,y:111,angle:-5),
        Piece(text:"moon",kind:-1,x:131,y:108,angle:2),
        Piece(text:"eats",kind:-1,x:209,y:110,angle:-3),
        Piece(text:"my",kind:-1,x:111,y:153,angle:4),
        Piece(text:"socks",kind:-1,x:182,y:151,angle:-4),
        Piece(text:"Alpine sunset",kind:6,x:305,y:145,angle:10),
        Piece(text:"Fried egg",kind:8,x:43,y:215,angle:-18),
        Piece(text:"you",kind:-1,x:121,y:213,angle:-7),
        Piece(text:"love",kind:-1,x:210,y:223,angle:6),
        Piece(text:"pizza",kind:-1,x:311,y:206,angle:-8),
        Piece(text:"I",kind:5,x:51,y:352,angle:10),
        Piece(text:"we",kind:-1,x:119,y:352,angle:6),
        Piece(text:"dance",kind:-1,x:210,y:352,angle:-6),
        Piece(text:"A",kind:2,x:293,y:355,angle:8),
        Piece(text:"!",kind:0,x:339,y:346,angle:13)
    ]
    var candidate:Piece? {
        let s = draft.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ")
        guard !s.isEmpty, s.count <= 20 else { return nil }
        let p = Piece(text:s,kind:s.count == 1 ? pieces.count % 6 : -1,x:0,y:0,angle:0,custom:true)
        return p.width <= 310 ? p : nil
    }
    func space(for p:Piece) -> Piece? {
        let obstacles = pieces.map { piece -> CGRect in
            let t = abs(piece.angle) * .pi / 180
            let w = piece.width * cos(t) + piece.height * sin(t) + p.width + 8
            let h = piece.width * sin(t) + piece.height * cos(t) + p.height + 8
            return CGRect(x:piece.x-w/2,y:piece.y-h/2,width:w,height:h)
        }
        for y in stride(from:392-p.height/2-5, through:p.height/2+5, by:-4) {
            for x in stride(from:p.width/2+4, through:374-p.width/2, by:4) {
                let q = p.placed(CGPoint(x:x,y:y),angle:0)
                if !obstacles.contains(where: { $0.contains(CGPoint(x:x,y:y)) }) { return q }
            }
        }
        return nil
    }
    mutating func add() -> Bool {
        guard let p = candidate, let q = space(for:p) else { return false }
        pieces.append(q)
        draft = ""
        return true
    }
    mutating func shake() {
        var result = [Piece]()
        for p in pieces.shuffled().sorted(by: { Int($0.width/60) > Int($1.width/60) }) {
            var best = p
            var score = CGFloat.infinity
            for _ in 0..<180 {
                let q = p.placed(CGPoint(x:CGFloat.random(in:0...378),y:CGFloat.random(in:0...392)),angle:.random(in:-14...14))
                let overlap = result.reduce(CGFloat.zero) { sum,b in
                    sum + max(0,(q.width+b.width)/2+10-abs(q.x-b.x))*max(0,(q.height+b.height)/2+10-abs(q.y-b.y))
                }
                if overlap < score { best = q; score = overlap }
                if overlap == 0 { break }
            }
            result.append(best)
        }
        pieces = result
    }
    var encoded:String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func decode(_ s:String) throws -> Board {
        let b = try JSONDecoder().decode(Board.self,from:Data(s.utf8))
        guard Set(b.pieces.map(\.id)).count == b.pieces.count,
              b.pieces.allSatisfy({ (-1...8).contains($0.kind) && $0.width <= 310 && abs($0.angle)<=20 }) else { throw CocoaError(.fileReadCorruptFile) }
        return b.pieces.isEmpty ? Board() : b
    }
}

final class Fridge:ObservableObject {
    static let shared = Fridge()
    @Published var board = Board()
    @Published var ready = false
    @Published var error = false
    private var pending:Task<Void,Never>?
    init() { Task { await load() } }
    @MainActor func load() async {
        error = false
        do {
            if let s = try await DM.storageGet("door") { board = try Board.decode(s) }
            ready = true
        } catch { self.error = true }
    }
    @MainActor func save() {
        guard ready else { return }
        let value = board.encoded
        let previous = pending
        pending = Task {
            await previous?.value
            do { try await DM.storageSet("door",value); error = false }
            catch { self.error = true }
        }
    }
}

struct Enamel:View {
    let r:CGFloat
    var body:some View {
        let shape = RoundedRectangle(cornerRadius:r)
        shape.fill(LinearGradient(colors:[0xacf0d8,0x8edfc7,0x76ccb6,0x60b59f].map(Color.init(rgb:)),startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(shape.strokeBorder(.linearGradient(colors:[.white.opacity(0.95),.white.opacity(0.25),ink.opacity(0.4)],startPoint:.top,endPoint:.bottom),lineWidth:r*0.15))
            .overlay(shape.inset(by:r*0.2).stroke(.white.opacity(0.32),lineWidth:r*0.06))
    }
}
struct Handle:View {
    var body:some View {
        Capsule().fill(.linearGradient(colors:[ink,.white,Color.gray,.white,ink],startPoint:.leading,endPoint:.trailing))
            .overlay(Capsule().strokeBorder(ink.opacity(0.45)))
            .shadow(color:ink.opacity(0.55),radius:2,x:2,y:3)
    }
}
struct Letter:View {
    let s:String
    let color:Color
    let size:CGFloat
    var body:some View {
        Text(s).font(.system(size:size,weight:.black,design:.rounded))
            .foregroundStyle(.linearGradient(colors:[color,color.opacity(0.88)],startPoint:.bottom,endPoint:.top))
            .shadow(color:.white.opacity(0.85),radius:0,y:-size*0.023)
            .shadow(color:color,radius:0,y:size*0.045)
            .shadow(color:ink.opacity(0.65),radius:size*0.02,x:size*0.02,y:size*0.06)
            .lineLimit(1).minimumScaleFactor(0.57)
    }
}
struct Souvenir:View {
    let kind:Int
    var body:some View {
        Canvas { g,b in
            let w:CGFloat = kind == 6 ? 82 : 54
            g.scaleBy(x:b.width/w,y:b.height/48)
            func dot(_ x:CGFloat,_ y:CGFloat,_ d:CGFloat,_ color:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:d,height:d)),with:.color(color))
            }
            if kind == 6 {
                g.fill(Path(roundedRect:CGRect(x:0,y:0,width:82,height:48),cornerRadius:6),with:.color(.white))
                let rect = CGRect(x:4,y:4,width:74,height:40)
                g.clip(to:Path(roundedRect:rect,cornerRadius:3))
                g.fill(Path(rect),with:.linearGradient(Gradient(colors:[candy[0],candy[1]]),startPoint:.zero,endPoint:CGPoint(x:0,y:36)))
                dot(48,9,20,Color(rgb:0xfff1a4))
                func mountain(_ x:CGFloat,_ y:CGFloat,_ h:CGFloat,_ c:Color) {
                    var p = Path()
                    p.move(to:CGPoint(x:x,y:y))
                    p.addLine(to:CGPoint(x:x-h,y:y+h))
                    p.addLine(to:CGPoint(x:x+h,y:y+h))
                    p.closeSubpath()
                    g.fill(p,with:.color(c))
                }
                mountain(56,23,25,Color(rgb:0x6566aa))
                mountain(28,11,36,Color(rgb:0x164772))
                mountain(28,11,10,.white)
                mountain(12,29,20,ink)
                mountain(69,31,20,ink)
            } else if kind == 7 {
                for x:CGFloat in [13,40] {
                    var p = Path()
                    p.move(to:CGPoint(x:x,y:31))
                    p.addQuadCurve(to:CGPoint(x:30,y:4),control:CGPoint(x:x+4,y:12))
                    g.stroke(p,with:.color(ink),lineWidth:3)
                    dot(x-12,24,24,Color(rgb:0xb61538))
                    dot(x-12,23,21,candy[0])
                    dot(x-7,27,5,.white)
                }
                var leaf = Path()
                leaf.move(to:CGPoint(x:28,y:5))
                leaf.addQuadCurve(to:CGPoint(x:52,y:12),control:CGPoint(x:43,y:-6))
                leaf.addQuadCurve(to:CGPoint(x:28,y:5),control:CGPoint(x:36,y:17))
                g.fill(leaf,with:.color(Color(rgb:0x057452)))
            } else {
                dot(0,9,38,.white)
                dot(16,1,38,.white)
                dot(23,18,29,.white)
                dot(14,10,26,Color.orange)
                dot(15,10,23,.yellow)
                dot(19,14,6,.white)
            }
        }
    }
}
extension Board {
    static let starter = Board()
    static let note: Board = {
        var b = starter
        b.draft = "buy more milk"
        _ = b.add()
        return b
    }()

    // Keep the most recently handled piece visible, then fill separated spots.
    func miniature(spacing: CGFloat) -> [Piece] {
        guard spacing > 0 else { return pieces }
        var chosen = [Piece]()
        for p in pieces.reversed() {
            if !chosen.contains(where: { hypot($0.x-p.x, $0.y-p.y) < spacing }) {
                chosen.append(p)
            }
        }
        return chosen.reversed()
    }
}

struct Mini:View {
    let c:TileContext
    @ObservedObject var model = Fridge.shared

    @ViewBuilder func mark(_ p:Piece, simple:Bool) -> some View {
        if simple {
            let colors = candy + [Color(rgb:0x23558e),candy[0],candy[1]]
            Capsule().fill(p.kind < 0 ? Color(rgb:0xfff6dc) : colors[p.kind])
                .frame(width:p.kind < 0 ? 73 : 55,height:p.kind < 0 ? 38 : 55)
        } else if p.kind < 0 {
            RoundedRectangle(cornerRadius:7).fill(Color(rgb:0xfff8e5))
                .frame(width:p.width,height:p.height)
                .shadow(color:ink.opacity(0.55),radius:2,y:4)
        } else if p.kind < 6 {
            Letter(s:p.text,color:candy[p.kind],size:48)
                .frame(width:p.width,height:p.height)
        } else {
            Souvenir(kind:p.kind).frame(width:p.width,height:p.height)
        }
    }

    var body:some View {
        let d = min(c.size.width,c.size.height*0.9)*0.91
        let board = c.isPreview ? (c.previewExample == "Note" ? Board.note : Board.starter) : model.board
        let spacing:CGFloat = c.tier == .full ? 0 : c.tier == .compact ? 88 : 116
        ZStack {
            Enamel(r:d*0.15)
            Handle().frame(width:d*0.055,height:d*0.4).offset(x:-d*0.43)
            ZStack(alignment:.topLeading) {
                ForEach(board.miniature(spacing:spacing)) { p in
                    mark(p,simple:spacing > 0)
                        .rotationEffect(.degrees(p.angle))
                        .position(x:p.x,y:p.y)
                }
            }
            .frame(width:378,height:392)
            .scaleEffect(d/448)
            .frame(width:378*d/448,height:392*d/448)
            .offset(x:14*d/448)
        }
        .frame(width:d,height:d*1.1)
        .overlay(RoundedRectangle(cornerRadius:d*0.15).strokeBorder(c.isPopupOpen ? ink : .clear,lineWidth:2))
        .brightness(c.isPressed ? -0.14 : c.isHovered ? 0.08 : 0)
        .scaleEffect(c.isPressed ? 0.91 : 1)
    }
}

struct Magnet:View {
    let p:Piece
    var body:some View {
        Group {
            if p.kind < 0 {
                Text(p.text).font(.custom("Georgia-Bold",size:19)).foregroundStyle(ink)
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .padding(.horizontal,7).frame(width:p.width,height:p.height)
                    .background(RoundedRectangle(cornerRadius:5).fill(.linearGradient(colors:[.white,Color(rgb:0xfff2d6)],startPoint:.top,endPoint:.bottom)))
                    .shadow(color:Color(rgb:0xbca582),radius:0,y:2)
            } else if p.kind < 6 {
                Letter(s:p.text,color:candy[p.kind],size:44)
            } else {
                Souvenir(kind:p.kind)
            }
        }
        .frame(width:p.width,height:p.height)
        .contentShape(Rectangle())
        .accessibilityLabel(p.text)
    }
}

struct Door:View {
    let c:PopupContext
    @ObservedObject var model = Fridge.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var moving:Piece?
    @State private var full = false
    var board:Board {
        c.isPreview ? (c.previewExample == "Note" ? Board.note : Board.starter) : model.board
    }
    var loading:Bool { c.isPreview ? c.previewState == .loading : !model.ready }
    var snap:Animation? { reduced ? nil : .spring(response:0.24,dampingFraction:0.68) }
    func drag(_ p:Piece) -> some Gesture {
        DragGesture(minimumDistance:1,coordinateSpace:.named("door"))
            .onChanged { v in
                let tilt:Double = reduced ? 0 : (v.translation.width < 0 ? -12 : 12)
                moving = p.placed(CGPoint(x:p.x+v.translation.width,y:p.y+v.translation.height),angle:tilt)
            }
            .onEnded { _ in
                guard let m = moving else { return }
                let point = CGPoint(x:(m.x/4).rounded()*4,y:(m.y/4).rounded()*4)
                withAnimation(snap) {
                    moving = nil
                    model.board.pieces.removeAll { $0.id == p.id }
                    model.board.pieces.append(p.placed(point,angle:m.angle/6))
                }
                full = false
                model.save()
            }
    }
    func add() {
        withAnimation(snap) { full = !model.board.add() }
        if !full { model.save() }
    }
    var body:some View {
        ZStack(alignment:.topLeading) {
            Enamel(r:19)
            Handle().frame(width:15,height:154).offset(x:19,y:116)
            ZStack(alignment:.topLeading) {
                ForEach(board.pieces) { p in
                    let held = moving?.id == p.id
                    let q = held ? moving ?? p : p
                    Magnet(p:p)
                        .shadow(color:ink.opacity(0.38),radius:held ? 6 : 2,x:1,y:held ? 8 : 4)
                        .rotationEffect(.degrees(q.angle))
                        .scaleEffect(held && !reduced ? 1.04 : 1)
                        .animation(snap,value:held)
                        .position(x:q.x,y:q.y)
                        .zIndex(held ? 1 : 0)
                        .gesture(drag(p))
                        .contextMenu {
                            if p.custom {
                                Button("Remove magnet") {
                                    model.board.pieces.removeAll { $0.id == p.id }
                                    full = false
                                    model.save()
                                }
                            }
                        }
                }
            }
            .frame(width:378,height:392)
            .coordinateSpace(name:"door")
            .allowsHitTesting(!loading)
            .offset(x:49,y:10)
            VStack(spacing:6) {
                HStack(spacing:8) {
                    TextField("",text:Binding(get:{board.draft},set:{
                        model.board.draft = $0
                        full = false
                        model.save()
                    }),prompt:Text("Your word").foregroundColor(ink.opacity(0.65)))
                        .textFieldStyle(.plain).padding(.horizontal,10).frame(height:34)
                        .background(.white.opacity(0.85),in:RoundedRectangle(cornerRadius:9))
                        .onSubmit { if board.candidate != nil { add() } }
                    Button(action:add) {
                        Label("Add word",systemImage:"plus").padding(.horizontal,12).frame(height:34)
                            .foregroundStyle(.white).background(ink,in:Capsule())
                    }.disabled(board.candidate == nil)
                    Button {
                        withAnimation(reduced ? nil : .spring(response:0.56,dampingFraction:0.79)) { model.board.shake() }
                        full = false
                        model.save()
                    } label: {
                        Label("Shake",systemImage:"shuffle").padding(.horizontal,12).frame(height:34)
                            .background(.white.opacity(0.72),in:Capsule())
                    }.keyboardShortcut("s",modifiers:[.command,.shift])
                }.disabled(loading)
                if model.error && !c.isPreview {
                    Button(model.ready ? "Couldn’t save. Retry" : "Couldn’t open your door. Retry") {
                        if model.ready { model.save() } else { Task { await model.load() } }
                    }
                } else {
                    Text(hint).font(.system(size:12,weight:.medium,design:.rounded))
                }
            }
            .buttonStyle(.plain).font(.system(size:14,weight:.bold,design:.rounded))
            .foregroundStyle(ink).environment(\.colorScheme,.light)
            .frame(width:408).offset(x:20,y:412)
        }.frame(width:448,height:488)
    }
    var hint:String {
        if loading { return "Opening your fridge…" }
        if full { return "Make room or right-click a word you added to remove it." }
        if !board.draft.isEmpty && board.candidate == nil { return "Enter a short word or phrase up to 20 characters." }
        return board.pieces.contains(where: \.custom) ? "Right-click a magnet you added to remove it." : "Drag magnets to make a sentence."
    }
}
