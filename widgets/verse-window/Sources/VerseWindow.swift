import SwiftUI
import DockMagicKit

struct VerseWindow: DockWidget {
    let id = "verse-window"
    let name = "Verse Window"
    let symbol = "moon.stars"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .wide }
    var refreshInterval: TimeInterval? { 86400 }
    var popupSizing: PopupSizing {
        PopupSizing(preferred:.init(width:460,height:520),min:.init(width:360,height:380),max:.init(width:560,height:620))
    }
    var previewExamples: [String] { ["Favourites","Long poem"] }
    var previewStates: [PreviewState] { [.empty,.failed,.loading] }
    func tile(_ c: TileContext) -> some View { WindowTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Reader(c:c) }
}

extension Color {
    static let ink = Color(red:0.105,green:0.10,blue:0.195)
    static let ivory = Color(red:1,green:0.946,blue:0.84)
    static let peach = Color(red:1,green:0.73,blue:0.62)
}

struct Dusk: View, Animatable {
    var part: CGFloat
    var animatableData: CGFloat {
        get { part }
        set { part = newValue }
    }
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height, u = min(w,h)
            func pt(_ x:CGFloat,_ y:CGFloat)->CGPoint { .init(x:x*w,y:y*h) }
            func wash(_ colors:[Color])->GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors), startPoint:.zero,endPoint:pt(0,1))
            }
            g.fill(Path(CGRect(origin:.zero,size:s)),with:wash([.ink,Color(red:0.49,green:0.39,blue:0.61),.peach,Color.purple]))
            for i in 0..<Int(w/4) {
                let r = CGFloat(i%4+1)*0.42
                g.fill(Path(ellipseIn:CGRect(x:CGFloat(i*71%113)/113*w,y:CGFloat(i*i*7%73)/130*h,width:r,height:r)),with:.color(.ivory.opacity(0.8)))
            }
            let moon = CGRect(x:w/2-u*0.123,y:h*0.32-u*0.123,width:u*0.246,height:u*0.246)
            g.fill(Path(ellipseIn:moon.insetBy(dx:-u*0.2,dy:-u*0.2)),with:.radialGradient(Gradient(colors:[.ivory.opacity(0.65),.clear]),center:pt(0.5,0.32),startRadius:0,endRadius:u*0.32))
            g.fill(Path(ellipseIn:moon),with:.color(.ivory))
            for (i,ys) in [[0.5,0.42,0.58,0.48,0.63,0.68,0.61,0.54,0.6,0.41,0.52],
                           [0.47,0.55,0.62,0.59,0.69,0.72,0.69,0.64,0.52,0.56,0.51],
                           [0.6,0.63,0.71,0.75,0.82,0.87,0.81,0.7,0.68,0.59,0.6]].enumerated() {
                var p = Path()
                p.move(to:pt(0,1))
                for (j,y) in ys.enumerated() { p.addLine(to:pt(CGFloat(j)/10,y)) }
                p.addLine(to:pt(1,1))
                g.fill(p,with:.color(.ink.opacity([0.35,0.58,1][i])))
            }
            for i in 0..<6 {
                let length = (0.13-CGFloat(i)*0.018)*w
                g.fill(Path(CGRect(x:(w-length)/2+sin(CGFloat(i)*4)*w*0.018,y:h*(0.73+CGFloat(i)*0.019),width:length,height:h*0.008)),with:.color(.peach.opacity(0.65)))
            }
            for _ in 0..<2 {
                for k in 0..<5 {
                    let a = (0.42-0.24*part)*(1-CGFloat(k)*0.16)
                    var p = Path()
                    p.move(to:.zero)
                    p.addLine(to:pt(a,0))
                    p.addQuadCurve(to:pt(a*0.32,0.64),control:pt(a*0.84,0.44))
                    p.addQuadCurve(to:pt(a*0.55,1),control:pt(a*0.5,0.8))
                    p.addLine(to:pt(0,1))
                    let c = Color(red:0.56,green:0.27,blue:0.42)
                    g.fill(p,with:wash(k%2 == 0 ? [c,.ink,c] : [.ink,c,.ink]))
                    if k == 0 { g.stroke(p,with:.color(.peach),lineWidth:u*0.018) }
                }
                g.translateBy(x:w,y:0)
                g.scaleBy(x:-1,y:1)
            }
        }
    }
}

