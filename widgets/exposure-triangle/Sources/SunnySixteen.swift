import DockMagicKit
import SwiftUI

struct SunnySixteen: DockWidget {
    let id = "sunny-sixteen"
    let name = "Sunny Sixteen"
    let symbol = "camera.aperture"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Locked aperture", "Locked shutter"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:560,height:490)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { Plate(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}

private let ink = Color(red:0.105,green:0.115,blue:0.12)
private let ruby = Color(red:0.68,green:0.12,blue:0.045)
private let amber = Color(red:1,green:0.72,blue:0.29)
private let chrome = LinearGradient(colors:[.white,Color(white:0.79),Color(white:0.92),Color(white:0.68)],startPoint:.topLeading,endPoint:.bottomTrailing)
private let metal = AngularGradient(colors:[.white,.gray,.white,Color(white:0.71),.white,.gray,.white],center:.center)
private let icons = ["sun.max.fill","sun.haze.fill","cloud.sun.fill","cloud.fill","tree.fill"]

private struct Face {
    let m: Meter
    let phase: Phase
    init(_ roll: Roll,_ preview: Bool,_ state: PreviewState?,_ example: String?) {
        if !preview { m = roll.meter; phase = roll.phase; return }
        phase = state == .loading ? .loading : state == .failed ? .failed : .ready
        if state == .empty || phase != .ready { m = Meter() }
        else if example == "Locked aperture" { m = Meter(iso:100,sky:4,lens:85,hold:.aperture,target:7) }
        else if example == "Locked shutter" { m = Meter(iso:400,sky:1,lens:50,hold:.shutter,target:11) }
        else { m = Meter(iso:200,sky:2,lens:50) }
    }
    var prompt: String {
        if phase == .loading { return "Loading" }
        if phase == .failed { return "Retry" }
        if m.iso == nil { return "Set ISO" }
        if m.sky == nil { return "Set sky" }
        return "Relock"
    }
}

private struct Rim: View {
    var body: some View {
        Circle().fill(metal)
            .overlay(Circle().strokeBorder(ink.opacity(0.8),style:StrokeStyle(lineWidth:3,dash:[1,2])))
            .overlay(Circle().strokeBorder(ink,lineWidth:0.7))
            .shadow(color:.black.opacity(0.48),radius:2,y:2)
    }
}

private struct Plate: View {
    let c: TileContext
    @ObservedObject var roll = Roll.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let f = Face(roll,c.isPreview,c.previewState,c.previewExample)
        let p = f.m.selected
        let h = c.size.height
        let w = c.size.width
        let dial = w >= h * 1.65 && h >= 46
        let font = max(10,min(h*0.39,(dial ? w-h : w)*0.32))
        let shape = RoundedRectangle(cornerRadius:min(12,h*0.18))
        HStack(spacing:dial ? 3 : 0) {
            if dial {
                ZStack {
                    Rim()
                    Circle().fill(ink).padding(4)
                    ForEach(0..<12,id:\.self) { i in
                        Capsule().fill(i == 0 ? amber : .white).frame(width:1.5,height:h*0.07)
                            .offset(y: -h*0.32).rotationEffect(.degrees(Double(i*30)))
                    }
                    .rotationEffect(.degrees(Double(p?.t ?? 0)*30))
                    .animation(reduce ? nil : .easeOut(duration:0.25),value:p?.t)
                    Capsule().fill(ruby).frame(width:3,height:h*0.07)
                        .offset(y:-h*0.43)
                        .rotationEffect(.degrees(Double(p?.a ?? 0)*30))
                        .animation(reduce ? nil : .easeOut(duration:0.25),value:p?.a)
                    Image(systemName:f.m.sky.map {icons[$0]} ?? "camera.aperture")
                        .font(.system(size:h*0.26)).foregroundStyle(amber)
                }.frame(width:h-6,height:h-6)
            }
            VStack(spacing:-1) {
                if let p {
                    Text(p.aperture)
                    Text(p.shutter).fontWidth(p.shutter.count >= 6 ? .compressed : .condensed).foregroundStyle(p.slow(f.m.lens) ? ruby : ink)
                } else {
                    Text(w < 50 ? (f.phase == .loading ? "Wait" : f.prompt == "Set ISO" ? "ISO" : f.prompt == "Set sky" ? "Sky" : f.prompt == "Relock" ? "Lock" : "Retry") : f.prompt).fontWidth(.condensed)
                }
            }.font(.system(size:font,weight:.bold)).lineLimit(1).minimumScaleFactor(0.61)
                .frame(maxWidth:.infinity).shadow(color:.white,radius:0,y:0.7)
        }.padding(.horizontal,3).frame(width:w,height:h).foregroundStyle(ink)
        .background(chrome,in:shape)
        .overlay(shape.strokeBorder(c.isPopupOpen || f.phase == .unsaved ? ruby : c.isHovered ? .white : ink.opacity(0.4),lineWidth:c.isPopupOpen || c.isHovered || f.phase == .unsaved ? 2 : 0.7))
        .brightness(c.isPressed ? -0.2 : c.isHovered ? 0.06 : 0)
        .tileValue(p.map {"\($0.aperture) at \($0.shutter)"} ?? f.prompt)
    }
}

