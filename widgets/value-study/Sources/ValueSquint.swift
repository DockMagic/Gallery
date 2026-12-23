import DockMagicKit
import SwiftUI

struct ValueSquint: DockWidget {
    let id = "value-squint"
    let name = "Value Squint"
    let symbol = "photo"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 632, height: 608), min: CGSize(width: 536, height: 544),
                    max: CGSize(width: 720, height: 700))
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Five values","Original"] }
    func tile(_ c: TileContext) -> some View {
        TileFace(c:c)
    }
    func popup(_ c: PopupContext) -> some View {
        PopupFace(c:c)
    }
}

private struct Soften: ViewModifier {
    var amount: CGFloat
    func body(content: Content) -> some View {
        content.blur(radius:amount)
    }
}
struct PrintView: View {
    let study: Study
    var original = false
    var small = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let image = original ? study.photo.image : study.image
        let dissolve = AnyTransition.modifier(active:Soften(amount:small ? 2.5 : 10),identity:Soften(amount:0)).combined(with:.opacity)
        ZStack {
            Image(decorative:image,scale:1)
                .resizable().interpolation(.high)
                .scaleEffect(x:original && study.settings.flipped ? -1 : 1,y:1)
                .id(study.settings.count)
                .transition(reduce ? .identity : dissolve)
        }
        .animation(reduce ? nil : .easeInOut(duration:0.42),value:study.settings.count)
        .clipped()
    }
}

struct ValueTile: View {
    let c: TileContext
    @ObservedObject var model: Studio
    var body: some View {
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let tiny = c.tier == .glyph
        let stacked = side && !tiny && h >= 39 && w >= 58
        let row = !side && c.tier == .full && w >= 95 && h >= 51
        let full = c.tier == .full
        let pad = max(3,min(10,min(w,h)*0.113))
        let clip = min(w*0.38,h*0.39)
        let label = model.study.map { "\($0.settings.count) values" } ?? (model.busy != nil ? "Loading" : model.problem != nil ? "Retry" : "Photo")
        ZStack(alignment:.top) {
            Easel(small:true)
            Group {
                if row {
                    HStack(spacing:5) {
                        picture
                        VStack(spacing:0) {
                            if let study = model.study {
                                Text("\(study.settings.count)")
                                    .font(.system(size:min(h*0.35,36),weight:.bold,design:.serif))
                                Text("values").font(.system(size:min(max(h*0.185,10),17,max(10,w*0.09)),weight:.bold,design:.serif))
                                if h >= 70 {
                                    ScaleStrip(count:study.settings.count).frame(height:min(9,h*0.08)).padding(.top,4)
                                }
                            } else {
                                Text(model.problem != nil ? "Retry" : model.busy != nil ? "Wait" : "Open")
                                if model.problem == nil && model.busy == nil { Text("photo") }
                            }
                        }
                        .font(.system(size:min(14,max(10,h*0.19),max(10,w*0.09)),weight:.bold,design:.serif))
                        .frame(width:max(35,w*0.325))
                    }
                } else if stacked {
                    VStack(spacing:1) {
                        picture
                        Text(label).minimumScaleFactor(0.9).font(.system(size:full ? min(15,w*0.16) : min(max(w*0.16,10),12),weight:.bold,design:.serif))
                    }
                } else { picture }
            }
            .padding(.horizontal,pad).padding(.bottom,pad).padding(.top,max(pad,clip*0.51))
            .foregroundStyle(Color.ink)
            Clip().frame(width:clip)
        }
        .frame(width:w,height:h)
        .overlay(RoundedRectangle(cornerRadius:min(w,h)*0.1).strokeBorder(c.isPopupOpen ? Color.paper : c.isHovered ? Color(pigment:0xffd276) : .clear,lineWidth:c.isPopupOpen ? 2.4 : 1.5))
        .brightness(c.isPressed ? -0.12 : c.isHovered ? 0.055 : 0)
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .tileValue(model.study == nil ? (model.problem ?? model.busy ?? "Choose a photo") : label)
        .onAppear { if !c.isPreview { model.start() } }
    }
    @ViewBuilder var picture: some View {
        GeometryReader { proxy in
            let s = proxy.size
            ZStack {
                if let study = model.study {
                    let a = CGFloat(study.photo.width)/CGFloat(study.photo.height)
                    PrintView(study:study,small:true)
                        .frame(width:min(s.width,s.height*a),height:min(s.height,s.width/a))
                } else {
                    BlankSheet()
                }
            }
            .frame(width:s.width,height:s.height)
            .overlay(alignment:.bottomTrailing) {
                if model.problem != nil || model.busy != nil {
                    Image(systemName:model.problem != nil ? "exclamationmark.triangle.fill" : "hourglass")
                        .font(.system(size:10,weight:.bold)).foregroundStyle(Color.rust)
                        .padding(1).background(Color.paper,in:Circle())
                }
            }
        }
    }
}

private struct TileFace: View {
    let c: TileContext
    var body: some View { ValueTile(c:c, model:Studio.model(c.isPreview,c.previewState,c.previewExample)) }
}

private struct PopupFace: View {
    let c: PopupContext
    var body: some View { StudioPopup(c:c, model:Studio.model(c.isPreview,c.previewState,c.previewExample)) }
}
