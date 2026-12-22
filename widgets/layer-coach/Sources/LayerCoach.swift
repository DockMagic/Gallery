import DockMagicKit
import SwiftUI

struct LayerCoach: DockWidget {
    let id = "layer-coach"
    let name = "Layer Coach"
    let symbol = "tshirt.fill"
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var refreshInterval:TimeInterval? { 3600 }
    var previewExamples:[String] { ["Freezing"] }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:414,height:420)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View { CoachTile(c:c) }
    func popup(_ c:PopupContext)->some View { CoachPopup(c:c) }
}
struct CoachTile:View {
    let c:TileContext
    @ObservedObject var m = Coach.shared
    var body:some View {
        let data = c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? nil : c.previewExample == "Freezing" ? Snapshot.frost : Snapshot.demo) : m.prefs.data
        let h = c.size.height, w = c.size.width
        let stale = c.isPreview ? c.previewState == .failed : m.failed || data?.stale(at:Date()) == true
        let loading = c.isPreview ? c.previewState == .loading : !m.ready || m.busy
        let card = RoundedRectangle(cornerRadius:h*0.2,style:.continuous)
        HStack(spacing:0) {
            if let data {
                if c.tier != .glyph || w > h*1.65 {
                    Figure(look:data.now.outfit(c.isPreview ? 0 : m.prefs.bias),animate:!c.isPreview)
                        .frame(width:min(w*0.46,h*0.67),height:h*0.92)
                }
                VStack(spacing:0) {
                    Text(data.now.degrees).font(.system(size:h*0.47,weight:.black,design:.rounded))
                    if stale && c.tier != .glyph { Text("OLD").font(.system(size:h*0.21,weight:.bold)).foregroundStyle(coral) }
                }.minimumScaleFactor(0.45).lineLimit(1).frame(maxWidth:.infinity)
            } else {
                Image(systemName:loading ? "ellipsis" : stale ? "cloud.slash.fill" : "mappin.and.ellipse").font(.system(size:h*0.44,weight:.bold))
                if !loading && c.tier != .glyph {
                    Text(stale ? "Retry" : "City").font(.system(size:h*0.32,weight:.bold,design:.rounded)).minimumScaleFactor(0.6).padding(.leading,3)
                }
            }
        }
        .foregroundStyle(stale && c.tier == .glyph ? coral : ink)
        .padding(.horizontal,4).frame(width:w,height:h)
        .background(card.fill(c.isPressed ? gold : c.isPopupOpen ? Color(0xB8DECD) : c.isHovered ? Color(0xFFE4A1) : paper))
        .overlay(card.strokeBorder(c.isPopupOpen ? sea : ink.opacity(0.16),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.93 : 1)
        .tileValue(data.map{"\($0.now.degrees) Celsius, \($0.now.outfit(m.prefs.bias).label)"} ?? "Open for city settings")
        .dmRefresh { if !c.isPreview { await m.start() } }
    }
}