private struct Dial: View {
    let m: Meter
    @Environment(\.accessibilityReduceMotion) var reduce
    func ring(_ outer: Bool, _ p: Pair) -> some View {
        let index = outer ? -p.t : p.a
        let labels = outer ? Meter.speeds.indices.map { i in i < 3 ? ["4″","2″","1″"][i] : String(Meter.speeds[i]) } : Meter.stops
        return ZStack {
            ForEach(labels.indices,id:\.self) { i in
                let active = outer ? i == p.t : i == p.a
                let valid = m.pairs.contains { outer ? $0.t == i : $0.a == i }
                if valid {
                    VStack(spacing:2) {
                        if !outer { Rectangle().frame(width:1.6,height:6) }
                        Text(labels[i]).font(.system(size:outer ? 12 : 13,weight:.bold))
                        if outer { Rectangle().frame(width:1.6,height:6) }
                    }
                    .foregroundStyle(outer ? (active ? ruby : ink) : (active ? amber : .white))
                    .offset(y:outer ? -114 : -85)
                    .rotationEffect(.degrees(Double(outer ? -i : i)*22.5))
                }
            }
        }.rotationEffect(.degrees(-Double(index)*22.5))
         .animation(reduce ? nil : .easeInOut(duration:0.32),value:index)
    }
    var body: some View {
        ZStack {
            Rim()
            Circle().fill(chrome).padding(6)
            Circle().fill(ink).padding(36)
            Circle().strokeBorder(.white.opacity(0.5),lineWidth:1).padding(37)
            Circle().fill(metal).padding(68)
            Circle().fill(ink.gradient).padding(71)
            if let p = m.selected {
                ring(true,p)
                ring(false,p)
                VStack(spacing:1) {
                    Image(systemName:icons[m.sky ?? 0]).foregroundStyle(amber)
                    Text(p.aperture).font(.system(size:30,weight:.bold))
                    Text(p.shutter + (p.t >= 3 ? " s" : "")).font(.system(size:20,weight:.medium))
                }.foregroundStyle(.white)
            } else {
                Image(systemName:"camera.aperture").font(.system(size:60)).foregroundStyle(amber)
                ForEach(0..<32,id:\.self) { i in
                    Rectangle().fill(ink).frame(width:1.5,height:i%4 == 0 ? 13 : 6)
                        .offset(y:-115).rotationEffect(.degrees(Double(i)*11.25))
                }
            }
            Circle().fill(ruby).frame(width:6,height:6).offset(y:-130)
        }.frame(width:272,height:272)
    }
}

