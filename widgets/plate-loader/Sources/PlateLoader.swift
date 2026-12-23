import DockMagicKit
import SwiftUI
import AVFoundation
import Combine

struct PlateLoader: DockWidget {
    let id = "plate-loader"
    let name = "Plate Loader"
    let symbol = "dumbbell.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Pounds"] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:420,height:506)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { LoadTile(c:c) }
    func popup(_ c:PopupContext) -> some View { LoadPanel(c:c) }
}

func rubber(_ p:Int) -> Color {
    switch p {
    case 2500: return .red
    case 2000,4500: return .blue
    case 1500,3500: return .yellow
    case 1000: return .green
    case 500: return .white
    case 250: return .orange
    default: return .cyan
    }
}
struct Disc:View {
    let p:Int
    let size:CGFloat
    var body:some View {
        Circle().fill(rubber(p).gradient)
            .overlay(Circle().strokeBorder(.black.opacity(0.25),lineWidth:size*0.09))
            .overlay(Circle().fill(.black.opacity(0.85)).padding(size*0.33))
            .frame(width:size,height:size)
    }
}
struct LoadTile:View {
    let c:TileContext
    @ObservedObject var store = RackStore.shared
    @Environment(\.dmTheme) var t
    func spoken(_ r:Rack,_ phase:String) -> String {
        if !phase.isEmpty { return phase }
        guard let n = r.value else { return "Set target" }
        let side = r.plan()?.summary ?? "below bar"
        return "\(mass(n)) \(r.unit) \(side)"
    }
    @ViewBuilder func discs(_ plan:Plan,_ h:CGFloat,_ w:CGFloat) -> some View {
        let count = plan.plates.count
        let d = min(h < 28 ? 8 : h*0.42,(w-2)/CGFloat(max(1,count))-2)
        if count == 0 || d < 6 {
            Text(count == 0 ? "Bar only" : "\(count)/side").font(.system(size:10,weight:.medium))
        } else {
            HStack(spacing:2) {
                ForEach(plan.plates.indices,id:\.self) { i in
                    let p = plan.plates[i]
                    if d >= (p == 125 ? 25 : 18) {
                        Text(mass(p)).font(.system(size:max(10,d*(p < 500 ? 0.34 : 0.45)),weight:.bold))
                            .foregroundStyle(.black).frame(width:d,height:d).background(rubber(p),in:Circle())
                    } else { Disc(p:p,size:d) }
                }
            }
        }
    }
    var body:some View {
        let (r,phase) = store.display(c.isPreview,c.previewState,c.previewExample)
        let h:CGFloat = c.size.height, w:CGFloat = c.size.width
        let tiny = c.tier == .glyph
        let fontSize:CGFloat = tiny ? (w < 40 ? 12 : 17) : max(13,min(32,h*0.42))
        let plan = r.plan()
        let label = phase == "Loading" && w < 45 ? "Wait" : phase
        VStack(spacing:1) {
            if let n = r.value, phase != "Retry", phase != "Loading" {
                let short = w < 48 && n % 100 != 0
                Text(mass(n) + (short ? "" : (w < 48 ? "" : " ") + r.unit))
                    .font(.system(size:fontSize,weight:.bold,design:.rounded))
                    .fontWidth(w < 50 ? .condensed : .standard).minimumScaleFactor(0.65)
                if short && !tiny {
                    Text(r.unit).font(.system(size:10,weight:.medium))
                } else if !tiny {
                    if !phase.isEmpty || plan == nil || plan?.lower == true {
                        let info:String = plan.map { "↓ " + mass($0.total) } ?? "Too low"
                        HStack(spacing:4) {
                            Text(phase.isEmpty ? info : phase)
                                .foregroundStyle(t.warning).font(.system(size:h < 30 ? 10 : 11,weight:.bold))
                            if let plan, phase.isEmpty, w >= 84, !plan.plates.isEmpty {
                                discs(plan,h*0.8,w-50)
                            }
                        }
                    } else if let plan {
                        discs(plan,h,w)
                    }
                }
            } else {
                if !tiny { Image(systemName:"dumbbell.fill").foregroundStyle(t.hue(.amber,.mark)).font(.system(size:h*0.36)) }
                Text(!label.isEmpty ? label : !r.target.isEmpty ? "Edit" : w < 60 ? "Start" : "Set target")
                    .font(.system(size:tiny || w < 60 ? 11 : 15,weight:.semibold))
            }
        }.lineLimit(1).foregroundStyle(t.primaryText)
.tileValue(spoken(r,phase))
    }
}

