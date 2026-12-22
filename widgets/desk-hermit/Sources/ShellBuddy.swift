import DockMagicKit
import SwiftUI
import Combine

struct ShellBuddy: DockWidget {
    let id = "shell-buddy"
    let name = "Shell Buddy"
    let symbol = "beach.umbrella"
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width:392,height:432)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Cabinet","Napping","Hiding"] }
    func tile(_ c: TileContext) -> some View { BuddyTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Beach(c:c) }
}

let names = ["Honey","Lagoon","Berry","Lilac","Mint","Sunset","Denim","Peach","Plum","Fern","Rose","Sky","Cocoa"]
struct Keepsakes: Codable, Equatable {
    var worn = 0
    var shells = [0]
    var decor = Set<Int>()
    static func tide(_ date: Date, zone:TimeZone = .autoupdatingCurrent) -> Int {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        let local = cal.dateComponents([.year,.month,.day],from:date)
        cal.timeZone = TimeZone(secondsFromGMT:0)!
        let day = cal.ordinality(of:.day,in:.era,for:cal.date(from:local) ?? date) ?? 1
        return 1 + day % (names.count-1)
    }
    mutating func wear(_ i:Int) {
        guard names.indices.contains(i) else { return }
        if !shells.contains(i) { shells.append(i) }
        worn = i
    }
    func saved() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ s:String?) throws -> Self {
        guard let s else {return Self()}
        let k = try JSONDecoder().decode(Self.self,from:Data(s.utf8))
        guard k.shells.contains(0), k.shells.contains(k.worn), Set(k.shells).count == k.shells.count,
              k.shells.allSatisfy(names.indices.contains), k.decor.isSubset(of:[0,1,2]) else { throw CocoaError(.fileReadCorruptFile) }
        return k
    }
}
enum Mood:String {
    case peek = "Peeking", calm = "Relaxing", nap = "Napping", rush = "Scuttling", hide = "Hiding", joy = "Happy"
    static func poke(gap:Double) -> Mood { gap >= 0 && gap < 0.55 ? .hide : .rush }
}
@MainActor final class Buddy: ObservableObject {
    static let shared = Buddy()
    @Published var items = Keepsakes()
    @Published var ready = false
    @Published var error = false
    @Published var mood = Mood.calm
    var start = Date()
    var last = Date.distantPast
    var snack:Int?
    var routine:Task<Void,Never>?
    var write:Task<Void,Never>?
    let key = "shell-buddy.v1"
    init() {
        Task { await load() }
        react(.peek)
    }
    func load() async {
        error = false
        do { items = try Keepsakes.read(try await DM.storageGet(key)); ready = true }
        catch { self.error = true }
    }
    func save() {
        guard ready else {return}
        let snapshot = items, prev = write
        write = Task {
            await prev?.value
            do { try await DM.storageSet(key,snapshot.saved()); error = false }
            catch { self.error = true }
        }
    }
    func poke() {
        let now = Date()
        react(.poke(gap:now.timeIntervalSince(last)))
        last = now
    }
    func react(_ action:Mood, food:Int? = nil) {
        routine?.cancel()
        snack = food
        start = Date()
        mood = action
        routine = Task {
            do {
                try await Task.sleep(for:.seconds(action == .hide ? 2.4 : 1.65))
                if action == .hide {
                    start = Date()
                    mood = .peek
                    try await Task.sleep(for:.seconds(1.65))
                }
                snack = nil
                mood = .calm
                try await Task.sleep(for:.seconds(14))
                start = Date()
                mood = .peek
                try await Task.sleep(for:.seconds(1.65))
                mood = .calm
                try await Task.sleep(for:.seconds(26))
                mood = .nap
            } catch {}
        }
    }
}
extension Color {
    init(_ rgb:Int) { self.init(red:Double(rgb>>16)/255,green:Double(rgb>>8&255)/255,blue:Double(rgb&255)/255) }
}
let ink = Color(0x254949), cream = Color(0xfff7e5), sea = Color(0x186965)
let dyes = [0xf7b442,0x33abae,0xe96288,0xb193de,0x7fcaa0,0xf48249,0x537ab3,0xffaf88,0x99609b,0x85a843,0xd97877,0x75c4e4,0xb27c59]

struct Patch: View {
    let index:Int
    var body: some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/100,y:s.height/100)
            let disc = Path(ellipseIn:CGRect(x:3,y:3,width:94,height:94))
            g.fill(disc,with:.linearGradient(Gradient(colors:[Color(dyes[index]),Color(dyes[index]),Color(dyes[index]).opacity(0.8)]),startPoint:.zero,endPoint:CGPoint(x:60,y:100)))
            g.stroke(disc,with:.color(Color(0x663835).opacity(0.38)),lineWidth:3)
            if s.width > 28 {
                for j in 0..<480 {
                    let a = Double(j)*2.4, r = sqrt(Double(j))*2.05
                    let p = CGRect(x:49+r*cos(a),y:50+r*sin(a),width:1.9,height:0.9)
                    g.fill(Path(ellipseIn:p),with:.color((j%2==0 ? Color.white:Color.brown).opacity(0.24)))
                }
            }
            var line = Path()
            for i in 0...100 {
                let a = Double(i)*0.111
                let r = 2 + 0.35*Double(i)
                let p = CGPoint(x:48+r*cos(a),y:48+r*sin(a))
                if i == 0 {line.move(to:p)} else {line.addLine(to:p)}
            }
            g.stroke(line,with:.color(Color(0x612c29).opacity(0.29)),style:StrokeStyle(lineWidth:13,lineCap:.round))
            g.translateBy(x:0,y:-2)
            g.stroke(line,with:.color(cream.opacity(0.86)),style:StrokeStyle(lineWidth:8,lineCap:.round))
            if s.width > 28 {
                g.stroke(Path(ellipseIn:CGRect(x:9,y:11,width:82,height:82)),with:.color(cream),style:StrokeStyle(lineWidth:2,lineCap:.round,dash:[4,5]))
            }
        }.background(Circle().fill(Color(0x99573f)).padding(2)).shadow(color:.black.opacity(0.22),radius:1,y:1)
    }
}