private struct Panel: View {
    let c: PopupContext
    @ObservedObject var roll = Roll.shared
    var face: Face { Face(roll,c.isPreview,c.previewState,c.previewExample) }
    var m: Meter { face.m }
    func edit(_ change: (inout Meter)->Void) {
        guard !c.isPreview else { return }
        var next = m
        change(&next)
        roll.save(next)
    }
    func menu(_ film: Bool) -> some View {
        let value = film ? m.iso.map {"ISO \($0)"} ?? "Set ISO" : m.lens.map {"\($0) mm"} ?? "Set lens"
        return Menu {
            ForEach(film ? Meter.films : Meter.lenses,id:\.self) { n in
                Button(film ? "ISO \(n)" : "\(n) mm") {
                    edit { if film { $0.iso = n } else { $0.lens = n }; $0.adjust() }
                }
            }
        } label: {
            HStack {
                Text(value)
                Image(systemName:"chevron.down").font(.system(size:10,weight:.bold))
            }.frame(width:106,height:32).background(ink,in:RoundedRectangle(cornerRadius:6)).foregroundStyle(.white)
        }.menuStyle(.borderlessButton).menuIndicator(.hidden)
        .fixedSize().padding(.horizontal,10).frame(minWidth:106,minHeight:32)
        .background(ink,in:RoundedRectangle(cornerRadius:6)).environment(\.colorScheme,.dark)
    }
    var settings: some View {
        VStack(spacing:12) {
            HStack {
                Text("Sunny Sixteen").font(.system(size:25,weight:.bold,design:.serif)).italic()
                Spacer()
                menu(true)
                menu(false)
            }
            HStack(spacing:4) {
                ForEach(Meter.skies.indices,id:\.self) { i in
                    let on = m.sky == i
                    Button { edit { $0.sky = i; $0.adjust() } } label: {
                        VStack(spacing:3) {
                            Image(systemName:icons[i]).font(.system(size:18)).frame(height:22).foregroundStyle(on ? amber : ink)
                            Text(Meter.skies[i]).foregroundStyle(on ? .white : ink)
                        }.frame(maxWidth:.infinity).frame(height:54)
                        .background(on ? ink : Color.white.opacity(0.45),in:RoundedRectangle(cornerRadius:7))
                    }
                }
            }
        }
    }
    var table: some View {
        VStack(spacing:2) {
            if face.phase == .failed {
                Text("Couldn’t read settings").font(.headline)
                Button("Retry") { Task { await roll.load() } }.padding(10).foregroundStyle(amber)
            } else if face.phase == .loading {
                Text("Loading settings")
            } else if m.pairs.isEmpty {
                Image(systemName:"film").font(.system(size:30)).foregroundStyle(amber).padding(8)
                Text(m.iso == nil ? "Set your film ISO" : "Choose the sky").font(.headline)
                Text("Pick the light on your subject.\nSet a lens for shake warnings.").multilineTextAlignment(.center).padding(.top,6)
            } else {
                Text("EQUIVALENT PAIRS").tracking(1.4).font(.system(size:11,weight:.bold)).padding(.bottom,6)
                ForEach(m.pairs,id:\.a) { p in
                    let on = m.selected == p
                    Button { edit { $0.choose(p) } } label: {
                        HStack(spacing:2) {
                            Image(systemName:"arrowtriangle.right.fill").font(.system(size:10)).opacity(on ? 1 : 0).frame(width:20)
                            Text(p.aperture).frame(width:56,alignment:.leading)
                            Text(p.shutter + (p.t >= 3 ? " s" : "")).frame(width:80,alignment:.trailing)
                            Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(on ? ruby : amber).opacity(p.slow(m.lens) ? 1 : 0).frame(width:34)
                        }.monospacedDigit().frame(maxWidth:.infinity).frame(height:24)
                        .foregroundStyle(on ? ink : .white)
                        .background(on ? amber : Color.white.opacity(0.055),in:RoundedRectangle(cornerRadius:4))
                    }
                }
                if let lens = m.lens {
                    Label("Slower than 1/\(lens) s",systemImage:"exclamationmark.triangle.fill").foregroundStyle(amber).padding(.top,6)
                } else { Text("Set lens to flag slow speeds").padding(.top,6) }
            }
        }.frame(width:210,height:322).padding(.horizontal,7)
            .foregroundStyle(.white).background(ink,in:RoundedRectangle(cornerRadius:10))
    }
    var body: some View {
        let blocked = face.phase == .failed || face.phase == .loading
        VStack(spacing:10) {
            settings.padding(.horizontal,20).disabled(blocked)
            HStack(spacing:18) {
                VStack(spacing:12) {
                    Dial(m:m)
                    HStack(spacing:3) {
                        ForEach(Hold.allCases,id:\.self) { h in
                            Button { edit { $0.lock(h) } } label: {
                                HStack(spacing:4) {
                                    if h != .free { Image(systemName:"lock.fill").font(.system(size:10)) }
                                    Text(h.rawValue)
                                }.frame(width:h == .free ? 56 : 101,height:30)
                                .foregroundStyle(m.mode == h ? .white : ink)
                                .background(m.mode == h ? ink : Color.white.opacity(0.5),in:RoundedRectangle(cornerRadius:6))
                            }.disabled(m.pairs.isEmpty || (m.selected == nil && h != .free))
                        }
                    }
                }
                table
            }
            Group {
                if face.phase == .unsaved {
                    Button("Settings not saved · Retry save") { roll.save(m) }.foregroundStyle(ruby)
                } else if blocked { Text("Your stored settings are unchanged.") }
                else if let iso = m.iso, let base = m.base {
                    if m.selected == nil { Text("Lock out of range. Pick another pair or choose Free.").foregroundStyle(ruby) }
                    else { Text("Sky rule   \( "f/" + Meter.stops[base] ) at 1/\(iso) s     •     Dial rounded to full stops") }
                } else { Text("Start at f/16 in bright sun. Open one stop for each step darker.") }
            }.frame(height:22)
        }.font(.system(size:13,weight:.semibold)).buttonStyle(.plain)
        .foregroundStyle(ink).frame(width:560,height:490).background(chrome)
    }
}