struct WindowTile: View {
    let c: TileContext
    @ObservedObject var model = Library.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let h = c.size.height
        let glyph = c.tier == .glyph
        let word = c.isPreview ? Poem.shelf[c.previewExample == "Long poem" ? 1 : 0].opening : model.book.current.opening
        let shape = RoundedRectangle(cornerRadius:min(h,c.size.width)*0.19)
        VStack(spacing:0) {
            Dusk(part:c.isPopupOpen ? 1 : 0)
                .animation(reduce ? nil : .easeInOut(duration:0.65),value:c.isPopupOpen)
            if !glyph {
                Text(word).font(.custom("Georgia-Bold",size:min(23,h*0.33)))
                    .minimumScaleFactor(0.42).lineLimit(1)
                    .foregroundStyle(Color.ivory).padding(.horizontal,5)
                    .frame(height:h*0.42).padding(.bottom,2)
            }
        }
        .background(Color.ink).clipShape(shape)
        .overlay(shape.strokeBorder(Color.peach.opacity(c.isHovered || c.isPopupOpen ? 1 : 0.52),lineWidth:c.isHovered ? 2 : 1))
        .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.09 : 0)
        .padding(2).tileValue(word)
        .dmRefresh { if !c.isPreview { await model.load() } }
    }
}

