import SwiftUI
import DockMagicKit

struct DailyPlate: DockWidget {
    let id = "daily-plate"
    let name = "Daily Plate"
    let symbol = "photo.artframe"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var refreshInterval:TimeInterval? { 86400 }
    var popupSizing:PopupSizing { PopupSizing(preferred:.init(width:570,height:560),min:.init(width:440,height:460),max:.init(width:660,height:610)) }
    var previewStates:[PreviewState] { [.loading,.failed] }
    var previewExamples:[String] { ["Featured article"] }
    func tile(_ c:TileContext) -> some View {
        Display(tile:c, popup:nil)
    }
    func popup(_ c:PopupContext) -> some View {
        Display(tile:nil,popup:c)
    }
}

private let gold = Color(red:0.95,green:0.81,blue:0.54)
private let ink = Color(red:0.17,green:0.105,blue:0.065)
private let brass = LinearGradient(colors:[Color(red:0.68,green:0.45,blue:0.21),gold,Color(red:1,green:0.9,blue:0.66),gold],startPoint:.topLeading,endPoint:.bottomTrailing)
private let paper = Color(red:1,green:0.98,blue:0.93)

private struct Landscape:View {
    var body:some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[.init(red:0.28,green:0.56,blue:0.62),.init(red:1,green:0.72,blue:0.45),gold]),startPoint:.zero,endPoint:.init(x:0,y:h)))
            g.fill(Path(ellipseIn:CGRect(x:w*0.58,y:h*0.14,width:h*0.26,height:h*0.26)),with:.color(paper))
            for i in 0...4 {
                var path = Path()
                path.move(to:.init(x:0,y:h))
                for n in 0...160 {
                    let x = Double(n)/160, a = Double(i)
                    let y = 0.43 + a*0.12 + 0.12*sin(x*6+a*2) + 0.037*cos(x*23+a) + 0.009*sin(x*150+a)
                    path.addLine(to:.init(x:x*w,y:y*h))
                }
                path.addLine(to:.init(x:w,y:h))
                g.fill(path,with:.color(Color(red:0.05,green:0.21,blue:0.24).opacity(0.24+Double(i)*0.18)))
            }
        }
    }
}