struct Bar:View {
    let plates:[Int]
    let sound:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var player:AVAudioPlayer?
    @State private var revision = 0
    @State private var moving = false
    @State private var impact = false
    let steel = LinearGradient(colors:[.gray,.white,.gray,.black,.gray],startPoint:.top,endPoint:.bottom)
    var body:some View {
        let shown = plates.count > 28 ? Set(plates).sorted(by: >) : plates
        let width = min(19.0,96.0/Double(max(1,shown.count)))
        ZStack {
            Rectangle().fill(steel).frame(width:172,height:10)
            ForEach([-1,1],id:\.self) { side in
                let sign = Double(side)
                RoundedRectangle(cornerRadius:2).fill(steel).frame(width:103,height:16).offset(x:sign*128)
                RoundedRectangle(cornerRadius:2).fill(steel).frame(width:8,height:30).offset(x:sign*77)
                ForEach(0..<22,id:\.self) { i in
                    Rectangle().fill(.black.opacity(0.36)).frame(width:1,height:9).offset(x:sign*Double(22+i*2))
                }
                ForEach(shown.indices,id:\.self) { i in
                    let p = shown[i]
                    let color = rubber(p)
                    RoundedRectangle(cornerRadius:min(4,width/4))
                        .fill(LinearGradient(colors:[color.opacity(0.6),color,color.opacity(0.87),color.opacity(0.5),color.opacity(0.8)],startPoint:.top,endPoint:.bottom))
                        .overlay(RoundedRectangle(cornerRadius:min(4,width/4)).strokeBorder(.white.opacity(0.22)))
                        .frame(width:width-0.6,height:min(82,30+sqrt(Double(p))*1.04))
                        .offset(x:sign*(81+width*(Double(i)+0.5)+(moving && !reduce ? 118 : impact && !reduce ? 2 : 0)))
                }
            }
        }.frame(maxWidth:.infinity).frame(height:90).clipped()
        .onAppear {
            if let url = DMResources.url("clank.wav") {
                player = try? AVAudioPlayer(contentsOf:url)
                player?.prepareToPlay()
            }
        }
        .onReceive(DM.removals) { id in if id == "plate-loader" { player?.stop() } }
        .onChange(of:sound) { _,on in if !on { player?.stop() } }
        .onDisappear { player?.stop() }
        .onChange(of:plates) { _,_ in revision += 1 }
        .task(id:revision) {
            moving = false
            impact = false
            guard !plates.isEmpty, !reduce, revision > 0 else { return }
            moving = true
            do {
                try await Task.sleep(for:.milliseconds(35))
                withAnimation(.easeIn(duration:0.22)) { moving = false }
                try await Task.sleep(for:.milliseconds(220))
                guard !reduce else { return }
                if sound { player?.currentTime = 0; player?.play() }
                withAnimation(.easeOut(duration:0.05)) { impact = true }
                try await Task.sleep(for:.milliseconds(50))
                withAnimation(.easeIn(duration:0.07)) { impact = false }
            } catch { return }
        }
    }
}

