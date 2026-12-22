import SwiftUI
import DockMagicKit
import Combine
import AVFoundation

struct BreathShapes: DockWidget {
    let id = "breath-shapes"
    let name = "Breath Shapes"
    let symbol = "wind"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewExamples: [String] { ["Box hold","4-7-8 inhale","Slow calm exhale"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 364, height: 484)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { BreathTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Guide(c: c) }
}

enum Pattern: Int, CaseIterable, Codable {
    case box, long, calm
    var title: String { ["Box","4-7-8","Slow Calm"][rawValue] }
    var beats: [Int] { [[4,4,4,4],[4,7,8],[4,0,6]][rawValue] }
    var rhythm: String { beats.filter{$0 > 0}.map(String.init).joined(separator:" · ") }
    func phase(_ seconds: Double) -> Phase {
        let lengths = beats
        var time = max(0, seconds).truncatingRemainder(dividingBy: Double(lengths.reduce(0,+)))
        for (i,n) in lengths.enumerated() {
            if time < Double(n) { return Phase(index:i, time:time, length:Double(n)) }
            time -= Double(n)
        }
        return Phase(index:0,time:0,length:4)
    }
}
struct Phase {
    let index: Int
    let time, length: Double
    var word: String { ["Inhale","Hold","Exhale","Hold"][index] }
    var count: Int { Int(ceil(length-time)) }
    func ease(_ x: Double) -> Double { (1-cos(.pi*min(1,max(0,x))))/2 }
    var fullness: Double { [ease(time/length),1,1-ease(time/length),0][index] }
    var square: Double { index % 2 == 1 ? ease(min(time,length-time)/1.35) : 0 }
}
struct Session: Codable {
    var pattern = Pattern.box
    var minutes = 3
    var tones = false
    var elapsed = 0.0
    var duration: Double { Double(minutes*60) }
    static func restore(_ string: String) -> Self {
        guard let s = try? JSONDecoder().decode(Self.self,from: Data(string.utf8)),
              (1...60).contains(s.minutes), (0..<s.duration).contains(s.elapsed) else { return Self() }
        return s
    }
    var encoded: String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func sample(_ name: String?) -> Self {
        switch name {
        case "Box hold": return Session(elapsed:6)
        case "4-7-8 inhale": return Session(pattern:.long,tones:true,elapsed:3)
        case "Slow calm exhale": return Session(pattern:.calm,elapsed:8)
        default: return Session()
        }
    }
    mutating func advance(_ delta: Double) -> Bool {
        guard delta >= 0 && delta < 3 else { return false }
        elapsed += delta
        if elapsed >= duration { elapsed = 0; return false }
        return true
    }
}
final class Coach: ObservableObject {
    static let shared = Coach()
    @Published var session = Session()
    @Published var running = false
    @Published var done = false
    private var action: AnyCancellable?
    private var loop: Task<Void,Never>?
    private var pending: Task<Void,Never>?
    private var stamp = Date()
    private var player: AVAudioPlayer?
    private var loaded = false
    private var loading = false
    private var queued = false
    init() {
        action = DM.tileActions.filter{$0.widget == "breath-shapes" && $0.action == "toggle"}
            .receive(on: DispatchQueue.main).sink { [weak self] _ in self?.toggle() }
    }
    @MainActor func load() async {
        guard !loading else { return }
        loading = true
        let raw = try? await DM.storageGet("breathing")
        if !loaded { session = .restore(raw ?? "") }
        loaded = true
        if queued { toggle() }
    }
    func save() {
        loaded = true
        let value = session.encoded
        let previous = pending
        pending = Task { await previous?.value; try? await DM.storageSet("breathing",value) }
    }
    func note(_ i: Int) {
        guard session.tones, let url = DMResources.url("note\(i).wav") else { return }
        player = try? AVAudioPlayer(contentsOf:url)
        player?.play()
    }
    func stop() {
        loop?.cancel()
        player?.stop()
        running = false
        session.elapsed = 0
        done = false
        save()
    }
    func toggle() {
        guard loaded else { queued.toggle(); return }
        if running {
            let gap = Date().timeIntervalSince(stamp)
            if gap >= 0 && gap < 3 {
                done = !session.advance(gap)
            }
            running = false
            loop?.cancel()
            player?.stop()
            save()
            return
        }
        done = false
        running = true
        stamp = Date()
        note(session.pattern.phase(session.elapsed).index)
        loop = Task { @MainActor in
            while running && !Task.isCancelled {
                let wait = 1 - session.elapsed.truncatingRemainder(dividingBy:1)
                try? await Task.sleep(nanoseconds: UInt64(wait*1e9))
                if Task.isCancelled { return }
                let now = Date()
                let old = session.pattern.phase(session.elapsed).index
                let active = session.advance(now.timeIntervalSince(stamp))
                stamp = now
                let new = session.pattern.phase(session.elapsed).index
                if !active {
                    running = false
                    done = session.elapsed == 0
                    if done { note(3) }
                } else if old != new { note(new) }
                if !active || old != new || Int(session.elapsed)%5 == 0 { save() }
            }
        }
    }
    func livePhase() -> Phase {
        session.pattern.phase(session.elapsed + min(1,max(0,Date().timeIntervalSince(stamp))))
    }
    func sound() {
        session.tones.toggle()
        if session.tones { note(0) } else { player?.stop() }
        save()
    }
}

private let ink = Color(red:0.15,green:0.26,blue:0.27)
private let cream = Color(red:1,green:0.967,blue:0.913)
private let teal = Color(red:0.16,green:0.43,blue:0.41)
private let mint = Color(red:0.48,green:0.83,blue:0.74)
private let peach = Color(red:1,green:0.69,blue:0.55)
private let lilac = Color(red:0.75,green:0.68,blue:0.94)
extension Pattern { var tint: Color { [mint,lilac,peach][rawValue] } }

private struct Pebble: View {
    let pattern: Pattern
    let phase: Phase?
    let size: CGFloat
    var body: some View {
        let d = size * (0.60 + 0.4*(phase?.fullness ?? 0.65))
        // Four tangent arcs keep even the fullest hold gently curved.
        let bend = 0.55228475 + 0.35 * (phase?.square ?? 0)
        let margin = d * 0.08
        Canvas { ctx, _ in
            ctx.translateBy(x: margin, y: margin)
            let half = d / 2
            let k = half * bend
            var outline = Path()
            outline.move(to: CGPoint(x: half, y: 0))
            outline.addCurve(to: CGPoint(x: d, y: half),
                control1: CGPoint(x: half+k, y: 0), control2: CGPoint(x: d, y: half-k))
            outline.addCurve(to: CGPoint(x: half, y: d),
                control1: CGPoint(x: d, y: half+k), control2: CGPoint(x: half+k, y: d))
            outline.addCurve(to: CGPoint(x: 0, y: half),
                control1: CGPoint(x: half-k, y: d), control2: CGPoint(x: 0, y: half+k))
            outline.addCurve(to: CGPoint(x: half, y: 0),
                control1: CGPoint(x: 0, y: half-k), control2: CGPoint(x: half-k, y: 0))
            outline.closeSubpath()

            // Fade out along nested silhouettes, entirely inside the canvas.
            var shade = ctx
            shade.translateBy(x: 0, y: 0.022*d)
            for layer in 1...8 {
                shade.stroke(outline, with: .color(ink.opacity(0.027)),
                             lineWidth: d * 0.012 * CGFloat(layer))
            }
            ctx.fill(outline, with: .color(cream))
            ctx.fill(outline, with: .radialGradient(
                Gradient(colors: [pattern.tint.opacity(0.42), pattern.tint, ink.opacity(0.64)]),
                center: CGPoint(x: d*0.34, y: d*0.2), startRadius: 0, endRadius: d*0.94))
            ctx.clip(to: outline)
            ctx.stroke(outline, with: .linearGradient(
                Gradient(colors: [.white.opacity(0.42), .white.opacity(0.04)]),
                startPoint: .zero, endPoint: CGPoint(x: d*0.6, y: d)), lineWidth: d*0.028)
            for x in [0.29,0.71] {
                ctx.fill(Path(ellipseIn:CGRect(x:(x-0.085)*d,y:0.54*d,width:d*0.17,height:d*0.085)),with:.color(Color(red:1,green:0.57,blue:0.51).opacity(0.8)))
            }
            for x in [0.345,0.655,0.5] {
                let y = x == 0.5 ? 0.57 : 0.47
                var p = Path()
                p.move(to:CGPoint(x:(x-0.052)*d,y:y*d))
                p.addQuadCurve(to:CGPoint(x:(x+0.052)*d,y:y*d),control:CGPoint(x:x*d,y:(y+0.078)*d))
                ctx.stroke(p,with:.color(ink),style:StrokeStyle(lineWidth:max(1,d*0.026),lineCap:.round))
            }
        }
        .frame(width: d + 2*margin, height: d + 2*margin)
        .frame(width: size, height: size)
    }
}

private struct BreathTile: View {
    let c: TileContext
    @ObservedObject var model = Coach.shared
    var body: some View {
        let s = c.isPreview ? Session.sample(c.previewExample) : model.session
        let active = c.isPreview ? s.elapsed > 0 : model.running
        let phase = s.pattern.phase(s.elapsed)
        let w = c.size.width, h = c.size.height
        let glyph = c.tier == .glyph
        let b = max(20,min(w*0.39,h*0.62))
        let d = glyph ? min(w,h)*0.74 : min(w*0.46,h*0.77,w*0.86-6-b)
        HStack(spacing:0) {
            if active && !c.isPreview {
                DMAnimation(c,fps:20) { _ in
                    Pebble(pattern:s.pattern,phase:model.livePhase(),size:d)
                }
            } else {
                Pebble(pattern:s.pattern,phase:s.elapsed > 0 ? phase : nil,size:d)
            }
            if !glyph {
                Spacer(minLength:0)
                ZStack {
                    Circle().fill(teal.gradient)
                    if active {
                        Text("\(phase.count)").font(.system(size:b*0.64,weight:.bold,design:.rounded))
                    } else {
                        Image(systemName:"play.fill").font(.system(size:b*0.47)).offset(x:b*0.035)
                    }
                }.foregroundStyle(cream).frame(width:b,height:b)
                    .tileAction("toggle",label:active ? "Pause" : s.elapsed > 0 ? "Resume" : "Start")
            }
        }
        .padding(.horizontal,glyph ? 0 : w*0.07)
        .frame(width:w-4,height:h-4)
        .background(c.isPopupOpen ? Color(red:0.78,green:0.94,blue:0.88) : c.isHovered ? .white : cream,in:RoundedRectangle(cornerRadius:h*0.34))
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .frame(width:w,height:h)
        .tileValue(active ? "\(phase.word), \(phase.count)" : s.pattern.title)
        .task { if !c.isPreview { await model.load() } }
    }
}

private struct Guide: View {
    let c: PopupContext
    @ObservedObject var model = Coach.shared
    func bead(_ color: Color,_ d: CGFloat) -> some View {
        Circle().fill(color.gradient).frame(width:d,height:d)
            .shadow(color:ink.opacity(0.13),radius:2,y:2)
    }
    func adjust(_ n: Int, _ s: Session) -> some View {
        Button {
            model.session.minutes += n
            model.done = false
            model.save()
        } label: {
            Image(systemName:n < 0 ? "minus" : "plus").frame(width:34,height:32)
                .background(.white.opacity(0.85),in:Capsule())
        }.accessibilityLabel(n < 0 ? "One minute less" : "One minute more")
            .disabled(!(1...60).contains(s.minutes+n))
    }
    var body: some View {
        let s = c.isPreview ? Session.sample(c.previewExample) : model.session
        let active = c.isPreview ? s.elapsed > 0 : model.running
        let started = active || s.elapsed > 0
        let phase = s.pattern.phase(s.elapsed)
        let left = Int(ceil(s.duration-s.elapsed))
        VStack(spacing:0) {
            HStack {
                Text("Breath Shapes").font(.system(size:21,weight:.bold,design:.rounded))
                Spacer()
                Button { model.sound() } label: {
                    Label(s.tones ? "Tones on" : "Tones off",systemImage:s.tones ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.system(size:13,weight:.semibold,design:.rounded))
                        .padding(.horizontal,12).frame(height:32)
                        .background(s.tones ? mint.opacity(0.48) : .white.opacity(0.76),in:Capsule())
                }
            }
            ZStack {
                bead(peach,15).offset(x:-106,y:-29)
                bead(lilac,20).offset(x:106,y:31)
                bead(mint,9).offset(x:-91,y:42)
                ForEach([-1,1],id:\.self) { i in
                    Image(systemName:"sparkle").font(.system(size:i == 1 ? 23 : 16))
                        .foregroundStyle(Color(red:0.94,green:0.67,blue:0.31))
                        .offset(x:CGFloat(i)*90,y:i == 1 ? -48 : 13)
                }
                if active && !c.isPreview {
                    DMAnimation(c,fps:20) { _ in
                        Pebble(pattern:s.pattern,phase:model.livePhase(),size:142)
                    }
                } else {
                    Pebble(pattern:s.pattern,phase:started ? phase : nil,size:142)
                }
            }.frame(height:186)
            Text(active ? "\(phase.word)  \(phase.count)" : started ? "Paused" : model.done && !c.isPreview ? "Session complete" : "Ready to breathe?")
                .font(.system(size:25,weight:.bold,design:.rounded)).monospacedDigit()
                .frame(height:36)
            Spacer()
            HStack(spacing:9) {
                ForEach(Pattern.allCases,id:\.rawValue) { p in
                    let selected = p == s.pattern
                    Button {
                        guard !started else { return }
                        model.session.pattern = p
                        model.done = false
                        model.save()
                    } label: {
                        VStack(spacing:5) {
                            HStack(spacing:4) {
                                if selected { Image(systemName:"checkmark.circle.fill").font(.system(size:13)) }
                                Text(p.title)
                            }.font(.system(size:14,weight:.bold,design:.rounded))
                            Text(p.rhythm).font(.system(size:13,weight:.medium,design:.rounded))
                        }.frame(maxWidth:.infinity).frame(height:62)
                            .background(p.tint.opacity(selected ? 0.68 : 0.22),in:RoundedRectangle(cornerRadius:18))
                            .overlay(RoundedRectangle(cornerRadius:18).strokeBorder(selected ? ink.opacity(0.55) : .white.opacity(0.7),lineWidth:1.5))
                    }.allowsHitTesting(!started).accessibilityHidden(started)
                }
            }
            HStack {
                Text(started ? s.pattern.title : "Duration")
                Spacer()
                if started {
                    Text(String(format:"%d:%02d left",left/60,left%60)).monospacedDigit()
                } else {
                    adjust(-1,s)
                    Text(s.minutes == 1 ? "1 minute" : "\(s.minutes) minutes").frame(width:98)
                    adjust(1,s)
                }
            }.frame(height:68)
            HStack {
                if started {
                    Button { model.stop() } label: { Text("End").frame(width:76,height:48).background(.white.opacity(0.78),in:Capsule()) }
                }
                Button { model.toggle() } label: {
                    Label(active ? "Pause" : started ? "Resume" : "Start breathing",systemImage:active ? "pause.fill" : "play.fill")
                        .frame(maxWidth:.infinity).frame(height:48)
                        .foregroundStyle(cream).background(teal.gradient,in:Capsule())
                        .shadow(color:teal.opacity(0.25),radius:4,y:3)
                }.keyboardShortcut(.defaultAction)
            }
        }.buttonStyle(.plain).font(.system(size:16,weight:.semibold,design:.rounded))
            .foregroundStyle(ink).padding(20).frame(width:c.size.width,height:c.size.height)
            .background(LinearGradient(colors:[cream,Color(red:0.99,green:0.92,blue:0.86)],startPoint:.top,endPoint:.bottom))
            .task { if !c.isPreview { await model.load() } }
    }
}
