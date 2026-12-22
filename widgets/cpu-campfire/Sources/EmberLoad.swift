import SwiftUI
import Combine
import DockMagicKit

struct EmberLoad: DockWidget {
    let id = "ember-load"
    let name = "Ember Load"
    let symbol = "flame.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 4 }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 384, height: 456)
        return PopupSizing(preferred: s, min: s, max: s)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Embers", "Peak"] }
    func tile(_ c: TileContext) -> some View { Hearth(c: c) }
    func popup(_ c: PopupContext) -> some View { Camp(c: c) }
}

struct Reading: Codable {
    var time: Double
    var cpu: Double
    var memory: Double
    static func percent(_ n: Double) -> Double { n.isFinite ? min(100,max(0,n)) : 0 }
    init(_ time: Double, _ cpu: Double, _ memory: Double) {
        self.time = time
        self.cpu = Self.percent(cpu)
        self.memory = Self.percent(memory)
    }
    var logs: Int { min(4,1 + Int(memory / 25)) }
    var value: String { "\(Int(cpu.rounded()))%" }
}

struct History {
    var points: [Reading] = []
    var toast = 0.0
    var last: Reading? { points.last }
    var stage: String { toast >= 1 ? "Charred" : toast >= 0.65 ? "Toasty" : toast >= 0.3 ? "Golden" : "Fresh" }
    mutating func add(_ p: Reading) {
        if let old = last {
            let gap = p.time - old.time
            if gap < 0 { points.removeAll() }
            if gap > 0 && gap <= 9 { toast += gap * (1 + p.cpu/20) / 240
                if toast > 0.999999 { toast = 1 } }
        }
        points.removeAll { p.time - $0.time > 180 }
        points.append(p)
    }
    static func demo(_ state: PreviewState?, _ example: String?) -> History {
        if state == .empty || state == .loading || state == .failed { return History() }
        var h = History()
        for i in 0...45 {
            let x = Double(i)
            let cpu = 42 + 23*sin(x*0.38) + 11*cos(x*1.6)
            h.add(Reading(x*4, cpu, 62 + 6*sin(x*0.26)+x/5))
        }
        h.points[45] = Reading(180, example == "Peak" ? 100 : example == "Embers" ? 3 : 57, 68)
        h.toast = 0.57
        return h
    }
}

@MainActor final class Monitor: ObservableObject {
    static let shared = Monitor()
    @Published var history = History()
    @Published var failed = false
    @Published var limit = 80
    private var busy = false
    private var ticks: AnyCancellable?
    nonisolated static func parse(_ s: String?) -> Int {
        guard let s, let n = Int(s), (5...100).contains(n), n%5 == 0 else { return 80 }
        return n
    }
    private init() {
        ticks = DM.refreshes.filter { $0 == "ember-load" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in Task { @MainActor [weak self] in await self?.read() } }
    }
    @MainActor func change(_ delta: Int) {
        limit = min(100,max(5,limit+delta))
        let s = String(limit)
        Task { try? await DM.storageSet("limit",s) }
    }
    private var restored = false
    @MainActor func read() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        if !restored {
            restored = true
            limit = Self.parse(try? await DM.storageGet("limit"))
            if let s = try? await DM.storageGet("last"), let p = try? JSONDecoder().decode(Reading.self,from: Data(s.utf8)) {
                history.points = [Reading(p.time,p.cpu,p.memory)]
            }
        }
        do {
            let m = try await DM.systemMetrics()
            let gb = Double(ProcessInfo.processInfo.physicalMemory)/1073741824
            let p = Reading(Date().timeIntervalSince1970,Double(m.cpuPercent),100*Double(m.memoryUsedGB)/gb)
            history.add(p)
            failed = false
            if let data = try? JSONEncoder().encode(p) {
                try? await DM.storageSet("last",String(decoding:data,as:UTF8.self))
            }
        } catch {
            failed = true
            DM.retryRefresh("ember-load")
        }
    }
}

extension Color {
    init(rgb n: Int) {
        self.init(red: Double(n>>16)/255,green: Double((n>>8)&255)/255,blue: Double(n&255)/255)
    }
}
let gold = Color(rgb:0xffb554), mint = Color(rgb:0x66e5dc), sky = Color(rgb:0x14152e)
let paper = Color(rgb:0xffefd2), mist = Color(rgb:0xb9beda), coral = Color(rgb:0xff7161)

