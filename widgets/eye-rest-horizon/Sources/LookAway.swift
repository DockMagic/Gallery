import SwiftUI
import DockMagicKit

struct Cycle: Codable, Equatable {
    var due: Date
    var pause: Date?
    var finish: Date?
    var last: Date?
    var count = 0
    init(_ now: Date) { due = now.addingTimeInterval(1200) }
    func today(_ now: Date) -> Int {
        guard let last, Calendar.current.isDate(last, inSameDayAs: now) else { return 0 }
        return count
    }
    mutating func advance(_ now: Date) {
        if let finish, finish <= now {
            count = today(finish) + 1
            last = finish
            self.finish = nil
        }
        if let pause, pause <= now { self.pause = nil }
        let late = now.timeIntervalSince(due)
        if late >= 60 {
            due.addTimeInterval(floor((late - 60)/1200 + 1)*1200)
        }
    }
    mutating func rest(_ now: Date) {
        self.pause = nil
        finish = now.addingTimeInterval(20)
        due = now.addingTimeInterval(1200)
    }
    mutating func snooze(_ now: Date) {
        pause = now.addingTimeInterval(3600)
        due = now.addingTimeInterval(3600)
    }
    func minutes(_ now: Date) -> Int { max(0,Int(ceil(due.timeIntervalSince(now)/60))) }
    var encoded: String? { try? String(decoding: JSONEncoder().encode(self), as: UTF8.self) }
    static func decode(_ text: String) -> Cycle? {
        guard let s = try? JSONDecoder().decode(Self.self,from: Data(text.utf8)), (0...1000000).contains(s.count), abs(s.due.timeIntervalSince1970) < 1e11 else { return nil }
        return s
    }
}

@MainActor final class Keeper: ObservableObject {
    static let shared = Keeper()
    @Published var state = Cycle(.now)
    @Published var ready = false
    @Published var warning = false
    private var loading = false
    private var saving = false
    private var pending = false
    func load() async {
        guard !loading else { return }
        loading = true
        if let raw = try? await DM.storageGet("look-away"), let saved = Cycle.decode(raw) { state = saved }
        state.advance(.now)
        ready = true
        save()
    }
    func tick(_ now:Date, open:Bool) {
        guard ready else { return }
        var next = state
        next.advance(now)
        if open && next.due <= now { next.rest(now) }
        set(next)
    }
    func set(_ next:Cycle) {
        guard ready, next != state else { return }
        state = next
        save()
    }
    private var scheduled: Date?
    func save() {
        pending = true
        guard !saving else { return }
        saving = true
        Task {
            while pending {
                pending = false
                let snapshot = state
                if let raw = snapshot.encoded { try? await DM.storageSet("look-away",raw) }
                if scheduled == snapshot.due { continue }
                do {
                    for i in 0..<4 {
                        let date = snapshot.due.addingTimeInterval(Double(i)*1200)
                        let id = "look-away-\(i)"
                        if date > Date.now {
                            try await DM.scheduleNotification(id:id,title:"Look Away",body:"Look up at something far away for 20 seconds. Open Look Away to time your rest.",at:date)
                        } else { try? await DM.cancelNotification(id:id) }
                    }
                    scheduled = snapshot.due
                    warning = false
                } catch { warning = true }
            }
            saving = false
        }
    }
}

struct LookAway: DockWidget {
    let id = "look-away"
    let name = "Look Away"
    let symbol = "eye"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Rest","Paused","Sleepy"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:380,height:352)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { Face(c:c) }
    func popup(_ c:PopupContext) -> some View { Vista(c:c) }
}

func example(_ mode:String?,_ now:Date,_ fresh:Bool) -> Cycle {
    var s = Cycle(now)
    if fresh { return s }
    s.count = 3
    s.last = now
    s.due = now.addingTimeInterval(mode == "Sleepy" ? 50 : 518)
    if mode == "Rest" { s.rest(now) }
    if mode == "Paused" { s.snooze(now) }
    return s
}

let ink = Color(red:0.035,green:0.22,blue:0.25)
let foam = Color(red:0.85,green:1,blue:0.94)

struct Eye: View {
    let lift:Double
    var body:some View {
        Canvas { g,size in
            let w = size.width, h = size.height
            let mid = h*0.65
            var lid = Path()
            lid.move(to:CGPoint(x:0,y:mid))
            lid.addQuadCurve(to:CGPoint(x:w,y:mid),control:CGPoint(x:w/2,y:mid+h*(0.55-1.8*lift)))
            var outline = lid
            outline.addQuadCurve(to:CGPoint(x:0,y:mid),control:CGPoint(x:w/2,y:mid+h*0.55))
            g.fill(outline,with:.color(foam))
            g.drawLayer { layer in
                layer.clip(to:outline)
                let d = h*0.76
                layer.fill(Path(ellipseIn:CGRect(x:w/2-d/2,y:h*0.16,width:d,height:d)),with:.color(.teal))
                layer.fill(Path(ellipseIn:CGRect(x:w/2-d*0.33,y:h*0.29,width:d*0.66,height:d*0.66)),with:.color(ink))
                layer.fill(Path(ellipseIn:CGRect(x:w/2-d*0.24,y:h*0.32,width:d*0.23,height:d*0.23)),with:.color(.white))
            }
            g.stroke(lid,with:.color(foam),style:StrokeStyle(lineWidth:max(1.4,h*0.09),lineCap:.round))
        }
    }
}

