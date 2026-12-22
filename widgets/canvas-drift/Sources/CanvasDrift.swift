import SwiftUI
import DockMagicKit

struct CanvasDrift: DockWidget {
    let id = "canvas-drift"
    let name = "Canvas Drift"
    let symbol = "photo.artframe"
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 10800 }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width:560,height:560), min: CGSize(width:440,height:440), max: CGSize(width:720,height:700))
    }
    var previewExamples:[String] { ["Collection","Portrait","Detail","Offline","Empty wall"] }
    func tile(_ c:TileContext) -> some View {
        Face(model:c.isPreview ? .sample : .shared,c:c)
    }
    func popup(_ c:PopupContext) -> some View {
        Salon(model:c.isPreview ? .sample : .shared,c:c)
    }
}
let brass = Color(red:0.97,green:0.82,blue:0.53)
let ink = Color(red:0.035,green:0.115,blue:0.096)
let amber = Color(red:0.59,green:0.34,blue:0.10)

struct Gilt:View {
    let depth:CGFloat
    var body:some View {
        Canvas { g,size in
            let d = depth
            let umber = Color(red:0.24,green:0.125,blue:0.045)
            let ochre = Color(red:0.73,green:0.47,blue:0.19)
            let gleam = Color(red:1,green:0.89,blue:0.60)
            let profile = Gradient(stops:[
                .init(color:umber,location:0),.init(color:ochre,location:0.07),
                .init(color:gleam,location:0.15),.init(color:ochre,location:0.29),
                .init(color:umber,location:0.39),.init(color:amber,location:0.44),
                .init(color:brass,location:0.72),.init(color:umber,location:0.78),
                .init(color:gleam,location:0.86),.init(color:ochre,location:0.93),
                .init(color:umber,location:1)])
            for side in 0..<4 {
                let w = side%2 == 0 ? size.width:size.height
                var rail = Path()
                rail.move(to:.zero)
                rail.addLine(to:CGPoint(x:w,y:0))
                rail.addLine(to:CGPoint(x:w-d,y:d))
                rail.addLine(to:CGPoint(x:d,y:d))
                rail.closeSubpath()
                g.fill(rail,with:.linearGradient(profile,startPoint:.zero,endPoint:CGPoint(x:0,y:d)))
                g.fill(rail,with:.color(umber.opacity([0.03,0.22,0.32,0.1][side])))
                if d >= 4 {
                    for end in [false,true] {
                        var leaf = g
                        leaf.translateBy(x:end ? w:0,y:0)
                        leaf.scaleBy(x:end ? -d:d,y:d)
                        var motif = Path()
                        motif.move(to:CGPoint(x:0.48,y:0.46))
                        motif.addQuadCurve(to:CGPoint(x:3.1,y:0.55),control:CGPoint(x:1.4,y:0.99))
                        motif.addQuadCurve(to:CGPoint(x:0.48,y:0.46),control:CGPoint(x:1.45,y:0.21))
                        leaf.stroke(motif,with:.color(umber.opacity(0.65)),lineWidth:0.1)
                        leaf.fill(motif,with:.linearGradient(Gradient(colors:[gleam,ochre]),startPoint:CGPoint(x:1,y:0.39),endPoint:CGPoint(x:1,y:0.72)))
                    }
                }
                g.translateBy(x:w,y:0)
                g.rotate(by:.degrees(90))
            }
        }.allowsHitTesting(false)
    }
}
struct Painting:View {
    let id:Int
    var detail:NSImage? = nil
    var depth:CGFloat
    var crop = false
    var zoom:CGFloat = 1
    var pan = CGSize.zero
    var body:some View {
        let im = detail ?? DMResources.nsImage("p\(id).jpg")
        GeometryReader { proxy in
            let size = proxy.size
            let ratio = (im?.size.width ?? 1)/max(1,im?.size.height ?? 1)
            let w = size.width - 2*depth
            let h = size.height - 2*depth
            let width = crop ? w:min(w,h*ratio)
            let height = crop ? h:width/ratio
            Group {
                if let im {
                    Image(nsImage:im).resizable().scaledToFill()
                        .frame(width:width,height:height)
                        .scaleEffect(zoom)
                        .offset(bounded(pan,CGSize(width:width,height:height),zoom))
                } else { Color.clear }
            }
            .frame(width:width,height:height).clipped()
            .padding(depth).background(amber).overlay(Gilt(depth:depth))
            .shadow(color:.black.opacity(0.54),radius:depth*0.62,y:depth*0.5)
            .position(x:size.width/2,y:size.height/2)
        }
    }
}
func bounded(_ offset:CGSize,_ size:CGSize,_ zoom:CGFloat)->CGSize {
    func clamp(_ x:CGFloat,_ w:CGFloat)->CGFloat {
        let limit = max(0,w*(zoom-1)/2)
        return min(limit,max(-limit,x))
    }
    return CGSize(width:clamp(offset.width,size.width),height:clamp(offset.height,size.height))
}
struct Face:View {
    @ObservedObject var model:Gallery
    let c:TileContext
    @State private var lit = true
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let i = c.previewExample == "Portrait" ? 1:model.state.index
        let d = min(c.size.width,c.size.height)
        ZStack {
            Painting(id:i,detail:works.indices.contains(i) && i < 9 ? nil:model.large[i],depth:d*0.095,crop:true)
                .overlay {
                    LinearGradient(colors:[brass.opacity(0.22),.clear],startPoint:.top,endPoint:.center)
                        .opacity(c.isPreview || reduce || !c.dockVisible ? 1:lit ? 1:0)
                }.id(i).transition(.opacity)
        }.padding(d*0.065)
        .animation(reduce || !c.dockVisible ? nil:.easeInOut(duration:1.1),value:i)
        .onChange(of:i) { _,_ in
            guard !reduce && c.dockVisible else { return }
            lit = false
            Task { @MainActor in
                await Task.yield()
                withAnimation(.easeOut(duration:1.6)) { lit = true }
            }
        }
        .tileValue(model.state.item(i).title)
        .dmRefresh { if !c.isPreview { await model.refresh() } }
    }
}
struct Salon:View {
    @ObservedObject var model:Gallery
    let c:PopupContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var wall = false
    @State private var zoom:CGFloat = 1
    @State private var pan = CGSize.zero
    @GestureState private var drag = CGSize.zero
    @State private var warm = false
    var id:Int { c.previewExample == "Portrait" ? 1:model.state.index }
    var collection:[Int] { c.previewExample == "Collection" ? [1,0,2,4,5,3]:model.state.hearts }
    var showingWall:Bool { wall || c.previewExample == "Collection" || c.previewExample == "Empty wall" }
    var scale:CGFloat { c.previewExample == "Detail" ? 2:zoom }
    var body:some View {
        VStack(spacing:12) {
            HStack {
                Text("Canvas Drift").font(.system(size:22,weight:.medium,design:.serif))
                Spacer()
                if model.busy { ProgressView().controlSize(.small) }
                if !showingWall {
                    Menu {
                        ForEach(themes.indices,id:\.self) { i in
                            Button { model.choose(theme:i) } label:{
                                if model.state.theme == i { Label(themes[i],systemImage:"checkmark") }
                                else { Text(themes[i]) }
                            }
                        }
                    } label:{ Text(themes[model.state.theme]) }
                    .menuStyle(.borderlessButton).fixedSize()
                }
                Button { wall.toggle() } label:{
                    Label(showingWall ? "Back":"Favourites",systemImage:showingWall ? "arrow.left":"square.grid.2x2")
                        .padding(.horizontal,12).frame(height:30).background(.white.opacity(0.1),in:Capsule())
                }
            }.foregroundStyle(brass)
            Rectangle().fill(brass.opacity(0.32)).frame(height:1)
            if showingWall { gallery }
            else { exhibit }
        }.font(.system(size:13,weight:.medium)).buttonStyle(.plain)
        .foregroundStyle(Color(red:1,green:0.96,blue:0.86))
        .padding(20)
        .background {
            ZStack {
                ink
                RadialGradient(colors:[Color(red:0.20,green:0.39,blue:0.30),ink],center:.top,startRadius:0,endRadius:c.size.height*0.96)
                RadialGradient(colors:[brass.opacity(0.24),.clear],center:.top,startRadius:0,endRadius:c.size.height*0.72)
                    .opacity(warm || c.isPreview ? 1:0)
            }
        }
        .disabled(model.busy || (!model.ready && !c.isPreview))
        .onChange(of:id,initial:true) { _,_ in
            zoom = 1
            pan = .zero
            warm = false
            Task { @MainActor in
            await Task.yield()
            withAnimation(reduce ? nil:.easeOut(duration:1.6).delay(0.08)) { warm = true } }
        }
    }
    @ViewBuilder var gallery:some View {
        if collection.isEmpty {
            VStack(spacing:12) {
                Image(systemName:"heart").font(.largeTitle).foregroundStyle(brass)
                Text("Your private wall").font(.system(size:24,design:.serif))
                Text("Select the heart on a painting to hang it here.")
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        } else {
            ScrollView {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:14),count:3),spacing:20) {
                    ForEach(collection,id:\.self) { i in
                        Button {
                            model.choose(work:i)
                            wall = false
                        } label:{
                            VStack {
                                WallArt(model:model,id:i).frame(height:c.size.width*0.225).padding(4)
                                Text(model.state.item(i).title).font(.system(size:14,design:.serif)).lineLimit(2)
                                Text(model.state.item(i).artist).lineLimit(2).font(.system(size:11)).foregroundStyle(brass)
                            }.frame(maxWidth:.infinity).contentShape(Rectangle())
                        }
                    }
                }.padding(6)
            }
        }
    }
    var exhibit:some View {
        let item = model.state.item(id)
        let offline = model.failed.contains(id) || c.previewExample == "Offline"
        return VStack(spacing:10) {
            GeometryReader { p in
                ZStack {
                    Painting(id:id,detail:model.large[id],depth:13,zoom:scale,
                             pan:CGSize(width:pan.width+drag.width,height:pan.height+drag.height))
                    .id(id).transition(.opacity)
                }
                .animation(reduce ? nil:.easeInOut(duration:0.95),value:id)
                .contentShape(Rectangle())
                .gesture(DragGesture().updating($drag) { value,state,_ in state = value.translation }
                    .onEnded { v in
                        let im = model.large[id] ?? DMResources.nsImage("p\(id).jpg")
                        let r = (im?.size.width ?? 1)/max(1,im?.size.height ?? 1)
                        let w = min(p.size.width-26,(p.size.height-26)*r)
                        pan = bounded(CGSize(width:pan.width+v.translation.width,height:pan.height+v.translation.height),CGSize(width:w,height:w/r),scale)
                    })
                .onTapGesture(count:2) { setZoom(scale == 1 ? 2:1) }
            }.padding(.vertical,5)
            VStack(spacing:5) {
                Text(item.title).font(.system(size:23,weight:.medium,design:.serif))
                    .lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center)
                Text(item.artist+"   ·   "+item.year).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center).foregroundStyle(brass).font(.system(size:14))
            }.fixedSize(horizontal:false,vertical:true)
            HStack(spacing:8) {
                HStack(spacing:0) {
                    Button { setZoom(scale-0.5) } label:{ Image(systemName:"minus").frame(width:34,height:32) }
                        .accessibilityLabel("Zoom out").disabled(scale<=1)
                    Button { setZoom(1) } label:{ Text("\(Int(scale*100))%").monospacedDigit().frame(width:52,height:32) }
                        .help("Reset zoom")
                    Button { setZoom(scale+0.5) } label:{ Image(systemName:"plus").frame(width:34,height:32) }
                        .accessibilityLabel("Zoom in").disabled(scale>=5)
                }.background(.white.opacity(0.1),in:Capsule())
                if offline {
                    Button("Retry HD") { Task { await model.detail(id) } }.foregroundStyle(brass).help("Showing the smaller copy. Retry loading details.")
                } else if scale>1 { Text("Drag to pan").font(.caption).foregroundStyle(brass) }
                Spacer(minLength:0)
                let liked = collection.contains(id)
                Button { model.favourite() } label:{
                    Image(systemName:liked ? "heart.fill":"heart").font(.system(size:17))
                        .frame(width:36,height:36).foregroundStyle(brass).background(.white.opacity(0.1),in:Circle())
                }.accessibilityLabel(liked ? "Remove from favourites":"Add to favourites")
                Button { model.choose() } label:{
                    Label("Another",systemImage:"shuffle").padding(.horizontal,15).frame(height:36)
                        .foregroundStyle(ink).background(brass,in:Capsule())
                }.keyboardShortcut("n",modifiers:[])
            }.padding(.top,4)
        }
    }
    func setZoom(_ value:CGFloat) {
        let next = min(5,max(1,value))
        let factor = (next-1)/max(0.5,zoom-1)
        pan = CGSize(width:pan.width*factor,height:pan.height*factor)
        zoom = next
    }
}


struct WallArt:View {
    let model:Gallery
    let id:Int
    @State private var image:NSImage?
    var body:some View {
        Group {
            if (0..<9).contains(id) || image != nil {
                Painting(id:id,detail:image,depth:5)
            } else {
                Image(systemName:"photo").foregroundStyle(brass)
            }
        }.task(id:id) {
            guard !(0..<9).contains(id) else { return }
            if let data = try? await DM.dataGet("thumb-\(id).jpg") {
                image = NSImage(data:data)
            } else {
                await model.detail(id)
                image = model.large[id]
            }
        }
    }
}
