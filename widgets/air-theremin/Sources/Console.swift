import SwiftUI

struct KeyStyle: ButtonStyle {
    var selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.serif))
            .foregroundStyle(selected ? coffee : cream)
            .padding(.horizontal,10).frame(height:29)
            .background {
                RoundedRectangle(cornerRadius:6)
                    .fill(selected ? vertical([cream,brass]) : vertical([coffee,Color.black]))
                    .shadow(color:.black.opacity(0.68),radius:1,y:2)
            }
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(gold))
            .brightness(configuration.isPressed ? -0.15 : 0)
    }
}

struct Console: View {
    @ObservedObject var m: Instrument
    @State var confirm = ""
    @State var cutting = false
    @State var cut = 0.0
    @Environment(\.accessibilityReduceMotion) var reduced
    @GestureState var holding = false
    func key(_ title: String, _ selected: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button(title,action:action).buttonStyle(KeyStyle(selected:selected))
    }
    var pad: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let fieldHeight = max(1, size.height-23)
            let scale = m.tape.scale
            ZStack {
                RoundedRectangle(cornerRadius:12).fill(RadialGradient(colors:[Color(red:0.06,green:0.24,blue:0.19),glass,.black],center:.center,startRadius:0,endRadius:310))
                Canvas { g,s in
                    for i in 1...7 {
                        let y = fieldHeight*Double(i)/8
                        g.fill(Path(CGRect(x:4,y:y,width:s.width-8,height:1)),with:.color(mint.opacity(0.12)))
                    }
                    for i in scale.steps where i > 0 && i < 36 && (scale != .free || i%12 == 0) {
                        let x = s.width*Double(i)/36
                        g.fill(Path(CGRect(x:x,y:3,width:i%12 == 0 ? 2 : 1,height:fieldHeight-3)),with:.color(mint.opacity(i%12 == 0 ? 0.48 : 0.26)))
                    }
                }
                ForEach(0..<4,id:\.self) { octave in
                    Text("C\(octave+3)")
                        .font(.system(size:12,weight:.bold,design:.serif))
                        .foregroundStyle(mint)
                        .position(x:max(18,min(size.width-18,size.width*CGFloat(octave)/3)),
                                  y:size.height-13)
                }
                VStack {
                    HStack { Text("Louder ↑"); Spacer(); Text(m.status) }
                    Spacer()
                    if m.point == nil {
                        Text(m.loading ? "Preparing instrument" : m.recording ? "Hold and drag to record" : m.playing ? "Playing back" : "Hold and drag to play")
                            .font(.system(size:20,weight:.semibold,design:.serif))
                            .padding(.horizontal,14).padding(.vertical,6).background(glass,in:Capsule())
                    }
                    Spacer()
                    HStack { Text("Softer ↓"); Spacer(); Text("Pitch →") }
                }.padding(13).padding(.bottom,23).foregroundStyle(cream).opacity(m.point == nil ? 1 : 0)
                if let p = m.point, !reduced || !m.playing {
                    Circle().fill(mint).frame(width:14,height:14)
                        .overlay(Circle().stroke(mint,lineWidth:2).padding(-5))
                        .shadow(color:mint,radius:4)
                        .position(x:max(16,min(size.width-16,size.width*scale.pitch(p.x)/36)),
                                  y:max(16,min(fieldHeight-16,fieldHeight*(1-p.v))))
                }
            }.overlay(RoundedRectangle(cornerRadius:12).strokeBorder(gold,lineWidth:3))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).updating($holding) { _,state,_ in state = true }
                .onChanged { value in
                    if !m.loading && !cutting && confirm.isEmpty {
                        m.touch(value.location.x/size.width,1.0-Double(value.location.y/fieldHeight),true)
                    }
                }.onEnded { _ in if m.point != nil { m.touch(0,0,false) } })
            .onChange(of:holding) { _,on in if !on && m.point != nil && !m.playing { m.touch(0,0,false) } }
        }
    }
    func slider(_ value:Double, change:@escaping (Double)->Void) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width-18
            ZStack(alignment:.leading) {
                Capsule().fill(.black).frame(height:8)
                Capsule().fill(brass).frame(width:9+width*value,height:4)
                Circle().fill(gold).frame(width:18,height:18).offset(x:width*value)
            }.frame(height:26).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { change(unit(($0.location.x-9)/width)) })
        }.frame(height:26)
    }
    @ViewBuilder var transport: some View {
        if !confirm.isEmpty {
            Text(confirm+" take?")
            key("Cancel") { confirm = "" }
            key(confirm,true) {
                if confirm == "Delete" { m.delete() } else { m.record() }
                confirm = ""
            }
        } else if cutting {
            Text(String(format:"End %.1f s",cut))
            slider(cut/m.tape.length) { cut = max(0.05,$0*m.tape.length) }
            key("Cancel") { cutting = false }
            key("Trim",true) { m.tape.trim(cut); m.trace = []; m.save(); cutting = false }
        } else if m.recording || m.playing {
            Text(String(format:"%.1f of %.1f s",m.elapsed,m.recording ? 30 : m.tape.length))
            key("Stop",true) { m.stop() }
        } else {
            key("Record",true) {
                if m.tape.length > 0 || m.locked { confirm = "Replace" } else { m.record() }
            }
            if m.tape.length > 0 {
                key("Play") { m.replay() }
                key("Trim") { cut = m.tape.length; cutting = true }
                key("Delete") { confirm = "Delete" }
            } else if m.locked {
                key("Delete") { confirm = "Delete" }
            } else { Text("Up to 30 seconds") }
        }
    }
    var body: some View {
        VStack(spacing:-2) {
            Aerials().frame(height:48)
            VStack(spacing:10) {
                HStack(spacing:14) {
                    Eye(volume:m.point?.v ?? 0).frame(width:58,height:58)
                    VStack(spacing:4) {
                        Text(m.point.map { m.tape.scale.readout($0.x) } ?? "C3 – C6")
                            .lineLimit(1).frame(width:164,height:18)
                        Text("Air Theremin").font(.system(size:25,weight:.bold,design:.serif))
                    }
                    Scope(points:m.wave,buzz:m.tape.buzz).frame(height:48)
                }
                pad
                HStack(spacing:6) {
                    key("Sine",!m.tape.buzz) { m.tape.buzz = false; m.save() }
                    key("Buzzy",m.tape.buzz) { m.tape.buzz = true; m.save() }
                    Spacer()
                    Text("Snap")
                    ForEach(Scale.allCases,id:\.rawValue) { scale in
                        key(scale.rawValue,m.tape.scale == scale) { m.tape.mode = scale.rawValue; m.save() }
                    }
                }
                HStack {
                    Text("Vibrato")
                    slider(m.tape.vibrato) { m.tape.vibrato = $0 }
                        .onChange(of:m.tape.vibrato) { _,_ in m.saveSoon() }
                    Text("\(Int((m.tape.vibrato*100).rounded()))%").frame(width:46)
                }
                HStack(spacing:10) { transport }.frame(maxWidth:.infinity).frame(height:41)
                    .background(coffee.opacity(0.75),in:RoundedRectangle(cornerRadius:9))
            }.padding(19).background(Wood(radius:21)).disabled(m.loading)
        }.font(.system(size:14,weight:.semibold,design:.serif)).monospacedDigit()
        .foregroundStyle(cream).padding(6).onDisappear { m.stop() }
    }
}