struct Pixels {
    var g: GraphicsContext
    let unit: Double
    func box(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ color:Int) {
        g.fill(Path(CGRect(x:Double(x)*unit,y:Double(y)*unit,width:Double(w)*unit,height:Double(h)*unit)),with:.color(Color(rgb:color)))
    }
    // Origin at the middle of the bottom row.
    func fire(_ p:Reading?,_ t:Double) {
        let heat = (p?.cpu ?? 0)/100
        let count = p?.logs ?? 2
        let tick = Int(t*5)
        for i in 0..<count {
            let x = -10+i*2, y = -2*i
            box(x,y-2,-2*x,3,0x532539)
            box(x+1,y-2,-2*x-2,1,0xd56a3c)
            box(x+2,y-1,-2*x-4,1,0x934138)
            let end = i%2 == 0 ? x : -x-3
            box(end,y-2,3,3,0xffad61)
            box(end+1,y-1,1,1,0xab4931)
            box(x+4,y-2,2,1,0xff9550)
        }
        let base = -2*count-1
        for i in -6...5 {
            let glow = sin(t*4+Double(i)*2)
            box(i,base,1,1,glow > 0 ? 0xffbb36 : 0xe63924)
            if glow > 0.1 { box(i,base-1,1,1,0xff5a21) }
        }
        let height = Int(2+heat*Double(20+base))
        if heat > 0.07 {
            for (k,offset) in [-4,4,0].enumerated() {
                let a = t*4.2 + Double(k)*2
                let h = max(2,Int(Double(height)*(k == 2 ? 0.91 : 0.56)+sin(a)*1.2))
                for j in 0..<h {
                    let f = Double(j)/Double(h)
                    let center = offset + Int((sin(a-f*5)*f*2).rounded())
                    let r = Int((1-f)*(k == 2 ? 5 : 3))
                    box(center-r,base-j,2*r+1,1,0xff4326)
                    if r>0 { box(center-r+1,base-j,2*r-1,1,0xff9522) }
                    if r>1 { box(center-r+2,base-j,2*r-3,1,j<3 ? 0xfff396 : 0xffda39) }
                }
            }
        }
        for i in 0..<(2+Int(heat*5)) {
            let rise = (tick+i*7) % max(5,height+3)
            let x = (i*5+3)%17-8 + Int(sin(t*2+Double(i))*2)
            if base-rise >= -22 { box(x,base-rise,1,1,rise%3 == 0 ? 0xff6829 : 0xffce55) }
        }
    }
}

