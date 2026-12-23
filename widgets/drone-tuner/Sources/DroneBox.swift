import DockMagicKit
import SwiftUI

struct DroneBox: DockWidget {
    let id = "drone-box"
    let name = "Drone Box"
    let symbol = "speaker.wave.2.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Root only"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:390,height:388)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { BoxTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}

private let ivory = Color(red:1,green:0.91,blue:0.71)
private let gold = Color(red:0.85,green:0.63,blue:0.35)
private let ink = Color(red:0.105,green:0.065,blue:0.056)
private let rust = Color(red:0.66,green:0.23,blue:0.09)
private struct Display {
    var p: Pitch
    var on: Bool
    var face: Face
    init(_ amp:Amp,_ preview:Bool,_ state:PreviewState?,_ example:String?) {
        p = amp.pitch; on = amp.playing; face = amp.face
        if preview {
            p = Pitch(note:2,octave:3,a:442,fifth:true)
            on = true; face = .ready
            if state == .empty || state == .loading || state == .failed || example != nil {
                p = example == nil ? Pitch() : Pitch(note:10,octave:2)
                on = false
                if state == .loading { face = .loading }
                if state == .failed { face = .failed }
            }
        }
    }
    var locked: Bool { face == .loading || face == .failed }
    var status: String {
        switch face {
        case .loading: return "Loading"
        case .failed: return "Retry"
        case .audioError: return "No audio"
        default: return on ? "Playing" : "Silent"
        }
    }
}