private struct Mount<Content:View>:View {
    let rim:CGFloat
    @ViewBuilder var content:Content
    var body:some View {
        content.frame(maxWidth:.infinity,maxHeight:.infinity)
            .clipped().overlay(Rectangle().strokeBorder(ink.opacity(0.38),lineWidth:0.7))
            .padding(rim*0.95).background(paper)
            .overlay(Rectangle().strokeBorder(ink.opacity(0.7),lineWidth:1))
            .padding(rim)
            .background(LinearGradient(stops:[
                .init(color:ink,location:0),.init(color:.brown,location:0.22),
                .init(color:ink,location:0.48),.init(color:.brown,location:0.7),.init(color:ink,location:1)
            ],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Rectangle().inset(by:rim*0.52).stroke(gold.opacity(0.62),lineWidth:rim*0.13))
            .overlay(Rectangle().strokeBorder(ink,lineWidth:0.7))
            .compositingGroup().shadow(color:.black.opacity(0.48),radius:rim*0.42,y:rim*0.38)
    }
}

private struct Print:View {
    var image:NSImage
    var tile:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var shown = false
    var body:some View {
        GeometryReader { g in
            Image(nsImage:image).resizable().aspectRatio(contentMode:tile ? .fill : .fit)
                .frame(width:g.size.width,height:g.size.height)
                .offset(x:tile || shown || reduce ? 0 : -3)
                .animation(.easeInOut(duration:4.5),value:shown)
                .opacity(shown || reduce ? 1 : 0)
                .animation(.easeOut(duration:1.8),value:shown)
                .onAppear { shown = true }
        }
    }
}

private struct Display:View {
    let tile:TileContext?
    let popup:PopupContext?
    @ObservedObject private var model = Gallery.shared
    @State private var offset = 0
    @State private var linkError = false
    var preview:Bool { tile?.isPreview ?? popup?.isPreview ?? false }
    var date:String { offset == 0 ? model.today : Plate.day(offset) }
    var failed:Bool { preview ? (tile?.previewState ?? popup?.previewState) == .failed : model.failures.contains(date) }
    var item:Plate? {
        if preview {
            if failed || (tile?.previewState ?? popup?.previewState) == .loading { return nil }
            if (tile?.previewExample ?? popup?.previewExample) == "Featured article" {
                return Plate(date:"2026/06/21",caption:"The Blue Ridge Mountains form a long arc through the eastern United States. From a distance, the forests appear blue because of the way light scatters in the haze above the trees.",credit:"Blue Ridge Mountains",page:"")
            }
            return Plate(date:"2026/06/21",caption:"Evening light over the Blue Ridge Mountains. Successive ridges fade into the haze as the sun dips toward the horizon.",credit:"Landscape study  ·  Digital illustration",page:"",source:"preview")
        }
        if failed && offset == 0 { return model.entries.values.filter{$0.date < date}.max{$0.date < $1.date} }
        return model.entries[date]
    }
    @ViewBuilder func art(_ p:Plate?, small:Bool) -> some View {
        if let p, p.article {
            if small { Image(systemName:"book.fill").resizable().scaledToFit().padding(2).foregroundStyle(ink) }
            else {
                ScrollView {
                    VStack(spacing:16) {
                        Image(systemName:"book").font(.title)
                        Text(p.credit).font(.system(size:26,design:.serif)).bold()
                        Text(p.caption).font(.system(size:17,design:.serif)).lineSpacing(5)
                    }.padding(20).frame(maxWidth:.infinity)
                }.foregroundStyle(ink)
            }
        } else if p != nil, preview { Landscape() }
        else if let p, let photo = model.images[p.date] { Print(image:photo,tile:small).id(p.date) }
        else {
            VStack(spacing:10) {
                Image(systemName:failed ? "exclamationmark.triangle" : "photo").resizable().scaledToFit().frame(maxWidth:42,maxHeight:42)
                if !small { Text(failed ? "This edition couldn’t load." : "Preparing the exhibition…").font(.system(size:17,design:.serif)) }
            }.foregroundStyle(ink).padding(small ? 1 : 12)
        }
    }
    var body:some View {
        let p = item
        SwiftUI.ZStack {
            if let c = tile {
                GeometryReader { g in
                    let m = min(g.size.width,g.size.height)
                    ZStack(alignment:.bottom) {
                        Mount(rim:m*0.078) { art(p,small:true) }
                        Capsule().fill(failed ? AnyShapeStyle(Color.orange) : AnyShapeStyle(brass))
                            .frame(width:m*0.41,height:m*0.086).overlay(Capsule().strokeBorder(ink,lineWidth:0.5))
                    }
                    .padding(m*0.085)
                    .brightness(c.isPressed ? -0.14 : c.isHovered ? 0.12 : 0)
                    .scaleEffect(c.isPressed ? 0.91 : c.isHovered ? 1.04 : 1)
                    .overlay(RoundedRectangle(cornerRadius:m*0.06).inset(by:m*0.035).stroke(gold.opacity(c.isPopupOpen ? 1 : 0),lineWidth:m*0.038))
                }.task { if !preview { await model.refresh() } }
            } else {
                VStack(spacing:14) {
                    HStack {
                        Text("Daily Plate").font(.system(size:24,weight:.medium,design:.serif))
                        Spacer()
                        arrow(true)
                        Text(Plate.label(p?.date ?? date)).font(.system(size:14,weight:.medium)).monospacedDigit().frame(width:108)
                        arrow(false)
                    }
                    GeometryReader { g in
                        let rim:CGFloat = 10
                        let size = p.flatMap{model.images[$0.date]?.size} ?? CGSize(width:1.7,height:1)
                        let scale = min((g.size.width-39)/size.width,(g.size.height-39)/size.height)
                        let fit = p?.article == false
                        Mount(rim:rim) { art(p,small:false) }
                            .frame(width:fit ? size.width*scale+39 : g.size.width,height:fit ? size.height*scale+39 : g.size.height)
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                    }
                    HStack(spacing:12) {
                        Text(failed ? (p == nil ? "UNAVAILABLE" : "LAST SAVED") : p?.article == true ? "FEATURED ARTICLE" : "PICTURE OF THE DAY")
                            .font(.system(size:10,weight:.bold)).tracking(1.3).foregroundStyle(ink)
                            .padding(.horizontal,14).frame(height:26).background(brass,in:RoundedRectangle(cornerRadius:3))
                            .shadow(radius:2,y:2)
                        Spacer()
                        if failed {
                            Button("Retry") { Task { await model.load(date) } }
                        }
                        if let p {
                            Button { Task { do { try await DM.openURL(p.page) } catch { linkError = true } } } label:{
                                Label(linkError ? "Try link again" : "Open original",systemImage:"arrow.up.right.square").frame(height:30)
                            }.buttonStyle(.plain).foregroundStyle(gold)
                        }
                    }
                    if let p, !p.article {
                        ScrollView {
                            VStack(alignment:.leading,spacing:6) {
                                Text(p.caption).font(.system(size:16,design:.serif)).lineSpacing(2)
                                Text(p.credit).font(.system(size:13,weight:.medium)).foregroundStyle(gold)
                            }.frame(maxWidth:.infinity,alignment:.leading).padding(.trailing,8)
                        }.frame(height:92).id(p.date)
                    }
                }.padding(22).foregroundStyle(paper)
                .background(RadialGradient(colors:[Color(red:0.25,green:0.34,blue:0.32),Color(red:0.075,green:0.135,blue:0.13)],center:.top,startRadius:1,endRadius:590))
                .onChange(of:date) { _,_ in
                    linkError = false
                    guard offset > 0 else { return }
                    let target = date
                    Task { await model.load(target) }
                }
            }
        }
    }
    func arrow(_ older:Bool) -> some View {
        let disabled = older ? offset >= 7 : offset <= 0
        return Button { offset = min(7,max(0,offset + (older ? 1 : -1))) } label:{
            Image(systemName:older ? "chevron.left" : "chevron.right").font(.system(size:14,weight:.semibold))
                .frame(width:32,height:32).background(.white.opacity(0.1),in:Circle())
        }.buttonStyle(.plain).disabled(disabled).opacity(disabled ? 0.38 : 1)
        .accessibilityLabel(older ? "Previous day" : "Next day")
        .keyboardShortcut(older ? .leftArrow : .rightArrow,modifiers:[])
    }
}