struct Crab: View {
    let shell:Int
    let mood:Mood
    let t:Double
    var food:Int? = nil
    var body: some View {
        GeometryReader { geo in
            let u = min(geo.size.width,geo.size.height)/120
            let rush = mood == .rush
            let happy = mood == .joy
            let asleep = mood == .nap
            let beat = sin(t*18)
            let dip = mood == .peek ? max(0,1-t/1.5)*36 : 0
            ZStack {
                Ellipse().fill(.black.opacity(0.16)).frame(width:88*u,height:11*u).offset(y:46*u)
                Patch(index:shell).frame(width:82*u,height:82*u)
                    .rotationEffect(.degrees(rush ? beat*6 : 0))
                    .offset(x:mood == .hide ? 0 : -12*u,y:mood == .hide ? 5*u : -10*u)
                if mood != .hide {
                    Canvas { g,_ in
                        g.scaleBy(x:u,y:u)
                        let red = Color(0xe14c39), dark = Color(0x682c30), black = Color(0x352531)
                        func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color,edge:Bool=false) {
                            let p = Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h))
                            g.fill(p,with:.color(color))
                            if edge {g.stroke(p,with:.color(dark.opacity(0.6)),lineWidth:1.8)}
                        }
                        func stroke(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ width:Double,_ color:Color) {
                            var p = Path()
                            p.move(to:CGPoint(x:x,y:y)); p.addLine(to:CGPoint(x:a,y:b))
                            g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
                        }
                        for i in 0...4 {
                            let x = 28+Double(i)*14
                            let step = rush ? (i%2==0 ? beat : -beat)*5 : 0
                            stroke(x+6,88,x-3+step,103-abs(step),10,Color(0xb4372b))
                        }
                        let y = (asleep ? 86.0 : 78.0)+dip*0.24
                        oval(65,y,66,asleep ? 28:40,Color(0xff7350),edge:true)
                        for side in [-1.0,1.0] {
                            let x = 65+side*17
                            let ex = x + (happy ? sin(t*14+side)*6 : 0)
                            let ey = y-(asleep ? 10 : 29)+dip*0.58+(happy ? side*beat*4:0)
                            stroke(x,y-8,ex,ey,10,red)
                            oval(ex,ey,22,22,cream,edge:true)
                            if asleep {
                                stroke(ex-5,ey,ex+5,ey,3,black)
                            } else {
                                oval(ex+1,ey,13,15,black)
                                oval(ex+3,ey-3,4,4,.white)
                            }
                            oval(x,y+1,8,4,Color(0xffb590))
                            let cx = 62+side*39, cy = 86+(happy ? side*beat*5:0)
                            oval(cx,cy,26,24,red,edge:true)
                            oval(cx+side*5,cy-9,14,14,Color(0xff6544))
                            stroke(cx-3,cy-7,cx+3,cy-4,2,dark)
                        }
                        if u > 0.5 && !asleep {
                            var seam = Path()
                            seam.move(to:CGPoint(x:43,y:y+11))
                            seam.addQuadCurve(to:CGPoint(x:87,y:y+11),control:CGPoint(x:65,y:y+22))
                            g.stroke(seam,with:.color(cream.opacity(0.8)),style:StrokeStyle(lineWidth:1.2,lineCap:.round,dash:[2,3]))
                        }
                        var smile = Path()
                        smile.move(to:CGPoint(x:59,y:y))
                        smile.addQuadCurve(to:CGPoint(x:71,y:y),control:CGPoint(x:65,y:y+8))
                        g.stroke(smile,with:.color(black),style:StrokeStyle(lineWidth:3,lineCap:.round))
                    }.shadow(color:.black.opacity(0.18),radius:u,y:u)
                }
                if (happy || asleep) && u >= 0.29 {
                    Image(systemName:asleep ? "zzz":"heart.fill").font(.system(size:max(10,18*u),weight:.bold))
                        .foregroundStyle(asleep ? ink:Color(0xd63550)).padding(2).background(cream,in:Circle())
                        .offset(x:32*u,y:(-32+(happy ? beat*2:0))*u)
                }
                if let food, happy, t < 1.3 {
                    Token(i:food).frame(width:25*u,height:25*u).offset(x:(42-34*t)*u,y:32*u)
                }
            }.frame(width:120*u,height:120*u)
             .offset(x:rush ? sin(4*t)*8*u:0,y:rush ? -abs(beat)*3*u:0)
        }.aspectRatio(1,contentMode:.fit)
    }
}