private struct Cabinet: View {
    var radius: CGFloat
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:radius)
        shape.fill(LinearGradient(colors:[Color(red:0.57,green:0.29,blue:0.14),Color(red:0.31,green:0.125,blue:0.07),Color(red:0.19,green:0.075,blue:0.045)],startPoint:.top,endPoint:.bottom))
            .overlay(shape.strokeBorder(.black.opacity(0.7),lineWidth:1))
            .overlay(shape.inset(by:1).strokeBorder(ivory.opacity(0.35),lineWidth:0.8))
    }
}
private struct Weave: View {
    var step: CGFloat
    var body: some View {
        Canvas { ctx,size in
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.color(ink))
            for parity in 0...1 {
                var warp = Path(), weft = Path()
                for j in -1...Int(size.height/step)+1 {
                    for i in -1...Int(size.width/step)+1 where (i+j)&1 == parity {
                        let x = CGFloat(i)*step, y = CGFloat(j)*step
                        warp.addRoundedRect(in:CGRect(x:x,y:y,width:step*0.48,height:step*1.77),cornerSize:CGSize(width:1,height:1))
                        weft.addRect(CGRect(x:x+step*0.54,y:y+step*0.24,width:step*0.4,height:step*0.49))
                    }
                }
                ctx.fill(warp,with:.color(parity == 0 ? gold : gold.opacity(0.48)))
                ctx.fill(weft,with:.color(parity == 0 ? ivory.opacity(0.74) : gold.opacity(0.6)))
            }
        }.overlay(LinearGradient(colors:[.black.opacity(0.52),.clear,.black.opacity(0.3)],startPoint:.top,endPoint:.bottom))
    }
}
private struct Ripple: View {
    let time: Double
    var body: some View {
        Canvas { ctx,s in
            let center = CGPoint(x:s.width/2,y:s.height/2)
            let r = hypot(s.width,s.height)/2
            for i in 0..<3 {
                let t = (time/6 + Double(i)/3).truncatingRemainder(dividingBy:1)
                let a = r*t
                ctx.stroke(Path(ellipseIn:CGRect(x:center.x-a,y:center.y-a,width:2*a,height:2*a)),with:.color(ivory.opacity(0.62*sin(t * .pi))),lineWidth:max(1.6,r*0.027))
            }
        }.background(RadialGradient(colors:[.orange.opacity(0.72),.orange.opacity(0.18),.clear],center:.center,startRadius:0,endRadius:150))
        .blendMode(.screen)
    }
}
private struct Dial: View {
    let a: Double
    var body: some View {
        GeometryReader { g in
            let d = g.size.width
            ZStack {
                Circle().fill(ink).shadow(radius:1,y:1)
                Circle().fill(LinearGradient(colors:[.white,ivory,gold],startPoint:.topLeading,endPoint:.bottomTrailing)).padding(d*0.07)
                Circle().stroke(ink.opacity(0.25),lineWidth:d*0.035).padding(d*0.16)
                Capsule().fill(ink).frame(width:max(1,d*0.074),height:d*0.33).offset(y:-d*0.27)
                    .rotationEffect(.degrees(-135+(a-415)*270/31))
            }
        }.aspectRatio(1,contentMode:.fit)
    }
}
private struct Lamp: View {
    var on: Bool
    var body: some View {
        Circle().fill(on ? Color.orange : Color(red:0.36,green:0.1,blue:0.06))
            .overlay(Circle().strokeBorder(gold,lineWidth:1))
            .overlay(Circle().fill(.white.opacity(on ? 0.95 : 0.4)).scaleEffect(0.32).offset(x:-1,y:-1))
            .shadow(color:on ? .orange : .clear,radius:5)
    }
}
private struct BoxTile: View {
    let c: TileContext
    @ObservedObject var amp = Amp.shared
    var body: some View {
        let d = Display(amp,c.isPreview,c.previewState,c.previewExample)
        let w = c.size.width, h = c.size.height
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let side = w < h*1.55
        let rim = max(2,h*0.063)
        let bar = h*(tiny ? 0.31 : 0.32)
        VStack(spacing:1) {
            HStack(spacing:2) {
                Lamp(on:d.on).frame(width:bar*0.47)
                if full || (!tiny && w>69) {
                    Text(full && !side ? "Drone Box" : "Drone").font(.system(size:max(10,bar*0.53),weight:.bold,design:.serif)).italic()
                }
                if !full && (tiny || w <= 69) {
                    Image(systemName:d.on ? "waveform" : "speaker.slash.fill").font(.system(size:max(8,bar*0.66)))
                }
                Spacer(minLength:0)
                Dial(a:d.p.a).frame(width:bar*0.86,height:bar*0.86)
            }.padding(.horizontal,3).frame(height:bar).background(ink)
            Group {
                if d.locked {
                    Text(d.status).font(.system(size:10,weight:.bold))
                } else if full && !side {
                    HStack(spacing:5) {
                        note(d,h*0.35)
                        Text(d.status).font(.system(size:max(10,h*0.155),weight:.bold))
                    }
                } else {
                    VStack(spacing:0) {
                        note(d,full ? h*0.30 : max(11,h*0.40))
                        if full { Text(d.status).font(.system(size:max(10,h*0.155),weight:.bold)) }
                    }
                }
            }.padding(.horizontal,3).background(ink,in:RoundedRectangle(cornerRadius:3))
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background {
                Weave(step:max(2,h*0.052))
                if d.on { DMAnimation(c,fps:8) { t in Ripple(time:t) } }
            }.clipped()
        }.foregroundStyle(ivory).lineLimit(1)
        .clipShape(RoundedRectangle(cornerRadius:rim))
        .overlay(RoundedRectangle(cornerRadius:rim).strokeBorder(gold.opacity(0.8),lineWidth:0.7))
        .padding(rim).frame(width:w,height:h).background(Cabinet(radius:rim*2))
        .overlay(RoundedRectangle(cornerRadius:rim*2).strokeBorder(c.isPopupOpen ? .orange : c.isHovered ? ivory : .clear,lineWidth:1.6))
        .scaleEffect(c.isPressed ? 0.93 : 1)
        .tileValue(d.locked ? d.status : d.p.label + ", " + d.status)
    }
    func note(_ d:Display,_ size:CGFloat) -> some View {
        Text(d.p.label)
            .font(.system(size:size,weight:.heavy,design:.rounded)).minimumScaleFactor(0.81)
    }
}

private struct AmpKey: ButtonStyle {
    var selected: Bool
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:14,weight:.bold,design:.rounded))
            .foregroundStyle(selected ? ink : ivory)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(LinearGradient(colors:selected ? [ivory,gold] : [Color.white.opacity(0.16),.clear],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(gold.opacity(0.55)))
            .contentShape(Rectangle()).brightness(configuration.isPressed ? -0.17 : 0)
    }
}

