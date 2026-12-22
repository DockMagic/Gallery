import SwiftUI
import DockMagicKit

enum SceneKind: String, CaseIterable {
    case cabin = "Mountain cabin", city = "City corner", whale = "Whale under stars"
    var label: String { switch self { case .cabin: "Cabin"; case .city: "City"; case .whale: "Whale" } }
    var icon: String { switch self { case .cabin: "mountain.2.fill"; case .city: "building.2.fill"; case .whale: "water.waves" } }
}

@MainActor final class Keepsake: ObservableObject {
    static let shared = Keepsake()
    nonisolated static func clean(_ s:String) -> String {
        String(s.filter { !$0.isNewline && !$0.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }) }.prefix(12))
    }
    @Published var scene = SceneKind.cabin { didSet { save() } }
    @Published var inscription = "" { didSet { save() } }
    var saving: Task<Void,Never>?
    init() {
        Task {
            let saved = try? await DM.storageGet("globe")
            if saving == nil, let saved {
                let parts = Self.decode(saved)
                scene = parts.0
                inscription = parts.1
            }
        }
    }
    nonisolated static func decode(_ value:String) -> (SceneKind,String) {
        let a = value.split(separator:"\n",maxSplits:1,omittingEmptySubsequences:false)
        return (SceneKind(rawValue:String(a.first ?? "")) ?? .cabin, a.count > 1 ? clean(String(a[1])) : "")
    }
    func save() {
        let value = scene.rawValue+"\n"+inscription
        let pending = saving
        saving = Task {
            await pending?.value
            try? await DM.storageSet("globe",value)
        }
    }
}

struct SnowGlobe: DockWidget {
    let id = "snow-globe"
    let name = "Snow Globe"
    let symbol = "snowflake"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:392,height:508)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewExamples: [String] { ["City corner","Whale under stars"] }
    var previewStates: [PreviewState] { [.empty,.loading] }
    func tile(_ c:TileContext) -> some View { GlobeTile(c:c) }
    func popup(_ c:PopupContext) -> some View { GlobePanel(c:c) }
}

struct Flurry {
    static let count = 124
    static func seed(_ i:Int,_ n:Int) -> Double {
        let v = sin(Double(i*97+n*37+31))*43217
        return v-floor(v)
    }
    static func bed(_ i:Int) -> CGPoint {
        let x = (seed(i,1)-0.5)*180
        return CGPoint(x:x,y:105-x*x/360+seed(i,2)*5)
    }
    var origins = (0..<count).map(bed)
    var start = -Double.infinity
    var impulse = 1.0
    var serial = 0
    mutating func shake(_ force:Double, at t:Double = ProcessInfo.processInfo.systemUptime) {
        let next = (0..<Self.count).map { point($0,t-start) }
        origins = next
        start = t
        impulse = max(-1.4,min(1.4,force))
        serial += 1
    }
    func point(_ i:Int,_ time:Double) -> CGPoint {
        let end = Self.bed(i)
        if time >= 13 { return end }
        let t = max(0,time)
        let depth = Self.seed(i,3)
        let lift = 0.65+depth*0.68
        let u = min(1,t/lift)
        let fall = min(1,max(0,(t-lift)/(4+depth*6+Self.seed(i,4)*1.5)))
        let spread = Self.seed(i,serial+55)
        let x = (spread-0.5)*225
        let y = -sqrt(124*124-x*x)*(0.12+Self.seed(i,6)*0.87)
        let blend = 1-pow(1-u,2)
        let a = origins[i]
        let dx: Double = Double(a.x)+(x-Double(a.x))*blend
        let dy: Double = Double(a.y)+(y-Double(a.y))*blend
        let angle = impulse*(0.5+Self.seed(i,12)*3.8)*(1-exp(-t*1.8))*exp(-t*0.49)
        let drift = sin(t*2.1+Double(i))*9*blend
        let px = (dx*cos(angle)-dy*sin(angle)+drift)*(1-fall)+Double(end.x)*fall
        let py = (dy*cos(angle)+dx*sin(angle))*(1-fall)+Double(end.y)*fall
        let k = max(1,hypot(px,py)/130)
        return CGPoint(x:px/k,y:py/k)
    }
}

struct GlobeTile: View {
    let c:TileContext
    @ObservedObject var model = Keepsake.shared
    @State var storm = Flurry()
    @State var active = false
    var body: some View {
        let scene = c.isPreview ? SceneKind(rawValue:c.previewExample ?? "") ?? .cabin : model.scene
        ZStack {
            Artwork(scene:scene,plate:nil)
            if active {
                DMAnimation(c,fps:24) { _ in Snow(storm:storm,sampleTime:ProcessInfo.processInfo.systemUptime-storm.start) }
            } else if c.isPreview && c.isHovered { Snow.sample }
        }
        .aspectRatio(300/330,contentMode:.fit)
        .padding(1)
        .scaleEffect(c.isPressed ? 0.88 : 1)
        .brightness(c.isHovered ? 0.10 : 0)
        .shadow(color:c.isPopupOpen ? .cyan : .clear,radius:2)
        .onChange(of:c.isHovered) { _,over in
            if over && !c.isPreview { storm.shake(1.2); active = true }
        }
        .task(id:storm.serial) {
            guard active else { return }
            try? await Task.sleep(for:.seconds(13))
            if !Task.isCancelled { active = false }
        }
        .tileValue(scene.rawValue)
    }
}