struct Face:View {
    let c:TileContext
    @ObservedObject var model = Keeper.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:model.state.finish == nil ? 10 : 1)) { t in
            let now = t.date
            let s = c.isPreview ? example(c.previewExample,now,c.previewState == .empty || c.previewState == .loading) : model.state
            face(s,now)
                .onChange(of:now,initial:true) { _,date in if !c.isPreview { model.tick(date,open:false) } }
        }.task { if !c.isPreview { await model.load() } }
    }
    func face(_ s:Cycle,_ now:Date) -> some View {
        let w = c.size.width, h = c.size.height
        let paused = s.pause != nil
        let rest = s.finish != nil
        let minLeft = s.minutes(now)
        let value = rest ? "\(max(1,Int(ceil(s.finish!.timeIntervalSince(now)))))" : minLeft == 0 ? "Rest" : "\(minLeft)"
        let unit = paused ? "Paused" : rest ? "sec" : minLeft == 0 ? "" : "min"
        let tall = w < h*1.55 && h >= 38
        let tiny = h < 34
        let narrow = w < 43
        let large = h >= 55 && !tall
        let font = narrow ? 11 : large ? h*0.47 : tall ? h*0.35 : h*0.49
        let width = tall ? min(w*0.62,h*0.71) : w*(narrow ? 0.27 : 0.37)
        let eye = DMAnimation(c,fps:8) { time in
            let phase = time.truncatingRemainder(dividingBy:9)
            let blink = max(0,1-abs(phase-7)/0.65)
            Eye(lift:paused || rest ? 0 : (0.26+0.74*Double(min(20,minLeft))/20)*(1-blink))
        }.frame(width:width,height:min(width*0.69,h*0.43))
        let number = Text(value).font(.system(size:max(11,font),weight:.bold,design:.rounded)).monospacedDigit().minimumScaleFactor(0.72)
        let label = Text(unit).font(.system(size:max(10,h*0.19),weight:.semibold,design:.rounded))
        return ZStack {
            RoundedRectangle(cornerRadius:h*0.26).fill(LinearGradient(colors:[Color(red:0.12,green:0.52,blue:0.53),ink],startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius:h*0.26).strokeBorder(foam.opacity(c.isPopupOpen ? 1 : 0.32),lineWidth:c.isPopupOpen ? 2 : 1))
            if tall {
                VStack(spacing:0) {
                    eye
                    HStack(alignment:.firstTextBaseline,spacing:2) { number; if paused { Image(systemName:"pause.fill").font(.system(size:11)) } else if !unit.isEmpty { label } }
                }.padding(.horizontal,3)
            } else {
                HStack(spacing:w*0.05) {
                    if paused && tiny { Image(systemName:"pause.fill").font(.system(size:10)) } else if minLeft > 0 || !tiny { eye }
                    VStack(spacing:-2) {
                        number
                        if !tiny && !unit.isEmpty { label }
                    }
                }.padding(.horizontal,narrow ? 1 : 3)
            }
        }.foregroundStyle(foam).padding(2)
        .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.08 : 0)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue("\(value) \(unit)")
    }
}

struct Hills:View {
    let seconds: Double

    // Extra width keeps the edges covered throughout each drift.
    static let ridges: [Path] = (0..<5).map { i in
        let k = CGFloat(i)
        var p = Path()
        var trees = Path()
        p.move(to:CGPoint(x:-24,y:352))
        for x in -24...404 {
            let a = CGFloat(x)
            let base: CGFloat = 181 + k*19 + 15*sin(a/64 + k*2.4)
            let y: CGFloat = base + 6*cos(a/27-k) + 1.2*sin(a/6+k)
            p.addLine(to:CGPoint(x:a,y:y))
            if i >= 2 && (x+i)%4 == 0 {
                let height = (2+k*k*0.8)*(0.7+0.35*cos(a*73))
                for j in 0..<3 {
                    let top = y-height+CGFloat(j)*height*0.24
                    let radius = height*(0.12+CGFloat(j)*0.05)
                    trees.addLines([CGPoint(x:a-radius,y:top+height*0.5),CGPoint(x:a,y:top),CGPoint(x:a+radius,y:top+height*0.5),CGPoint(x:a,y:y+1)])
                }
            }
        }
        p.addLine(to:CGPoint(x:404,y:352))
        p.closeSubpath()
        p.addPath(trees)
        return p
    }

