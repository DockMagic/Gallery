import DockMagicKit
import SwiftUI

struct PlugTypes: DockWidget {
    let id = "plug-types"
    let name = "Plug Types"
    let symbol = "powerplug"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.failed,.loading] }
    var previewExamples: [String] { ["Fits","Countries","British","Australian","Italy","Grounded"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:420,height:560)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { PlugTile(c:c) }
    func popup(_ c: PopupContext) -> some View { TripPanel(c:c) }
}

struct PlugTile: View {
    let c: TileContext
    @ObservedObject var store = TripStore.shared
    var body: some View {
        let (t,p) = store.display(c.isPreview,c.previewState,c.previewExample)
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let small = c.tier == .glyph
        let stacked = side || w < 68
        let d = stacked ? min(w*0.65,h*(small ? 0.40 : 0.45)) : h*0.8
        let active = t.ready && p == .live
        let value = p == .loading ? "Wait" : p == .failed ? "Retry" : p == .unsaved ? "Save" : !t.ready ? (w < 40 ? "Start" : "Set up") : t.fits ? "Fits" : (w < 57 ? "No fit" : "Adapter")
        let accent = active ? (t.fits ? mint : amber) : cream
        let details = active && (c.tier == .full || (!stacked && w >= 94 && h >= 34))
        let title = details ? "\(t.target?.shortName ?? "") · \(t.socket ?? "") · \(t.target?.volts ?? 0) V" : "Plug Types"
        let font = small ? 10.5 : c.tier == .compact ? 13.0 : min(stacked ? w*0.21 : 23,h*0.32)
        let layout = stacked ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:w >= 130 ? 9 : 3))
        ZStack {
            Wall(row:h*0.49)
            layout {
                Plate(type:t.socket ?? "",side:d)
                    .overlay {
                        if t.socket == nil { Image(systemName:"powerplug.fill").font(.system(size:d*0.56)).foregroundStyle(ink) }
                    }
                VStack(spacing:0) {
                    if details || (!active && h >= 39 && !stacked) {
                        Text(details && !stacked && w < 125 ? "\(t.target?.shortName ?? "") · \(t.socket ?? "")" : title).font(.system(size:min(15,max(10,h*0.15)),weight:.semibold))
                    }
                    Text(value).font(.system(size:active ? font : min(font,14),weight:.bold,design:.rounded)).foregroundStyle(accent)
                }.lineLimit(1).minimumScaleFactor(0.8)
                
                .padding(.horizontal,stacked ? 2 : 4).padding(.vertical,h < 38 || stacked ? 0 : 2)
                .background(ink.opacity(0.97),in:RoundedRectangle(cornerRadius:5))
            }.padding(.horizontal,stacked ? 0 : 5)
        }.foregroundStyle(cream)
        .clipShape(RoundedRectangle(cornerRadius:7))
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(c.isPopupOpen ? amber : .white.opacity(c.isHovered ? 0.95 : 0.26),lineWidth:c.isPopupOpen || c.isHovered ? 2 : 1))
        .brightness(c.isPressed ? -0.2 : c.isHovered ? 0.08 : 0)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue(active ? (t.fits ? "Plug fits" : "Pack an adapter") : value)
    }
}