struct Hearth: View {
    let c: TileContext
    @ObservedObject var model = Monitor.shared
    var body: some View {
        let h = c.isPreview ? History.demo(c.previewState,c.previewExample) : model.history
        let p = h.last
        let failed = c.isPreview ? c.previewState == .failed : model.failed
        let hot = !failed && (p?.cpu.rounded() ?? 0) >= Double(model.limit)
        let w = c.size.width, height = c.size.height
        let tiny = height < 29 || w < 31
        let font = tiny ? 10.5 : max(12,min(w*0.39,height*0.30))
        let label = p?.value ?? (failed ? "Off" : "CPU")
        let frame = RoundedRectangle(cornerRadius:min(w,height)*0.21)
        VStack(spacing:0) {
            DMAnimation(c,fps:5) { t in
                Canvas { g,s in
                    let u = min(s.width/24,s.height/24)
                    g.translateBy(x:s.width/2,y:s.height-u)
                    Pixels(g:g,unit:u).fire(p,t)
                }
            }
            Text(label).font(.system(size:font,weight:.heavy,design:.rounded))
                .lineLimit(1).minimumScaleFactor(0.76)
                .foregroundStyle(failed ? mist : hot ? coral : paper)
                .frame(height:font*1.12)
        }
        .padding(.horizontal,tiny ? 1 : 3).padding(.vertical,height < 40 ? 2 : 4)
        .frame(width:w,height:height)
        .background(frame.fill(c.isHovered ? Color(rgb:0x322342) : sky))
        .overlay(frame.strokeBorder(c.isPopupOpen ? mint : hot ? coral : c.isHovered ? gold : failed ? mist : Color.white.opacity(0.13),lineWidth:c.isPopupOpen || hot ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.9 : 1)
        .tileValue("Processor " + label + (failed ? ", unavailable" : hot ? ", high" : ""))
    }
}

struct Landscape: View {
    let c: PopupContext
    let h: History
    var body: some View {
        DMAnimation(c,fps:5) { t in
            Canvas { g,s in
                let u = s.width/116
                let b = Pixels(g:g,unit:u)
                for i in 0..<8 { b.box(0,4*i,116,4,0x191a39+i*0x070306) }
                for i in 0..<36 {
                    b.box((i*37)%114+1,1+(i*i*3+i)%17,1,1,i%4 == 0 ? 0xffd888 : 0x9597cb)
                }
                for y in -4...4 {
                    let r = abs(y)<3 ? 4 : abs(y)==3 ? 3 : 2
                    b.box(17-r,7+y,2*r+1,1,0xffeab2)
                    if y < 3 { b.box(17-r+2,7+y,2*r,1,0x271f45) }
                }
                for x in 0..<116 {
                    let y = 15+abs((x+7)%29-14)/2
                    b.box(x,y,1,33-y,0x393362)
                    let z = 19+abs((x+18)%37-18)/2
                    b.box(x,z,1,34-z,0x27274d)
                }
                for (x,height) in [(3,27),(13,18),(25,23),(33,12),(80,14),(91,21),(99,16),(111,29)] {
                    b.box(x-1,31-height,2,height,0x10162f)
                    for j in 0..<(height-3) {
                        let r = j/5+j%5/2
                        b.box(x-r,31-height+j,r*2+1,1,0x10162f)
                    }
                }
                b.box(0,30,116,10,0x10162f)
                for i in 0..<18 { b.box(i*6+1,31+i*7%6,3,1,0x333054) }
                for j in 0...4 { b.box(31+j*4,32+j,46-j*8,1,0x542637) }
                g.translateBy(x:54*u,y:34*u)
                Pixels(g:g,unit:u).fire(h.last,t)
                g.translateBy(x:-54*u,y:-34*u)
                let bob = Int(sin(t*1.6).rounded())
                let stick = Pixels(g:g,unit:u)
                for i in 0..<19 { stick.box(58+i*2,12+bob+i,2,2,0xe1a272) }
                let y = 10+bob
                let crust = h.toast >= 1 ? 0x622e2a : h.toast >= 0.65 ? 0xc76b38 : h.toast >= 0.3 ? 0xffb455 : 0xffefcd
                stick.box(61,y,6,8,crust)
                stick.box(60,y+1,8,6,crust)
                stick.box(61,y+1,5,2,h.toast >= 1 ? 0x934634 : 0xfff4d8)
                stick.box(61,y+6,6,1,0xc36236)
                stick.box(62,y+4,1,1,0x391927)
                stick.box(65,y+4,1,1,0x391927)
            }
        }.frame(width:348,height:117).clipShape(RoundedRectangle(cornerRadius:9))
    }
}

struct Smoke: View {
    let h: History
    let now: Double
    var body: some View {
        Canvas { g,s in
            for i in 0...2 {
                let y = 4 + Double(i)*(s.height-8)/2
                g.fill(Path(CGRect(x:0,y:y,width:s.width,height:1)),with:.color(mist.opacity(0.2)))
            }
            for memory in [true,false] {
                let color = memory ? mint : gold
                var prev: CGPoint?
                var prior = -Double.infinity
                for p in h.points where now-p.time <= 180 && p.time <= now {
                    let x = 4+(s.width-8)*(1-(now-p.time)/180)
                    let y = 4+(s.height-8)*(1-(memory ? p.memory : p.cpu)/100)
                    if let prev, p.time-prior <= 9 {
                        var path = Path()
                        path.move(to:prev)
                        path.addLine(to:CGPoint(x:x,y:prev.y))
                        path.addLine(to:CGPoint(x:x,y:y))
                        g.stroke(path,with:.color(color.opacity(0.27)),lineWidth:6)
                        g.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:2,dash:memory ? [4,2] : []))
                    }
                    // Stepped puffs above each sample fade into the night.
                    if y > 14 {
                        g.fill(Path(CGRect(x:x-3,y:y-7,width:6,height:5)),with:.color(color.opacity(0.18)))
                        g.fill(Path(CGRect(x:x-1,y:y-11,width:4,height:4)),with:.color(color.opacity(0.10)))
                    }
                    g.fill(Path(CGRect(x:x-2,y:y-2,width:4,height:4)),with:.color(color))
                    prev = CGPoint(x:x,y:y)
                    prior = p.time
                }
            }
        }
    }
}