struct LoadPanel:View {
    let c:PopupContext
    @ObservedObject var store = RackStore.shared
    @Environment(\.dmTheme) var t
    var gold:Color { t.hue(.amber,.text) }
    func change(_ edit:(inout Rack)->Void) {
        var next = store.rack
        edit(&next)
        store.update(next)
    }
    func step(_ up:Bool,_ r:Rack) -> some View {
        Button { change{$0.nudge(up)} } label:{
            Image(systemName:up ? "plus" : "minus").frame(width:36,height:34)
                .background(t.raised,in:RoundedRectangle(cornerRadius:8))
        }.accessibilityLabel(up ? "Increase target" : "Decrease target")
        .disabled(up ? r.value == 99999 : (r.value ?? 0) == r.bar*100)
    }
    func message(_ r:Rack,_ p:Plan?) -> String {
        guard let p else {
            if r.target.isEmpty { return "Enter your total weight, including the bar" }
            return r.value == nil ? "Use 0.01–999.99 with up to two decimals" : "Target below the \(r.bar) \(r.unit) bar"
        }
        return (p.lower ? "Closest below  ·  " : "Exact  ·  ") + mass(p.total)+" "+r.unit
    }
    var body:some View {
        let (r,phase) = store.display(c.isPreview,c.previewState,c.previewExample)
        let p = r.plan()
        VStack(spacing:12) {
            HStack {
                Image(systemName:"dumbbell.fill").foregroundStyle(gold)
                Text("Plate Loader").font(DMDesign.popupTitle)
                Spacer()
                if phase == "Unsaved" { Button("Unsaved · Retry") { store.update(store.rack) }.foregroundStyle(t.warning) }
                if phase.isEmpty {
                    Button { change{$0.sound.toggle()} } label:{
                        Image(systemName:r.sound ? "speaker.wave.2.fill" : "speaker.slash.fill").frame(width:28,height:24)
                    }.accessibilityLabel(r.sound ? "Mute clank" : "Enable clank")
                }
            }
            if phase == "Loading" || phase == "Retry" {
                Spacer()
                Bar(plates:[],sound:false)
                Text(phase == "Loading" ? "Loading your bar and plates" : "Couldn’t read your settings")
                if phase == "Retry" {
                    Button("Try again") { Task { await store.load() } }.buttonStyle(.borderedProminent)
                }
                Spacer()
            } else {
                HStack {
                    Text("Target").foregroundStyle(t.secondaryText)
                    Spacer()
                    step(false,r)
                    TextField("Weight",text:Binding(get:{r.target},set:{ s in
                        change{$0.target = s.utf8.count > 64 ? "Too long" : s}
                    })).textFieldStyle(.plain).multilineTextAlignment(.center)
                        .font(.system(size:26,weight:.bold,design:.rounded)).frame(width:115,height:40)
                        .background(t.surface,in:RoundedRectangle(cornerRadius:8))
                    Text(r.unit).foregroundStyle(gold)
                    step(true,r)
                }
                VStack(spacing:2) {
                    Text(message(r,p)).font(.system(size:14,weight:.semibold))
                        .foregroundStyle(p?.lower == true || (p == nil && !r.target.isEmpty) ? t.warning : gold)
                    Bar(plates:p?.plates ?? [],sound:r.sound)
                    Text(p.map{($0.plates.count > 28 ? "Grouped per side   ·   " : "Per side   ·   ")+$0.summary} ?? "Choose a bar and your available plates")
                        .font(.system(size:13,weight:.medium)).lineLimit(1).minimumScaleFactor(0.8)
                }.padding(.vertical,10).frame(maxWidth:.infinity)
                    .background(t.surface,in:RoundedRectangle(cornerRadius:12))
                HStack {
                    Text("Bar")
                    Picker("Bar",selection:Binding(get:{r.bar},set:{ b in change{$0.bar = b} })) {
                        ForEach(Rack.bars,id:\.self) { b in Text("\(b) "+(b == 45 ? "lb" : "kg")).tag(b) }
                    }.labelsHidden().pickerStyle(.segmented)
                }
                VStack(spacing:7) {
                    HStack {
                        Text("Gym plates").bold()
                        Spacer()
                        Text(r.selected.isEmpty ? "None selected" : "Pairs in "+r.unit).foregroundStyle(t.secondaryText).font(.system(size:12))
                    }
                    HStack(spacing:5) {
                        ForEach(r.choices,id:\.self) { plate in
                            let on = r.selected.contains(plate)
                            Button {
                                change { rack in
                                    if on { rack.selected.remove(plate) } else { rack.selected.insert(plate) }
                                }
                            } label:{
                                VStack(spacing:4) {
                                    Disc(p:plate,size:22)
                                    HStack(spacing:2) {
                                        if on { Image(systemName:"checkmark").font(.system(size:10,weight:.bold)) }
                                        Text(mass(plate)).font(.system(size:12,weight:.semibold))
                                    }
                                }.frame(maxWidth:.infinity).frame(height:54)
                                    .background(on ? t.raised : t.surface,in:RoundedRectangle(cornerRadius:8))
                                    .opacity(on ? 1 : 0.55)
                            }.accessibilityValue(on ? "Selected" : "Off")
                        }
                    }
                }
                VStack(spacing:6) {
                    HStack {
                        Text("Warm-up sets").bold()
                        Spacer()
                        Text("↓ Rounded down   ·   Per side").font(.system(size:12)).foregroundStyle(t.secondaryText)
                    }
                    ForEach([40,60,80],id:\.self) { pct in
                        let warm = r.plan(pct)
                        HStack {
                            Text("\(pct)%").foregroundStyle(gold).frame(width:40,alignment:.leading)
                            if let warm {
                                Text((warm.lower ? "↓ " : "")+mass(warm.total)+" "+r.unit).bold().fixedSize()
                                Spacer(minLength:4)
                                Text(warm.summary).foregroundStyle(t.secondaryText).minimumScaleFactor(0.78)
                            } else {
                                Spacer()
                                Text(r.value == nil ? "Awaiting target" : "Below bar weight").foregroundStyle(t.secondaryText)
                            }
                        }.font(.system(size:13,weight:.medium)).lineLimit(1)
                    }
                }
            }
        }.buttonStyle(.plain).font(.system(size:14,weight:.medium)).monospacedDigit()
            .foregroundStyle(t.primaryText).padding(16)
    }
}