struct TripPanel: View {
    let c: PopupContext
    @ObservedObject var store = TripStore.shared
    @State private var pickingHome: Bool?
    func edit(_ change:(inout Trip)->Void) {
        guard !c.isPreview else { return }
        var t = store.trip
        change(&t)
        t.normalize()
        store.update(t)
    }
    var body: some View {
        let (t,p) = store.display(c.isPreview,c.previewState,c.previewExample)
        ZStack {
            Wall()
            if let home = pickingHome ?? (c.previewExample == "Countries" ? false : nil) {
                chooser(home)
            } else if p == .loading || p == .failed {
                VStack(spacing:16) {
                    Plate(type:"",side:100).overlay(Image(systemName:"powerplug.fill").font(.largeTitle).foregroundStyle(ink))
                    Text(p == .failed ? "Couldn’t read saved choices" : "Reading saved choices").padding().background(ink,in:Capsule())
                    if p == .failed {
                        Button("Try again") { Task { await store.load() } }.padding(10).background(cream,in:Capsule()).foregroundStyle(ink)
                    }
                }
            } else {
                VStack(spacing:0) {
                    HStack {
                        Text("Plug Types").font(.system(size:18,weight:.bold))
                        Spacer()
                        if p == .unsaved {
                            Button("Unsaved · Retry") { store.update(t) }.foregroundStyle(amber)
                        } else {
                            Text(t.socket.map { "SOCKET  ·  TYPE "+$0+($0 == "L" ? "  ·  10 A" : "") } ?? "TRAVEL GUIDE").font(.system(size:11,weight:.bold)).tracking(1.3)
                        }
                    }.padding(.horizontal,18).frame(height:42).background(ink)
                    Demonstration(trip:t,preview:c.isPreview)
                    Text(!t.ready ? "Choose home and destination" : t.fits ? "Your plug fits" : "Pack a Type "+(t.socket ?? "")+" adapter")
                        .font(.system(size:20,weight:.bold,design:.rounded)).foregroundStyle(t.ready ? t.fits ? mint : amber : cream)
                        .padding(.horizontal,18).frame(height:36).background(ink,in:Capsule())
                    HStack(spacing:10) {
                        country(t,true)
                        country(t,false)
                    }.padding(.vertical,12)
                    VStack(alignment:.leading,spacing:4) {
                        Text(t.warning ?? "Select countries above, then match the letters to your plug and outlet.").font(.system(size:14,weight:.semibold))
                        Text("Adapters don’t convert voltage or frequency. Outlets vary. Verify grounding and ratings.").font(.system(size:12)).foregroundStyle(cream.opacity(0.86))
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,13).frame(height:88).background(ink,in:RoundedRectangle(cornerRadius:11))
                    Spacer()
                    VStack(alignment:.leading,spacing:7) {
                        HStack {
                            Text("Adapters I own").font(.system(size:15,weight:.bold))
                            Spacer()
                            Text(t.owned.isEmpty ? "Tap to mark outlet types" : t.owned.contains(t.socket ?? "") ? "Destination type owned" : "\(t.owned.count) marked").font(.system(size:12))
                        }
                        HStack(spacing:4) {
                            ForEach(Country.letters,id:\.self) { l in
                                chip(l,t.owned.contains(l)) { edit { $0.toggle(l) } }
                            }
                        }
                    }.padding(12).foregroundStyle(ink).background(cream,in:RoundedRectangle(cornerRadius:11)).shadow(radius:3,y:2)
                }.padding(.horizontal,14).padding(.bottom,14)
            }
        }.foregroundStyle(cream).buttonStyle(.plain)
    }

    func chip(_ l:String,_ on:Bool,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Text(l).font(.system(size:14,weight:.bold)).frame(maxWidth:.infinity).frame(height:26)
                .foregroundStyle(on ? cream : ink)
                .background(on ? ink : ink.opacity(0.11),in:RoundedRectangle(cornerRadius:6))
                .overlay(alignment:.bottom) { if on { Capsule().fill(amber).frame(width:14,height:3) } }
        }.accessibilityValue(on ? "Selected" : "Unselected")
    }

    func country(_ t:Trip,_ home:Bool) -> some View {
        let item = home ? t.origin : t.target
        return VStack(alignment:.leading,spacing:5) {
            Button { pickingHome = home } label: {
                VStack(alignment:.leading,spacing:3) {
                    HStack {
                        Text(home ? "HOME PLUG" : "DESTINATION").font(.system(size:11,weight:.bold)).tracking(1)
                        Spacer()
                        Image(systemName:"chevron.down").font(.caption.bold())
                    }
                    Text(item?.id ?? "Choose country").font(.system(size:16,weight:.bold)).lineLimit(1).minimumScaleFactor(0.78)
                    Text(item?.supply ?? "Voltage and frequency").font(.system(size:12))
                }.contentShape(Rectangle())
            }
            if let item {
                HStack {
                    ForEach(item.types,id:\.self) { l in
                        chip(l,l == (home ? t.plug : t.socket)) {
                            edit { if home { $0.plug = l; $0.socket = nil } else { $0.socket = l } }
                        }
                    }
                }
            } else {
                Text(home ? "Your plug" : "Wall socket").font(.caption).frame(height:26)
            }
        }.padding(11).foregroundStyle(ink)
        .background(LinearGradient(colors:[.white,cream],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:11)).shadow(radius:3,y:2)
    }

    func chooser(_ home:Bool) -> some View {
        VStack {
            HStack {
                Text(home ? "Home country" : "Destination").font(.headline)
                Spacer()
                Button("Cancel") { pickingHome = nil }.foregroundStyle(amber)
            }.padding().background(ink,in:RoundedRectangle(cornerRadius:10))
            ScrollView {
                LazyVStack(spacing:5) {
                    ForEach(Country.all) { item in
                        Button {
                            edit {
                                if home { $0.home = item.id; $0.plug = nil }
                                else { $0.destination = item.id }
                                $0.socket = nil
                            }
                            pickingHome = nil
                        } label: {
                            HStack {
                                Text(item.id).bold()
                                Spacer()
                                Text(item.types.joined(separator:" / ")).bold()
                                Text(item.supply).frame(width:110,alignment:.trailing)
                            }.font(.system(size:13)).padding(12).foregroundStyle(ink).background(cream,in:RoundedRectangle(cornerRadius:8))
                        }
                    }
                }
            }
        }.padding(14)
    }
}