private struct Panel: View {
    let c: PopupContext
    @State private var tuning: Double?
    @ObservedObject var amp = Amp.shared
    var body: some View {
        let d = Display(amp,c.isPreview,c.previewState,c.previewExample)
        VStack(spacing:6) {
            HStack(spacing:10) {
                Text("Drone Box").font(.system(size:25,weight:.bold,design:.serif)).italic()
                Spacer()
                Lamp(on:d.on).frame(width:13,height:13)
                Text(d.status).font(.headline)
            }.padding(.horizontal,15).frame(height:42).background(ink)
            HStack(spacing:12) {
                if !d.locked { Text(d.p.label).font(.system(size:47,weight:.heavy,design:.rounded)) }
                VStack(alignment:.leading,spacing:4) {
                    if d.locked {
                        Text(d.face == .failed ? "Can’t read settings" : "Reading settings")
                    } else {
                        Text(String(format:"Root   %.2f Hz",d.p.hz))
                        if d.p.fifth { Text(String(format:"Fifth   %.2f Hz",d.p.upper)) }
                    }
                }.font(.system(size:14,weight:.semibold,design:.rounded)).monospacedDigit()
            }.padding(.horizontal,15).padding(.vertical,3).background(ink,in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(gold,lineWidth:1.3))
                .frame(maxWidth:.infinity).frame(height:90)
                .background {
                    Weave(step:4)
                    if d.on { DMAnimation(c,fps:10) { t in Ripple(time:t) } }
                }.clipped()
            VStack(spacing:9) {
                ForEach(0..<2,id:\.self) { row in
                    HStack(spacing:5) {
                        ForEach(0..<6,id:\.self) { col in
                            let n = row*6+col
                            Button(Pitch.names[n]) { amp.change { $0.note = n } }
                                .buttonStyle(AmpKey(selected:d.p.note == n))
                        }
                    }.frame(height:32)
                }
                HStack(spacing:9) {
                    VStack(spacing:4) {
                        Text("Octave")
                        stepper(String(d.p.octave),"octave") { delta in amp.change { $0.octave += delta } }
                    }
                    Dial(a:tuning ?? d.p.a).frame(width:52,height:52)
                        .contentShape(Circle())
                        .gesture(DragGesture(minimumDistance:1)
                            .onChanged { tuning = d.p.drag($0.translation.width - $0.translation.height) }
                            .onEnded { value in
                                let a = d.p.drag(value.translation.width - value.translation.height)
                                tuning = nil
                                amp.change { $0.a = a }
                            })
                        .help("Drag right or up to raise A4, left or down to lower it")
                    VStack(spacing:4) {
                        Text("A4 reference")
                        stepper(String(format:"%.1f Hz",tuning ?? d.p.a),"reference") { delta in
                            amp.change { $0.a = (($0.a*10).rounded()+Double(delta))/10 }
                        }
                    }.frame(width:156)
                }.font(.system(size:12,weight:.semibold))
                HStack {
                    Button("Root only") { amp.change { $0.fifth = false } }.buttonStyle(AmpKey(selected:!d.p.fifth))
                    Button("Root + fifth") { amp.change { $0.fifth = true } }.buttonStyle(AmpKey(selected:d.p.fifth))
                }.frame(height:30)
            }.disabled(d.locked).opacity(d.locked ? 0.45 : 1)
            .padding(.horizontal,12).padding(.top,3)
            HStack {
                if d.face == .failed {
                    Button("Use defaults") { amp.pitch = Pitch(); amp.face = .ready }
                    Button("Retry") { amp.load() }
                } else {
                    if d.face == .saveError { Button("Retry saving") { amp.save() } }
                    Button {
                        if d.on { amp.stop() } else { amp.start() }
                    } label: {
                        Label(d.on ? "Stop" : "Play",systemImage:d.on ? "stop.fill" : "play.fill")
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background(rust,in:RoundedRectangle(cornerRadius:6))
                    }.keyboardShortcut(.space,modifiers:[]).disabled(d.locked)
                }
            }.buttonStyle(AmpKey(selected:false)).frame(height:37).padding(.horizontal,12).padding(.top,3)
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        .foregroundStyle(ivory).background(ink).clipShape(RoundedRectangle(cornerRadius:9))
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(gold))
        .padding(10).background(Cabinet(radius:17))
    }
    func stepper(_ value:String,_ name:String,_ action:@escaping(Int)->Void) -> some View {
        HStack(spacing:2) {
            Button("−") { action(-1) }.frame(width:28).accessibilityLabel("Lower "+name)
            Text(value).font(.system(size:15,weight:.bold)).monospacedDigit().frame(maxWidth:.infinity)
            Button("+") { action(1) }.frame(width:28).accessibilityLabel("Raise "+name)
        }.buttonStyle(AmpKey(selected:false)).frame(height:29)
    }
}