struct Reader: View {
    let c: PopupContext
    @ObservedObject var model = Library.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var opened = false
    @State private var showing = false
    @State private var selected: Poem?
    @State private var copied: String?
    var previewList: Bool { c.isPreview && (c.previewExample == "Favourites" || c.previewState == .empty) }
    var favourites: [Poem] { c.isPreview ? (c.previewState == .empty ? [] : Poem.shelf) : model.book.favourites }
    var poem: Poem { selected ?? (c.isPreview ? Poem.shelf[c.previewExample == "Long poem" ? 1 : 0] : model.book.current) }
    var status: String {
        if selected != nil { return favourites.contains(poem) ? "From favourites" : "Poem" }
        if c.isPreview {
            if c.previewState == .loading { return "Fetching poems…" }
            if c.previewState == .failed { return "Offline collection" }
            return "Today’s selection"
        }
        if !model.error.isEmpty { return model.error }
        if model.busy && model.book.fetched.isEmpty { return "Fetching poems…" }
        if !model.book.poems.contains(poem) { return "Offline collection" }
        if model.book.fetched != Book.day() { return "Saved " + model.book.fetched }
        return "Today’s selection"
    }
    var body: some View {
        let list = showing || previewList
        let size = min(c.size.width/25,c.size.height/27)
        let saved = favourites.contains(poem)
        VStack(spacing:0) {
            Dusk(part:opened || c.isPreview || reduce ? 1 : 0)
                .frame(height:c.size.height*0.19)
                .overlay(alignment:.bottom) {
                    LinearGradient(colors:[.clear,.ink],startPoint:.top,endPoint:.bottom).frame(height:18)
                }
            HStack {
                Text(list ? "Favourites" : status)
                    .font(.system(size:12,weight:.medium)).foregroundStyle(Color.peach)
                Spacer()
                Button {
                    showing = selected == nil && !showing
                    selected = nil
                } label: {
                    Label(list || selected != nil ? "Today" : "Favourites",systemImage:list || selected != nil ? "arrow.uturn.backward" : "heart")
                        .frame(height:30)
                }
            }.padding(.horizontal,22)
            if list {
                if favourites.isEmpty {
                    Spacer()
                    Image(systemName:"heart").font(.title).foregroundStyle(Color.peach)
                    Text("Your collection is empty").font(.custom("Georgia",size:19)).padding(.vertical,6)
                    Text("Use the heart beside a poem to save it.").foregroundStyle(Color.ivory.opacity(0.8))
                    Spacer()
                } else {
                    ScrollView {
                        VStack(spacing:0) {
                            ForEach(favourites.indices,id:\.self) { i in
                                let p = favourites[i]
                                Button {
                                    selected = p
                                    showing = false
                                } label: {
                                    HStack {
                                        VStack(alignment:.leading,spacing:5) {
                                            Text(p.title).font(.custom("Georgia",size:size+3))
                                            Text(p.author).foregroundStyle(Color.peach)
                                        }
                                        Spacer()
                                        Image(systemName:"chevron.right")
                                    }.padding(.vertical,14).contentShape(Rectangle())
                                }
                                Divider().overlay(Color.ivory.opacity(0.15))
                            }
                        }.padding(.horizontal,24)
                    }.padding(.bottom,16)
                }
            } else {
                ScrollView {
                    VStack(spacing:9) {
                        Text(poem.title).font(.custom("Georgia",size:size+9)).multilineTextAlignment(.center)
                        Text(poem.author).font(.custom("Georgia-Italic",size:size*0.86)).foregroundStyle(Color.peach)
                        Lines(lines:poem.lines,size:size,instant:c.isPreview || reduce)
                            .padding(.top,10)
                    }.fixedSize(horizontal:false,vertical:true)
                        .frame(maxWidth:.infinity).padding(.horizontal,23).padding(.vertical,10)
                }.id(poem.copy)
                HStack(spacing:10) {
                    Button { Task { await model.change { $0.toggle(poem) } } } label: {
                        Image(systemName:saved ? "heart.fill" : "heart").font(.system(size:17))
                            .foregroundStyle(Color.peach).frame(width:36,height:36)
                            .background(.white.opacity(0.08),in:Circle())
                    }.accessibilityLabel(saved ? "Remove from favourites" : "Add to favourites").disabled(model.busy)
                    Button {
                        let value = poem.copy
                        Task {
                            do { try await DM.copy(value); copied = "Copied" }
                            catch { copied = "Copy failed" }
                            try? await Task.sleep(for:.seconds(2))
                            copied = nil
                        }
                    } label: {
                        Label(copied ?? "Copy",systemImage:"doc.on.doc").frame(height:36)
                    }.keyboardShortcut("c")
                    Spacer()
                    Button {
                        Task {
                            await model.change { $0.next() }
                            selected = nil
                        }
                    } label: {
                        Label("Another",systemImage:"arrow.right").fontWeight(.semibold)
                            .padding(.horizontal,16).frame(height:36).foregroundStyle(Color.ink)
                            .background(Color.peach,in:Capsule())
                    }.disabled(model.busy).keyboardShortcut("n")
                }.padding(.horizontal,20).padding(.top,10).padding(.bottom,16)
            }
        }
        .buttonStyle(.plain).foregroundStyle(Color.ivory).background(Color.ink)
        .onAppear { withAnimation(.easeInOut(duration:0.8)) { opened = true } }
    }
}

struct Lines: View {
    let lines: [String]
    let size: CGFloat
    let instant: Bool
    @State private var visible = false
    var body: some View {
        VStack(alignment:.leading,spacing:size*0.26) {
            ForEach(lines.indices,id:\.self) { i in
                if lines[i].isEmpty { Color.clear.frame(width:1,height:size*0.42) }
                else {
                    Text(lines[i]).font(.custom("Georgia",size:size))
                        .fixedSize(horizontal:false,vertical:true)
                        .opacity(visible || instant ? 1 : 0)
                        .animation(instant ? nil : .easeOut(duration:0.56).delay(Double(i)*0.115),value:visible)
                }
            }
        }.onAppear { visible = true }
    }
}