struct CoachPopup:View {
    let c:PopupContext
    @ObservedObject var m = Coach.shared
    @State private var editing = false
    @State private var demoBias = 0.0
    var bias:Binding<Double> { c.isPreview ? $demoBias : $m.prefs.bias }
    var body:some View {
        let data = c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? nil : c.previewExample == "Freezing" ? Snapshot.frost : Snapshot.demo) : m.prefs.data
        let city = c.isPreview ? data?.city : m.prefs.city
        let loading = c.isPreview ? c.previewState == .loading : !m.ready || m.busy
        let failed = c.isPreview ? c.previewState == .failed : m.failed
        VStack(spacing:12) {
            HStack {
                Text("Layer Coach").font(.system(size:24,weight:.black,design:.serif))
                Spacer()
                if let city {
                    Button { editing.toggle(); m.message = ""; m.choices = [] } label:{
                        Label(editing ? "Cancel" : city.name,systemImage:editing ? "xmark" : "mappin.and.ellipse")
                            .lineLimit(1).frame(maxWidth:190,alignment:.trailing).frame(height:26)
                    }.foregroundStyle(sea).disabled(loading)
                }
            }
            if editing || (city == nil && !loading) {
                setup
            } else if let data {
                let old = failed || (!c.isPreview && data.stale(at:Date()))
                HStack {
                    Text(old ? "Saved · \(data.time.prefix(10)) · \(data.time.suffix(5))" : "Now  \(data.now.degrees)C  ·  Feels like \(Int(data.now.feels.rounded()))°C")
                    Spacer()
                    if old {
                        Button(loading ? "Updating…" : "Retry") { Task { await m.refresh() } }.disabled(loading)
                    } else { Text("\(data.time.suffix(5)) local") }
                }.font(.system(size:13,weight:.semibold)).foregroundStyle(old ? coral : sea)
                HStack(spacing:10) {
                    ForEach(0..<3,id:\.self) { i in
                        swatch(data.slots[i],i)
                    }
                }.padding(.top,6)
                Text(data.tip(bias.wrappedValue)).font(.system(size:16,weight:.bold,design:.serif))
                    .lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth:.infinity).padding(.vertical,8)
                    .background(Color(0xFFDA80).rotationEffect(.degrees(-0.6)))
                HStack {
                    Text("I run cold")
                    Slider(value:bias,in:-1...1,step:0.2).tint(sea).accessibilityLabel("Comfort")
                    Text("I run hot")
                }.font(.system(size:13,weight:.bold))
            } else {
                Spacer()
                if failed && !loading {
                    Text("Weather unavailable. Check network access.")
                    Button("Try again") { Task { await m.refresh() } }.foregroundStyle(sea)
                } else { Text("Gathering your layers…") }
                Spacer()
            }
            
        }
        .buttonStyle(.plain).font(.system(size:14,weight:.semibold,design:.rounded))
        .foregroundStyle(ink).padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
        .overlay(alignment:.bottom) { if m.saveError { Text("Changes couldn’t be saved.").font(.caption).foregroundStyle(coral) } }
        .background(paper).environment(\.colorScheme,.light)
    }
    func swatch(_ r:Reading,_ i:Int)->some View {
        let look = r.outfit(bias.wrappedValue)
        return VStack(spacing:3) {
            Text(["Morning","Afternoon","Evening"][i]).font(.system(size:15,weight:.bold,design:.serif))
            Text(["8 AM","2 PM","7 PM"][i]).font(.system(size:11,weight:.bold)).opacity(0.75)
            Figure(look:look,delay:Double(i)*0.07,animate:!c.isPreview).frame(height:110)
            Text(r.degrees+"C").font(.system(size:21,weight:.black,design:.rounded))
            Text(look.label).font(.system(size:12,weight:.semibold))
        }.padding(.vertical,11).frame(maxWidth:.infinity)
        .background(Color([0xBEDFD4,0xFFD29B,0xCDCBE4][i]).shadow(color:.black.opacity(0.21),radius:1,x:2,y:3))
        .overlay(alignment:.top) {
            Rectangle().fill(Color(0xD5BD86).opacity(0.62)).frame(width:44,height:13).rotationEffect(.degrees(i==1 ? 5 : -6)).offset(y:-7)
        }.rotationEffect(.degrees([-1.7,1.1,-0.8][i]))
    }
    var setup:some View {
        VStack(spacing:10) {
            if m.choices.isEmpty {
                Figure(look:Snapshot.demo.now.outfit(0),animate:!c.isPreview).frame(height:122)
                Text("Where are you dressing for?").font(.system(size:19,weight:.bold,design:.serif))
                Text("Choose a city once to get local outfits.").font(.system(size:13))
            }
            HStack {
                TextField("City name",text:$m.prefs.draft).textFieldStyle(.plain).padding(10).background(.white.opacity(0.8))
                    .onSubmit { if valid { m.search() } }
                    .onChange(of:m.prefs.draft) { _,_ in m.choices = []; m.message = "" }
                Button(m.searching ? "Finding…" : "Find") { m.search() }.padding(10).background(sea).foregroundStyle(.white).disabled(!valid)
            }
            Text(m.message).foregroundStyle(coral)
            ForEach(m.choices) { city in
                Button { m.choose(city); editing = false } label:{
                    HStack { Text(city.label).lineLimit(1); Spacer(); Image(systemName:"chevron.right") }.frame(height:30).contentShape(Rectangle())
                }.disabled(m.busy)
            }
        }.frame(maxHeight:.infinity)
    }
    var valid:Bool { !m.searching && m.prefs.draft.trimmingCharacters(in:.whitespacesAndNewlines).count >= 2 }
}
