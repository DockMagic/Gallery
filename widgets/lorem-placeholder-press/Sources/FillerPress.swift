import DockMagicKit
import SwiftUI

private let mat = Color(red:0.055, green:0.26, blue:0.25)
private let ink = Color(red:0.08, green:0.15, blue:0.15)
private let paper = Color(red:1, green:0.97, blue:0.87)
private let tape = Color(red:1, green:0.82, blue:0.38)
private let coral = Color(red:1, green:0.47, blue:0.34)

struct FillerPress: DockWidget {
    let id = "filler-press"
    let name = "Filler Press"
    let symbol = "scissors"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Addresses","Snipping"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:460,height:520)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { PressTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Board(c:c) }
}

private struct CuttingMat: View {
    var tile = false
    var body: some View {
        Canvas { context, size in
            var grid = Path()
            for x in stride(from:0.0,to:size.width,by:tile ? 9:16) {
                grid.move(to:CGPoint(x:x,y:0))
                grid.addLine(to:CGPoint(x:x,y:size.height))
            }
            for y in stride(from:0.0,to:size.height,by:tile ? 9:16) {
                grid.move(to:CGPoint(x:0,y:y))
                grid.addLine(to:CGPoint(x:size.width,y:y))
            }
            context.stroke(grid,with:.color(.white.opacity(tile ? 0.26:0.105)),lineWidth:0.6)
        }.background(mat)
    }
}

struct CutPhase {
    let time: Double
    var progress: Double { min(1,max(0,time/0.56)) }
    func landing(_ index:Int) -> Double {
        let t = min(1,max(0,(time-0.56-Double(min(index,4))*0.05)/0.32))
        return t*t*(3-2*t)
    }
}

// Two hinged halves close five times as the cut advances.
private struct Snip: View {
    let phase: CutPhase
    let diameter: CGFloat
    var body: some View {
        GeometryReader { geo in
            let d = diameter
            let x = d/2 + (geo.size.width-d)*phase.progress
            Rectangle().fill(paper).frame(height:d*0.18)
                .position(x:geo.size.width/2,y:d*0.41)
            Rectangle().fill(mat).frame(width:x,height:max(1,d*0.07))
                .position(x:x/2,y:d/2)
            ForEach([-1,1],id:\.self) { sign in
                ZStack {
                    Capsule().fill(Color.white).frame(width:d*0.75,height:d*0.09).offset(x:d*0.07)
                    Circle().strokeBorder(coral,lineWidth:d*0.08).frame(width:d*0.31,height:d*0.31)
                        .offset(x:-d*0.32,y:CGFloat(sign)*d*0.11)
                }.frame(width:d,height:d)
                .rotationEffect(.degrees(-Double(sign)*(3+23*abs(sin(phase.progress*5*Double.pi)))))
                .position(x:x,y:d/2)
            }
            Circle().fill(ink).frame(width:d*0.12,height:d*0.12).position(x:x,y:d/2)
        }.frame(height:diameter).shadow(color:.black.opacity(0.65),radius:1,y:1)
        .allowsHitTesting(false)
    }
}

