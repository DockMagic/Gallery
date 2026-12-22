import DockMagicKit
import SwiftUI

struct SandRake: DockWidget {
    let id = "sand-rake"
    let name = "Sand Rake"
    let symbol = "water.waves"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var popupSizing: PopupSizing {
        let size = CGSize(width:624,height:548)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Favorites","Stones","Sweep","Raking"] }
    func studio(_ preview: Bool, _ state: PreviewState?, _ example: String?) -> Studio {
        if !preview { return .live }
        if state == .loading { return .loading }
        if state == .empty { return .empty }
        return example == "Favorites" ? .shelf : .sample
    }
    func tile(_ c: TileContext) -> some View {
        GardenTile(c:c,model:studio(c.isPreview,c.previewState,c.previewExample))
    }
    func popup(_ c: PopupContext) -> some View {
        Workbench(c:c,model:studio(c.isPreview,c.previewState,c.previewExample))
    }
}

extension Color {
    static let amber = Color(red:0.93,green:0.77,blue:0.54)
    static let parchment = Color(red:0.97,green:0.93,blue:0.86)
    static let muted = Color(red:0.76,green:0.72,blue:0.65)
    static let charcoal = Color(red:0.14,green:0.13,blue:0.115)
}

struct Tray<Content: View>: View {
    var rim: Double
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .clipShape(RoundedRectangle(cornerRadius:rim*1.2))
            .overlay(RoundedRectangle(cornerRadius:rim*1.2).strokeBorder(Color.black.opacity(0.26),lineWidth:rim*0.24))
            .padding(rim)
            .background(LinearGradient(colors:[Color(red:0.72,green:0.50,blue:0.32),
                                               Color(red:0.39,green:0.23,blue:0.14),
                                               Color(red:0.59,green:0.39,blue:0.23)],
                                       startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius:rim*2.2).strokeBorder(.white.opacity(0.28),lineWidth:0.65))
            .clipShape(RoundedRectangle(cornerRadius:rim*2.2))
    }
}

struct GardenTile: View {
    let c: TileContext
    @ObservedObject var model: Studio
    var body: some View {
        let w = min(c.size.width-4,(c.size.height-4)*1.5)
        let rim = max(1.25,w*0.035)
        let side = w-2*rim
        Tray(rim:rim) {
            ZStack {
                LayerImage(Drawing.bed)
                LayerImage(model.marks).contrast(1.5)
                Rocks(stones:model.state.garden.stones)
                if model.state.garden == Garden() {
                    RakeIcon(teeth:5)
                        .stroke(Color(red:0.31,green:0.19,blue:0.11),style:StrokeStyle(lineWidth:max(1.25,w*0.037),lineCap:.round,lineJoin:.round))
                        .frame(width:w*0.404,height:w*0.404).rotationEffect(.degrees(42))
                }
            }
            .frame(width:side,height:side*2/3)
        }
        .overlay(RoundedRectangle(cornerRadius:rim*2.2).strokeBorder(c.isPopupOpen ? Color.amber : .white.opacity(c.isHovered ? 0.9 : 0),lineWidth:c.isPopupOpen ? 2 : 1))
        .brightness(c.isPressed ? -0.14 : c.isHovered ? 0.07 : 0)
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .frame(width:c.size.width,height:c.size.height)
        .tileValue(model.ready ? "Current garden" : model.failed ? "Open to retry" : "Opening garden")
    }
}

struct RakeIcon: Shape {
    var teeth: Int
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height, mid = rect.midX
        p.move(to:CGPoint(x:mid,y:0.08*h))
        p.addLine(to:CGPoint(x:mid,y:0.57*h))
        let span = w*Double(teeth-1)*0.095
        p.move(to:CGPoint(x:mid-span-0.06*w,y:0.57*h))
        p.addLine(to:CGPoint(x:mid+span+0.06*w,y:0.57*h))
        for i in 0..<teeth {
            let x = mid-span+Double(i)*w*0.19
            p.move(to:CGPoint(x:x,y:0.57*h))
            p.addLine(to:CGPoint(x:x,y:0.91*h))
        }
        return p
    }
}
struct ControlStyle: ButtonStyle {
    var active = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:13,weight:.medium))
            .foregroundStyle(active ? Color.charcoal : Color.parchment)
            .padding(.horizontal,12).frame(height:34)
            .background(active ? Color.amber : Color.white.opacity(0.065),in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(.white.opacity(0.08)))
            .opacity(enabled ? (configuration.isPressed ? 0.65 : 1) : 0.52)
            .contentShape(Rectangle())
    }
}

