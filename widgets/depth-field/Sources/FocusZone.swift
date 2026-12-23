import DockMagicKit
import SwiftUI

struct FocusZone: DockWidget {
    let id = "focus-zone"
    let name = "Focus Zone"
    let symbol = "camera.viewfinder"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Landscape"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:524,height:552)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Sheet(c:c) }
}

struct Snapshot {
    var book: Book
    var ready:Bool
    var failed:Bool
    @MainActor init(_ library:Library,_ preview:Bool,_ state:PreviewState?,_ example:String?) {
        book = preview ? (state == .empty ? Book() : Book(draft:example == "Landscape" ? .landscape : .portrait,saved:[.portrait,.landscape])) : library.book
        failed = preview ? state == .failed : library.failed
        ready = preview ? state != .loading && !failed : library.ready
    }
    var limits:Limits? { ready ? book.draft.limits : nil }
    var status:String { !ready ? (failed ? "Retry" : "Loading") : book.draft.blank ? "Set lens" : "Edit lens" }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var lib = Library.shared
    @ViewBuilder func stacked(_ s:Snapshot,size:CGFloat)->some View {
        if let l = s.limits {
            VStack(alignment:.trailing,spacing:0) {
                Text(metres(l.near))
                Text("–" + metres(l.far))
            }.font(.system(size:size,weight:.bold).width(.condensed)).minimumScaleFactor(0.85)
        } else {
            Text(s.status).font(.system(size:11,weight:.semibold)).minimumScaleFactor(0.9)
        }
    }
    var body:some View {
        let s = Snapshot(lib,c.isPreview,c.previewState,c.previewExample)
        let w = c.size.width, h = c.size.height
        let wide = w > 1.8*h
        let full = c.tier == .full
        let corner = RoundedRectangle(cornerRadius:min(10,h*0.2))
        let label = s.limits.map { l in
            let a = metres(l.near), b = metres(l.far)
            return (a.hasSuffix(" m") && b.hasSuffix(" m") ? String(a.dropLast(2)) : a) + "–" + b
        } ?? s.status
        let narrow = !wide && h < 38
        Group {
            if wide && !full {
                HStack(spacing:2) {
                    Scene(limits:s.limits,mini:true).frame(width:w*0.32,height:h*0.66)
                    stacked(s, size: min(14,h*0.35))
                }.padding(.horizontal,3)
            } else if wide {
                HStack(spacing:4) {
                    Scene(limits:s.limits,mini:true).frame(width:w*0.33,height:h*0.73)
                    VStack(spacing:1) {
                        Text("Focus Zone").font(.system(size:12,weight:.medium,design:.monospaced)).foregroundStyle(ice)
                        Text(label).font(.system(size:s.limits == nil ? 13 : min(29,h*0.33),weight:.bold)).minimumScaleFactor(0.58)
                    }.frame(maxWidth:.infinity)
                }.padding(.horizontal,4)
            } else if narrow {
                if h >= 30 && s.limits != nil {
                    HStack(spacing:1) {
                        Image(systemName:"camera.fill").font(.system(size:9))
                        stacked(s,size:10)
                    }.padding(.horizontal,2)
                } else if let l = s.limits {
                    ZStack {
                        Scene(limits:l,mini:true).frame(width:w-6,height:h-6)
                    }
                } else {
                    Image(systemName:"camera.viewfinder").font(.system(size:h*0.63))
                }
            } else {
                VStack(spacing:1) {
                    if full { Text("Focus Zone").font(.system(size:11,weight:.medium)).foregroundStyle(ice) }
                    Scene(limits:s.limits,mini:true).frame(height:h*0.37)
                    Text(label).font(.system(size:full ? 16 : 13,weight:.bold).width(label.count > 11 ? .compressed : .standard)).minimumScaleFactor(0.63)
                }.padding(.horizontal,4)
            }
        }.lineLimit(1).foregroundStyle(.white)
        .frame(width:w,height:h).background(GridPaper()).clipShape(corner)
        .overlay(corner.strokeBorder(c.isPopupOpen ? mint : c.isHovered ? .white : ice.opacity(0.45),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 1))
        .brightness(c.isPressed ? -0.15 : 0)
        .tileValue(s.limits?.range ?? s.status)
        .task { if !c.isPreview { await lib.load() } }
    }
}
struct Sheet:View {
    let c:PopupContext
    @ObservedObject var lib = Library.shared
    var state:Snapshot { Snapshot(lib,c.isPreview,c.previewState,c.previewExample) }
    func binding<T>(_ key:WritableKeyPath<Lens,T>) -> Binding<T> {
        Binding(get:{state.book.draft[keyPath:key]},set:{ value in
            var b = state.book
            b.draft[keyPath:key] = value
            lib.commit(b)
        })
    }
    func field(_ name:String,_ key:WritableKeyPath<Lens,String>,_ hint:String)->some View {
        VStack(alignment:.leading,spacing:5) {
            Text(name).foregroundStyle(ice)
            TextField(hint,text:binding(key)).textFieldStyle(.plain)
                .font(.system(size:17,weight:.medium,design:.monospaced))
                .padding(8).background(paper,in:RoundedRectangle(cornerRadius:6))
                .overlay(RoundedRectangle(cornerRadius:6).stroke(ice.opacity(0.5)))
        }
    }
    var body:some View {
        let s = state, b = s.book, l = s.limits
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Image(systemName:"camera.viewfinder").foregroundStyle(mint)
                Text("Focus Zone").font(.title2.bold())
                Spacer()
                Text("SIDE VIEW   /   LOG SCALE").font(.system(size:11,design:.monospaced)).foregroundStyle(ice)
            }
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text("Sharp range").foregroundStyle(mint)
                    Text(l?.range ?? (s.ready ? "Set up your lens" : s.failed ? "Setups unavailable" : "Loading setups"))
                        .font(.system(size:l == nil ? 17 : 25,weight:.bold)).lineLimit(1).minimumScaleFactor(0.65)
                }
                Spacer()
                if let l {
                    VStack(alignment:.trailing,spacing:3) {
                        Text("Hyperfocal").foregroundStyle(ice)
                        Text(metres(l.h)).font(.title3.bold())
                    }
                }
            }.frame(height:50)
            Scene(limits:l,mini:false).frame(height:144)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { v in
                    guard s.ready else { return }
                    let d = Scale.distance((v.location.x-68)/(c.size.width-120))
                    let f = Lens.number(b.draft.focal) ?? 0
                    binding(\.distance).wrappedValue = decimal(max(min(f,2000)/1000+(d < 1 ? 0.001 : 0.01),d),d < 1 ? 3 : 2)
                })
            if s.ready {
                Text(b.draft.issue ?? "Drag to focus   ·   Person at 3 m   ·   Mountains at 1 km   ·   ∞ Infinity")
                    .foregroundStyle(b.draft.issue == nil ? ice : gold).font(.system(size:12))
                Picker("Sensor",selection:binding(\.sensor)) {
                    ForEach(Sensor.allCases,id:\.self) { sensor in Text(sensor.rawValue).tag(sensor) }
                }.pickerStyle(.segmented).labelsHidden()
                HStack(spacing:12) {
                    field("Focal length (mm)",\.focal,"mm")
                    field("Aperture (f/)",\.stop,"f-number")
                    field("Focus distance (m)",\.distance,"m")
                }
                Divider()
                HStack {
                    Text("Saved setups").font(.headline)
                    Spacer()
                    Button("Save setup") {
                        var next = b
                        next.saved.insert(b.draft,at:0)
                        lib.commit(next)
                    }.disabled(l == nil || b.saved.contains(b.draft)).buttonStyle(.borderedProminent)
                }
                if s.failed {
                    HStack { Text("Changes unsaved").foregroundStyle(gold); Button("Retry") { lib.commit(b) } }
                } else if b.saved.isEmpty {
                    Text("Save a setup here to use it again.").foregroundStyle(ice)
                } else {
                    ScrollView {
                        LazyVStack(spacing:4) {
                            ForEach(Array(b.saved.enumerated()),id:\.offset) { index,lens in
                                HStack {
                                    Button {
                                        var next = b
                                        next.draft = lens
                                        lib.commit(next)
                                    } label: {
                                        HStack {
                                            Image(systemName:b.draft == lens ? "checkmark.circle.fill" : "circle").foregroundStyle(mint)
                                            Text(lens.title).multilineTextAlignment(.leading)
                                            Spacer()
                                        }.contentShape(Rectangle())
                                    }.buttonStyle(.plain)
                                    Button {
                                        var next = b
                                        guard next.saved.indices.contains(index) else { return }
                                        next.saved.remove(at:index)
                                        lib.commit(next)
                                    } label: { Image(systemName:"trash").frame(width:24,height:22) }.buttonStyle(.plain).help("Remove setup")
                                }
                            }
                        }
                    }
                }
            } else if s.failed {
                Text("Couldn’t read local settings. Your saved data is unchanged.")
                Button("Retry") { Task { await lib.load() } }
            } else { Text("Reading local settings…").foregroundStyle(ice) }
            Spacer(minLength:0)
        }.font(.system(size:13)).monospacedDigit().foregroundStyle(.white)
        .padding(18).frame(width:c.size.width,height:c.size.height,alignment:.topLeading)
        .background(GridPaper()).environment(\.colorScheme,.dark)
        .task { if !c.isPreview { await lib.load() } }
    }
}