private struct PressTile: View {
    let c: TileContext
    @ObservedObject var model = PressModel.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        if !reduced, !c.isPreview, let start = model.cutStart {
            DMAnimation(c, fps: 24) { _ in face(CutPhase(time: -start.timeIntervalSinceNow)) }
        } else { face(CutPhase(time:c.isPreview && c.previewExample == "Snipping" ? 0.28 : 2)) }
    }
    func face(_ phase: CutPhase) -> some View {
        let h = c.size.height, w = c.size.width
        let kind = c.isPreview ? (c.previewExample == "Addresses" ? Kind.addresses : .paragraphs) : model.batch.kind
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        let copied = !c.isPreview && model.copied
        let label = copied ? "Copied" : w < 75 ? kind.short : kind.rawValue
        let tiny = w < 44
        let top = tiny ? 4 : h*0.41
        let land = phase.landing(0)
        let blade = min(30,h*0.5)
        let lift = tiny ? 1 : h*0.11
        let tab = min(10,h*0.15)
        return VStack(spacing:0) {
            HStack(spacing:5) {
                if !tiny {
                    Image(systemName:"scissors").font(.system(size:min(top*0.65,26),weight:.bold))
                        .rotationEffect(.degrees(c.isHovered ? -14 : -5)).foregroundStyle(coral)
                    if w > 105 && c.tier != .glyph {
                        Text("Filler Press").font(.system(size:min(14,h*0.26),weight:.bold,design:.serif)).foregroundStyle(paper).background(mat)
                    }
                }
            }.frame(height:top).opacity(phase.progress < 1 ? 0 : 1)
            Text(label)
                .font(w < 112 ? .custom("AvenirNextCondensed-Bold",size:tiny ? 11 : min(h*0.40,w*0.24)) : .system(size:h*0.35,weight:.bold,design:.serif))
                .lineLimit(1).minimumScaleFactor(0.72).foregroundStyle(ink).opacity(loading ? 0:min(1,land*3))
                .padding(.horizontal,2).frame(maxWidth:.infinity,maxHeight:.infinity)
                .background((copied || c.isHovered ? tape : paper).shadow(color:.black.opacity(0.46),radius:1.6,y:2))
                .overlay(alignment:.top) {
                    Rectangle().fill(tape.opacity(0.92)).frame(width:w*0.24,height:tab)
                        .rotationEffect(.degrees(7)).offset(x:-w*0.26,y:-tab*0.65).opacity(land)
                }
                .overlay(alignment:.top) {
                    if phase.progress < 1 {
                        Snip(phase:phase,diameter:blade).offset(y:tiny ? -2 : -blade*0.48)
                    }
                }
                .rotationEffect(.degrees(-1.65*land))
                .offset(y:-lift*(1-land)).opacity(loading ? 0.62:1)
                .tileAction("copy",label:"Copy new "+kind.rawValue.lowercased())
                .padding(.horizontal,tiny ? 2:max(4,w*0.045)).padding(.bottom,max(3,h*0.105))
        }
        .frame(width:w,height:h)
        .background(CuttingMat(tile:true)).clipShape(RoundedRectangle(cornerRadius:7))
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(c.isPopupOpen ? coral : tape.opacity(c.isHovered ? 1:0.25),lineWidth:c.isPopupOpen ? 2:1))
        .opacity(c.isPressed ? 0.65:1)
        .tileValue(loading ? "Loading" : label)
    }
}