    var body:some View {
        Canvas { g,size in
            let sky = Color(red:0.66,green:0.87,blue:0.89)
            g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[sky,foam,sky]),startPoint:.zero,endPoint:CGPoint(x:0,y:230)))
            let sun = CGPoint(x:293 + 4*sin(seconds*0.06),y:166 + 2*sin(seconds*0.08))
            g.fill(Path(ellipseIn:CGRect(x:sun.x-60,y:sun.y-60,width:120,height:120)),with:.radialGradient(Gradient(colors:[.yellow.opacity(0.38),.clear]),center:sun,startRadius:12,endRadius:60))
            g.fill(Path(ellipseIn:CGRect(x:sun.x-19,y:sun.y-19,width:38,height:38)),with:.color(Color(red:1,green:0.97,blue:0.79)))
            for i in 0..<5 {
                let k = CGFloat(i)
                var layer = g
                layer.translateBy(x:(5+3*k)*sin(CGFloat(seconds)*(0.075+0.017*k)),y:0)
                let ridge = Color(red:0.43-k*0.1,green:0.72-k*0.125,blue:0.73-k*0.12)
                layer.fill(Self.ridges[i],with:.linearGradient(Gradient(colors:[ridge,i==4 ? ink : foam]),startPoint:CGPoint(x:0,y:165+k*19),endPoint:CGPoint(x:0,y:225+k*19)))
            }
            g.fill(Path(CGRect(x:0,y:250,width:380,height:102)),with:.linearGradient(Gradient(colors:[.clear,ink,ink]),startPoint:CGPoint(x:0,y:250),endPoint:CGPoint(x:0,y:302)))
        }
    }
}

struct Vista:View {
    let c:PopupContext
    @ObservedObject var model = Keeper.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:1)) { t in
            let now = t.date
            let s = c.isPreview ? example(c.previewExample,now,c.previewState == .empty || c.previewState == .loading) : model.state
            content(s,now)
                .onChange(of:now,initial:true) { _,date in if !c.isPreview { model.tick(date,open:true) } }
        }.task { if !c.isPreview { await model.load() } }
    }
    func content(_ s:Cycle,_ now:Date) -> some View {
        let remaining = max(0,Int(ceil((s.finish ?? s.due).timeIntervalSince(now))))
        let resting = s.finish != nil
        let paused = s.pause != nil
        let count = s.today(now)
        let digits = String(format:"%02d:%02d",remaining/60,remaining%60)
        return VStack(spacing:0) {
            HStack {
                Label("Look Away",systemImage:"eye").font(.system(size:17,weight:.bold,design:.rounded))
                Spacer()
                Text("\(count) \(count == 1 ? "rest" : "rests") today").font(.system(size:13,weight:.medium))
            }
            Spacer().frame(height:16)
            Text(resting ? "Look up and focus on something far away" : paused ? "Reminders resume in" : "Next eye rest in")
                .font(.system(size:15,weight:.medium))
            Text(digits).font(.system(size:52,weight:.semibold,design:.rounded)).monospacedDigit()
            if model.warning && !c.isPreview { Text("Notifications unavailable").font(.system(size:12)).offset(y:-4) }
            Spacer()
            HStack(spacing:14) {
                if resting {
                    Button("Cancel rest") {
                        var next = model.state
                        next.finish = nil
                        model.set(next)
                    }.frame(width:150,height:40).background(foam,in:Capsule())
                } else {
                    Button {
                        var next = model.state
                        next.rest(.now)
                        model.set(next)
                    } label: {
                        Label("Rest for 20 seconds",systemImage:"leaf.fill").frame(width:187,height:40).background(foam,in:Capsule())
                    }
                    Button {
                        if paused { model.set(Cycle.resuming(model.state,.now)) }
                        else {
                            var next = model.state
                            next.snooze(.now)
                            model.set(next)
                        }
                    } label: {
                        Text(paused ? "Resume" : "Pause for 1 hour").frame(width:130,height:40)
                            .overlay(Capsule(style:.circular).strokeBorder(foam.opacity(0.65),lineWidth:1)).foregroundStyle(foam)
                    }
                }
            }.font(.system(size:14,weight:.semibold)).buttonStyle(.plain).disabled(!model.ready && !c.isPreview)
        }.padding(20).foregroundStyle(ink).background {
            DMAnimation(c,fps:10) { seconds in
                Hills(seconds:seconds)
            }
            .clipped()
        }
    }
}

extension Cycle {
    static func resuming(_ state:Self,_ now:Date) -> Self {
        var next = state
        next.pause = nil
        next.due = now.addingTimeInterval(1200)
        return next
    }
}