let gold = Color(rgb:0xffda98)

struct GlobePanel: View {
    let c:PopupContext
    @ObservedObject var model = Keepsake.shared
    @State var storm = Flurry()
    @State var active = false
    @State var drag = 0.0
    @State var previous = 0.0
    var scene:SceneKind { c.isPreview ? SceneKind(rawValue:c.previewExample ?? "") ?? .cabin : model.scene }
    func shake(_ force:Double) {
        storm.shake(force)
        active = true
    }
    var body: some View {
        VStack(spacing:10) {
            HStack {
                Text("Snow Globe").font(.system(size:23,weight:.semibold,design:.serif))
                Spacer()
                Button { shake(1.25) } label: {
                    Label("Shake",systemImage:"snowflake").font(.system(size:13,weight:.semibold))
                        .padding(.horizontal,14).frame(height:30).foregroundStyle(Color(rgb:0x16233c)).background(gold,in:Capsule())
                }.buttonStyle(.plain).keyboardShortcut("s",modifiers:.command)
            }
            ZStack {
                Artwork(scene:scene,plate:c.isPreview ? "" : model.inscription)
                if active {
                    DMAnimation(c,fps:25) { _ in Snow(storm:storm,sampleTime:ProcessInfo.processInfo.systemUptime-storm.start) }
                } else if c.isPreview && c.previewExample != nil { Snow.sample }
            }
            .frame(width:300,height:330)
            .rotationEffect(.degrees(drag/9))
            .offset(x:drag)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:2).onChanged { v in
                let x = Double(v.translation.width)
                drag = 26*tanh(x/65)
                let d = x-previous
                if abs(d)>6 {
                    shake((d<0 ? -1:1)*min(1.4,0.68+abs(d)/35))
                    previous = x
                }
            }.onEnded { _ in
                previous = 0
                withAnimation(.spring(duration:0.36,bounce:0.16)) { drag = 0 }
            })
            .task(id:storm.serial) {
                guard active else { return }
                try? await Task.sleep(for:.seconds(13))
                if !Task.isCancelled { active = false }
            }
            Label("Drag side to side to shake",systemImage:"arrow.left.and.right").font(.system(size:12)).foregroundStyle(Color(rgb:0xbfcede))
            HStack(spacing:4) {
                ForEach(SceneKind.allCases,id:\.self) { s in
                    Button {
                        model.scene = s
                        shake(0.85)
                    } label: {
                        Label(s.label,systemImage:s.icon).font(.system(size:13,weight:.medium))
                            .frame(maxWidth:.infinity).frame(height:32)
                            .foregroundStyle(scene == s ? gold : .white)
                            .background(scene == s ? gold.opacity(0.14) : .clear,in:RoundedRectangle(cornerRadius:8))
                            .overlay(RoundedRectangle(cornerRadius:8).stroke(scene == s ? gold.opacity(0.55) : .clear))
                    }.buttonStyle(.plain).accessibilityLabel(s.rawValue).accessibilityAddTraits(scene == s ? .isSelected : [])
                }
            }.padding(3).background(.black.opacity(0.24),in:RoundedRectangle(cornerRadius:11))
            HStack(spacing:10) {
                Image(systemName:"pencil.line").foregroundStyle(gold)
                TextField("Add an engraving",text:Binding(get:{ c.isPreview ? "" : model.inscription },set:{ model.inscription = Keepsake.clean($0) })).textFieldStyle(.plain)
                Text("\(c.isPreview ? 0 : model.inscription.count)/12").monospacedDigit().foregroundStyle(.secondary)
            }.font(.system(size:13)).padding(.horizontal,12).frame(height:34).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:9))
        }
        .padding(.horizontal,18).frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(.white)
        .background(RadialGradient(colors:[Color(rgb:0x304e71),Color(rgb:0x111d34),Color(rgb:0x0b1222)],center:UnitPoint(x:0.5,y:0.4),startRadius:60,endRadius:295))
    }
}

struct Snow: View {
    let storm:Flurry
    var sampleTime:Double? = nil
    static var sample:Snow {
        var f = Flurry()
        f.shake(1)
        return Snow(storm:f,sampleTime:2.3)
    }
    var body: some View {
        Canvas { g,size in
            let t = sampleTime ?? ProcessInfo.processInfo.systemUptime-storm.start
            let s = size.width/300
            g.scaleBy(x:s,y:s)
            g.clip(to:Path(CGRect(x:15,y:5,width:270,height:239)))
            g.clip(to:Path(ellipseIn:CGRect(x:17,y:7,width:266,height:266)))
            g.translateBy(x:150,y:140)
            for i in 0..<(s<0.4 ? 32 : Flurry.count) {
                let p = storm.point(i,t)
                let r = max(0.53/s,0.7+1.7*Flurry.seed(i,7))
                g.fill(Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r)),with:.color(.white.opacity(min(1,max(0,(13-t)*1.5))*(0.52+Flurry.seed(i,8)*0.48))))
            }
        }.allowsHitTesting(false)
    }
}