private struct Board: View {
    let c: PopupContext
    @ObservedObject var model = PressModel.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var batch: Batch {
        if !c.isPreview { return model.batch }
        return c.previewExample == "Addresses" ? Batch(kind:.addresses,flavor:.nature,count:4) : Batch()
    }
    var body: some View {
        VStack(spacing:14) {
            HStack(spacing:12) {
                Image(systemName:"scissors").font(.system(size:30,weight:.bold)).foregroundStyle(coral).rotationEffect(.degrees(-12))
                Text("Filler Press").font(.custom("Georgia-Bold",size:27)).foregroundStyle(ink)
                    .padding(.horizontal,12).padding(.vertical,4).background(paper).rotationEffect(.degrees(-2))
                Spacer()
                HStack(spacing:0) {
                    step(-1)
                    Text("\(batch.count)").font(.system(size:19,weight:.bold,design:.monospaced)).frame(width:38)
                    step(1)
                }.foregroundStyle(ink).background(tape,in:RoundedRectangle(cornerRadius:6))
            }.frame(height:46)
            VStack(spacing:6) {
                ForEach(0..<2) { row in
                    HStack(spacing:6) {
                        ForEach(Array(Kind.allCases.dropFirst(row*3).prefix(3)),id:\.self) { kind in
                            Button { model.change { $0.kind = kind } } label: {
                                Text(kind.rawValue).font(.system(size:14,weight:.semibold))
                                    .frame(maxWidth:.infinity).frame(height:32)
                                    .foregroundStyle(batch.kind == kind ? ink:paper)
                                    .background(batch.kind == kind ? coral : Color(red:0.12,green:0.35,blue:0.33),in:RoundedRectangle(cornerRadius:5))
                            }
                        }
                    }
                }
            }
            HStack(spacing:14) {
                ForEach(Flavor.allCases,id:\.self) { f in
                    Button { model.change { $0.flavor = f } } label: {
                        HStack(spacing:5) {
                            Image(systemName:batch.flavor == f ? "largecircle.fill.circle":"circle")
                            Text(f.rawValue)
                        }.font(.system(size:13,weight:.medium)).foregroundStyle(batch.flavor == f ? tape : paper)
                        .frame(height:26)
                    }
                }
            }.frame(maxWidth:.infinity).background(mat)
            ScrollView {
                if !reduced, !c.isPreview, let start = model.cutStart {
                    DMAnimation(c, fps:24) { _ in strips(CutPhase(time:-start.timeIntervalSinceNow)) }
                } else { strips(CutPhase(time:c.isPreview && c.previewExample == "Snipping" ? 0.28 : 2)) }
            }.id(model.runNumber)
            HStack(spacing:12) {
                Button { model.regenerate() } label: {
                    Label("New batch",systemImage:"shuffle").frame(maxWidth:.infinity).frame(height:40)
                        .background(mat).overlay(RoundedRectangle(cornerRadius:7).strokeBorder(paper.opacity(0.65)))
                }.keyboardShortcut("r")
                Button { model.copy(fresh:false) } label: {
                    Label(model.copied && !c.isPreview ? "Copied" : "Copy all",systemImage:model.copied ? "checkmark":"doc.on.doc")
                        .frame(maxWidth:.infinity).frame(height:40).foregroundStyle(ink)
                        .background(tape,in:RoundedRectangle(cornerRadius:7))
                }.keyboardShortcut("c")
            }.font(.system(size:15,weight:.bold)).foregroundStyle(paper)
        }.buttonStyle(.plain).disabled(!model.ready && !c.isPreview)
        .padding(18).frame(width:c.size.width,height:c.size.height).background(CuttingMat())
    }
    func step(_ delta:Int) -> some View {
        Button { model.change { $0.count = min(20,max(1,$0.count+delta)) } } label: {
            Image(systemName:delta>0 ? "plus":"minus").font(.system(size:14,weight:.bold)).frame(width:32,height:32)
        }.disabled(!(1...20).contains(batch.count+delta)).accessibilityLabel(delta>0 ? "Increase quantity":"Decrease quantity")
    }
    func strips(_ phase:CutPhase) -> some View {
        VStack(spacing:14) {
            ForEach(Array(batch.items.enumerated()),id:\.offset) { n, line in
                Strip(line:line,index:n,headline:batch.kind == .headlines,phase:phase)
            }
        }.padding(.horizontal,9).padding(.vertical,22)
    }
}

private struct Strip: View {
    let line:String
    let index:Int
    let headline:Bool
    let phase:CutPhase
    var body: some View {
        let land = phase.landing(index)
        Text(line).font(.custom(headline ? "Georgia-Bold":"Georgia",size:headline ? 18:15))
            .lineSpacing(3).foregroundStyle(ink).fixedSize(horizontal:false,vertical:true)
            .padding(.horizontal,16).padding(.vertical,13).frame(maxWidth:.infinity,alignment:.leading)
            .background(paper.shadow(color:.black.opacity(0.32),radius:2,y:3))
            .overlay(alignment:.top) {
                Rectangle().fill(tape.opacity(0.88)).frame(width:52,height:13)
                    .rotationEffect(.degrees(index%2 == 0 ? -7:5)).offset(x:index%2 == 0 ? -110:110,y:-7).opacity(land)
            }
            .overlay(alignment:.top) {
                if index == 0 && phase.progress < 1 {
                    Snip(phase:phase,diameter:28).offset(y:-13)
                }
            }
            .rotationEffect(.degrees((index%2 == 0 ? -0.7:0.8)*land))
            .offset(y:-9*(1-land))
    }
}