struct Camp: View {
    let c: PopupContext
    @ObservedObject var model = Monitor.shared
    var body: some View {
        let h = c.isPreview ? History.demo(c.previewState,c.previewExample) : model.history
        let p = h.last
        let failed = c.isPreview ? c.previewState == .failed : model.failed
        let high = (p?.cpu.rounded() ?? 0) >= Double(model.limit)
        VStack(spacing:0) {
            HStack {
                Text("Ember Load").foregroundStyle(paper).fixedSize().font(.system(size:18,weight:.black,design:.monospaced))
                Spacer()
                if failed, let p {
                    Text("Paused · \(Date(timeIntervalSince1970:p.time),style:.relative) ago").lineLimit(1).minimumScaleFactor(0.85)
                } else {
                    Text(failed ? "Unavailable" : p == nil ? "Warming up" : high ? "High load" : "Last 3 minutes")
                        .foregroundStyle(high || failed ? coral : mist)
                }
            }.frame(height:24)
            HStack {
                metric("Processor",p?.value,gold)
                Spacer()
                metric("Memory",p.map { "\(Int($0.memory.rounded()))%" },mint)
            }.frame(height:50)
            if p != nil {
                HStack(spacing:8) {
                    VStack(alignment:.trailing) { Text("100%"); Spacer(); Text("50%"); Spacer(); Text("0%") }
                    Smoke(h:h,now:c.isPreview ? 180 : Date().timeIntervalSince1970)
                }.frame(height:82)
                HStack { Text("3 min ago"); Spacer(); Text(failed ? "Paused" : "Now") }.frame(height:24)
            } else {
                VStack(spacing:7) {
                    Text(failed ? "No readings available" : "Waiting for a reading").foregroundStyle(paper)
                    Text(failed ? "Check system metrics access." : "Smoke trails appear as samples arrive.")
                }.frame(height:106)
            }
            Landscape(c:c,h:h).padding(.top,6)
            HStack {
                Text("Marshmallow").foregroundStyle(paper)
                Text(h.stage).foregroundStyle(gold)
                Spacer()
                Button("New one") { model.history.toast = 0 }.buttonStyle(.bordered)
            }.frame(height:54)
            Divider()
            HStack(spacing:10) {
                Text("Processor alert").foregroundStyle(high && !failed ? coral : paper)
                Spacer()
                control(-5)
                Text("\(model.limit)%").foregroundStyle(paper).font(.system(size:16,weight:.bold,design:.monospaced)).frame(width:49)
                control(5)
            }.frame(height:61)
        }
        .font(.system(size:12,weight:.semibold,design:.monospaced))
        .foregroundStyle(mist).padding(.horizontal,18)
        .frame(width:384,height:456).background(sky)
    }
    func control(_ step:Int) -> some View {
        Button { model.change(step) } label: {
            Text(step<0 ? "−" : "+").font(.title3.bold()).frame(width:32,height:28)
                .background(mist.opacity(0.15),in:RoundedRectangle(cornerRadius:6))
        }.buttonStyle(.plain).accessibilityLabel(step<0 ? "Lower threshold" : "Raise threshold")
        .disabled(step<0 ? model.limit<=5 : model.limit>=100)
    }
    func metric(_ name:String,_ value:String?,_ color:Color) -> some View {
        HStack(spacing:6) {
            Rectangle().fill(color).frame(width:8,height:8)
            Text(name)
            Text(value ?? "—").foregroundStyle(color).font(.system(size:23,weight:.heavy,design:.monospaced))
        }
    }
}