struct Workbench: View {
    let c: PopupContext
    @ObservedObject var model: Studio
    @State private var shelf = false
    @State private var sweep: CGImage?
    @State private var progress = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var showShelf: Bool { shelf || c.previewExample == "Favorites" }
    var tool: Int { c.previewExample == "Stones" ? 0 : model.state.tool }
    var hint: String {
        if model.failed { return "Couldn’t open your garden." }
        if !model.ready { return "Opening your garden" }
        if !model.message.isEmpty { return model.message }
        if showShelf { return "Choose a garden to restore it. You can undo the change." }
        if tool == 0 {
            return model.state.garden.stones.count == 5 ? "Five stones placed. Drag to move one or click it to remove it." : "Click sand to place a stone. Drag to move it or click it to remove it."
        }
        return "Drag through the sand to rake. Drag a stone to move it."
    }

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                Text("Sand Rake").font(.system(size:25,weight:.medium,design:.serif))
                    .foregroundStyle(Color.parchment)
                Spacer()
                Button { shelf.toggle(); model.message = "" } label: {
                    Label(showShelf ? "Back to garden" : "Favorites",systemImage:showShelf ? "arrow.left" : "star")
                }
                .buttonStyle(ControlStyle(active:showShelf))
                Button { model.export() } label: {
                    Label(model.exporting ? "Saving picture" : "Save picture",systemImage:"square.and.arrow.down")
                }
                .disabled(model.exporting)
            }
            .frame(height:34).padding(.bottom,14)
            .disabled(!model.ready || sweep != nil)
            Group {
                if showShelf {
                    Favorites(model:model,close:{ shelf = false })
                } else {
                    Tray(rim:6) {
                        SandCanvas(model:model,tool:tool,sweep:c.previewExample == "Sweep" ? model.marks : sweep,progress:c.previewExample == "Sweep" ? 0.5 : progress,demonstrating:c.previewExample == "Raking")
                            .frame(width:576,height:384)
                            .allowsHitTesting(model.ready && sweep == nil)
                    }
                    .shadow(color:.black.opacity(0.32),radius:5,y:3)
                }
            }
            .frame(width:588,height:396)
            HStack(spacing:6) {
                if showShelf {
                    let saved = model.state.favorites.contains(model.state.garden)
                    let full = model.state.favorites.count == 4
                    Button { model.keep() } label: {
                        Label(saved ? "Already in favorites" : full ? "Remove a favorite to make room" : "Keep current garden",systemImage:saved ? "star.fill" : "star")
                    }.buttonStyle(ControlStyle(active:!saved && !full)).disabled(saved || full)
                } else {
                    ForEach([1,3,5,0],id:\.self) { n in
                        Button { model.select(n) } label: {
                            HStack(spacing:6) {
                                if n == 0 {
                                    Image(systemName:"circle.hexagongrid.fill")
                                } else {
                                    RakeIcon(teeth:n)
                                        .stroke(style:StrokeStyle(lineWidth:1.55,lineCap:.round,lineJoin:.round))
                                        .frame(width:18,height:18)
                                }
                                Text(n == 0 ? "Stones" : n == 1 ? "1 tooth" : "\(n) teeth")
                            }
                        }.buttonStyle(ControlStyle(active:n == tool))
                    }
                    Spacer()
                    Button { model.undo() } label: {
                        Image(systemName:"arrow.uturn.backward").frame(width:13)
                    }.help("Undo").accessibilityLabel("Undo").keyboardShortcut("z")
                        .disabled(model.undoStack.isEmpty)
                    Button { smooth() } label: {
                        Label("Smooth",systemImage:"wind")
                    }.disabled(model.state.garden.strokes.isEmpty)
                }
            }.frame(height:34).padding(.top,16)
                .disabled(!model.ready || sweep != nil)
            HStack(spacing:8) {
                Text(hint).font(.system(size:12)).foregroundStyle(Color.muted)
                if model.failed || model.message.hasPrefix("Couldn’t save changes") {
                    Button("Retry") {
                        if model.failed { Task { await model.load() } }
                        else { model.message = ""; model.save() }
                    }.buttonStyle(.plain).foregroundStyle(Color.amber)
                }
            }.frame(height:22).padding(.top,5)
        }
        .padding(.horizontal,18)
        .frame(width:c.size.width,height:c.size.height)
        .background(LinearGradient(colors:[Color(red:0.185,green:0.165,blue:0.14),.charcoal],startPoint:.top,endPoint:.bottom))
        .buttonStyle(ControlStyle())
    }

    func smooth() {
        var next = model.state.garden
        next.strokes.removeAll()
        if !reduceMotion {
            sweep = model.marks
            progress = 0
        }
        model.update(next)
        if sweep != nil {
            Task { @MainActor in
                try? await Task.sleep(for:.milliseconds(25))
                withAnimation(.easeInOut(duration:0.92),completionCriteria:.removed) {
                    progress = 1
                } completion: {
                    sweep = nil
                    progress = 0
                }
            }
        }
    }
}

struct Favorites: View {
    @ObservedObject var model: Studio
    var close: () -> Void
    @State private var removal: Int?
    var body: some View {
        VStack(spacing:12) {
            if model.state.favorites.isEmpty {
                Image(systemName:"star").font(.system(size:32)).foregroundStyle(Color.amber)
                Text("Keep up to four gardens").font(.system(size:18,weight:.medium))
                Text("Save your current garden below to return to it later.").foregroundStyle(Color.muted)
            } else {
                LazyVGrid(columns:[GridItem(.fixed(250)),GridItem(.fixed(250))],spacing:10) {
                    ForEach(model.state.favorites.indices,id:\.self) { i in
                        let g = model.state.favorites[i]
                        VStack(spacing:2) {
                            Button { model.update(g); close() } label: {
                                LayerImage(Drawing.picture(g,scale:0.75)).frame(width:222,height:148).clipShape(RoundedRectangle(cornerRadius:9))
                            }.buttonStyle(.plain).accessibilityLabel("Restore garden \(i+1)")
                            HStack {
                                if removal == i {
                                    Button("Cancel") { removal = nil }
                                    Spacer()
                                    Button("Remove favorite") { removal = nil; model.forget(i) }.foregroundStyle(Color.amber)
                                } else {
                                    Text("Garden \(i+1)")
                                    Spacer()
                                    Button { removal = i } label: { Image(systemName:"trash").frame(width:26,height:26) }.accessibilityLabel("Remove garden \(i+1)")
                                }
                            }.buttonStyle(.plain).frame(width:216,height:28)
                        }
                    }
                }
            }
        }.foregroundStyle(Color.parchment).font(.system(size:13))
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Color.black.opacity(0.13),in:RoundedRectangle(cornerRadius:14))
    }
}
