import DockMagicKit
import SwiftUI
import Combine

struct OnThisDate: DockWidget {
    let id = "on-this-date"
    let name = "On This Date"
    let symbol = "calendar"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 86400 }
    var previewStates: [PreviewState] { [.loading,.failed,.empty] }
    var previewExamples: [String] { ["Births","Holidays"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:400,height:470)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { Leaf(c:c) }
    func popup(_ c: PopupContext) -> some View { Reader(c:c) }
}
let red = Color(red:0.64,green:0.18,blue:0.11)
let ink = Color(red:0.21,green:0.135,blue:0.095)
let cream = Color(red:1,green:0.945,blue:0.81)
let ochre = Color(red:0.78,green:0.54,blue:0.26)
func press(_ size:CGFloat) -> Font { .custom("Georgia-Bold",size:size) }
struct Paper: Shape {
    var rip: CGFloat = 0
    var animatableData: CGFloat {
        get { rip }
        set { rip = newValue }
    }
    func path(in r:CGRect) -> Path {
        var p = Path()
        let n = max(10,Int(r.width/4))
        let depth = min(4,r.height*0.045)
        p.move(to:.zero)
        for i in 0...n {
            let t = CGFloat(i)/CGFloat(n)
            let torn = min(1,max(0,(rip*1.1-t)*10))
            p.addLine(to:CGPoint(x:t*r.width,y:torn*(5+CGFloat((i*37+i*i)%13))))
        }
        for i in (0...n).reversed() {
            p.addLine(to:CGPoint(x:r.width*CGFloat(i)/CGFloat(n),y:r.height-depth*CGFloat((i*23+i*i)%11)/10))
        }
        p.closeSubpath()
        return p
    }
}
struct Leaf: View {
    let c: TileContext
    @ObservedObject var model = Archive.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { time in
            let day = c.isPreview ? "2026/07/20" : stamp(time.date)
            let h = c.size.height*0.88
            let w = min(c.size.width*0.91,h*1.13)
            let tiny = c.tier == .glyph
            let blank = c.previewState == .empty || c.previewState == .failed || c.previewState == .loading
            let example = c.previewExample == "Holidays" ? "✦" : c.previewExample == "Births" ? "1947" : "1969"
            let live = model.book?.day == day ? model.story.map { $0.year == nil ? "✦" : $0.date } : nil
            let year = c.isPreview ? (blank ? nil : example) : live
            let band = h*(tiny ? 0.19 : 0.29)
            ZStack {
                Paper().fill(ochre).clipShape(RoundedRectangle(cornerRadius:h*0.09)).offset(y:h*0.043)
                VStack(spacing:0) {
                    ZStack {
                        (c.isPopupOpen ? ink : red)
                        if !tiny {
                            Text(label(day,short:true)).font(.system(size:h*0.21,weight:.heavy)).foregroundStyle(cream)
                        }
                        HStack {
                            Circle()
                            Spacer()
                            Circle()
                        }.foregroundStyle(cream.opacity(0.86)).frame(height:h*0.064).padding(.horizontal,w*0.11)
                    }.frame(height:band)
                    Text(String(Int(day.suffix(2)) ?? 1)).font(press(h*(tiny ? 0.56 : 0.37)))
                        .foregroundStyle(ink).frame(maxHeight:.infinity)
                    if !tiny, let year {
                        Text(year).font(.system(size:h*0.235,weight:.heavy,design:.serif))
                            .minimumScaleFactor(0.67).foregroundStyle(red).frame(width:w*0.84,height:h*0.245).padding(.bottom,h*0.052)
                    }
                }.background(cream).clipShape(Paper()).clipShape(RoundedRectangle(cornerRadius:h*0.09))
            }.frame(width:w,height:h)
            .clipShape(RoundedRectangle(cornerRadius:h*0.09).inset(by:-h*0.03))
            .scaleEffect(c.isPressed ? 0.89 : c.isHovered ? 1.015 : 1)
            .rotationEffect(.degrees(c.isHovered && !c.isPressed ? -1.5 : 0))
            .animation(.easeOut(duration:0.16),value:c.isHovered)
            .tileValue(label(day)+" "+(year ?? ""))
        }
        .dmRefresh { if !c.isPreview { await model.load() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in
            if !c.isPreview { Task { await model.load() } }
        }
    }
}

@MainActor struct Plate: View {
    static let cache: NSCache<NSString,NSImage> = {
        let cache = NSCache<NSString,NSImage>()
        cache.countLimit = 16
        return cache
    }()
    let url:String?
    @State private var photo:NSImage?
    var body: some View {
        Group {
            if let photo {
                Image(nsImage:photo).resizable().scaledToFit().frame(maxWidth:.infinity).frame(height:114)
                    .saturation(0.73).padding(.vertical,3).background(ink.opacity(0.055))
            } else {
                HStack(spacing:12) {
                    Rectangle().frame(height:1)
                    Image(systemName:"sun.max.fill").font(.system(size:30))
                    Rectangle().frame(height:1)
                }.foregroundStyle(ochre).padding(.horizontal,60).frame(height:60)
            }
        }.task(id:url) {
            guard let url, url.hasPrefix("https://upload.wikimedia.org/") else {return}
            if let saved = Self.cache.object(forKey:url as NSString) { photo = saved; return }
            guard
                  let r = try? await DM.http(url), r.status == 200, !Task.isCancelled else {return}
            if let image = NSImage(data:r.body) {
                Self.cache.setObject(image,forKey:url as NSString)
                photo = image
            }
        }
    }
}

struct Reader: View {
    let c: PopupContext
    @ObservedObject var model = Archive.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var rip:CGFloat = 0
    @State private var fall:CGFloat = 0
    @State private var turning = false
    @State private var linkError = false
    var tab:Int { c.isPreview ? tabs.firstIndex(of:c.previewExample ?? "") ?? 0 : model.mark.tab }
    var day:String { c.isPreview ? "2026/07/20" : model.book?.day ?? stamp(Date()) }
    var story:Story? {
        if !c.isPreview { return model.story }
        if c.previewState == .empty || c.previewState == .loading || c.previewState == .failed { return nil }
        return [
            Story(text:"Apollo 11 lands on the Moon.",year:1969,link:"",detail:"Neil Armstrong and Buzz Aldrin guided the lunar module Eagle to the Sea of Tranquility while Michael Collins orbited above them."),
            Story(text:"Carlos Santana, guitarist and songwriter",year:1947,link:"",detail:"Born in Autlán de Navarro, Mexico, he brought Latin American rhythms to rock guitar."),
            Story(text:"International Chess Day",link:"",detail:"The annual celebration marks the founding of the international chess federation in Paris in 1924.")
        ][tab]
    }
    var count:Int { c.isPreview ? 24 : model.book?.lists[tab].count ?? 0 }
    func turn() {
        guard !turning else {return}
        linkError = false
        if reduce || c.isPreview { model.turn(); return }
        turning = true
        withAnimation(.linear(duration:0.21)) { rip = 1 }
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(205))
            withAnimation(.easeIn(duration:0.49)) { fall = 1 }
            try? await Task.sleep(for:.milliseconds(520))
            model.turn()
            rip = 0
            fall = 0
            turning = false
        }
    }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text("On This Date").font(press(23))
                Spacer()
                Text(label(day).uppercased()).font(.system(size:12,weight:.bold)).tracking(1.4)
            }.foregroundStyle(cream).padding(.horizontal,22).frame(height:56).background(red)
            HStack(spacing:6) {
                ForEach(tabs.indices,id:\.self) { i in
                    Button {
                        linkError = false
                        if !c.isPreview { model.turn(to:i) }
                    } label:{
                        Text(tabs[i]).font(press(14)).frame(maxWidth:.infinity).frame(height:32)
                            .foregroundStyle(i == tab ? cream : ink)
                            .background(i == tab ? ink : Color.clear,in:RoundedRectangle(cornerRadius:6))
                            .contentShape(Rectangle())
                    }
                }
            }.padding(.horizontal,16).frame(height:50).background(cream)
            ZStack {
                if let story {
                    VStack(spacing:8) {
                        if !model.error.isEmpty && !c.isPreview {
                            Button("Saved " + String(day.prefix(4)) + " edition · Retry today") { Task { await model.load() } }.foregroundStyle(red)
                        }
                        HStack(spacing:12) {
                            Text("✦")
                            Text(story.date).font(press(36))
                            Text("✦")
                        }.foregroundStyle(red)
                        ScrollView {
                            VStack(spacing:10) {
                                Plate(url:story.photo)
                                Text(story.text).font(press(18)).lineSpacing(2)
                                if let detail = story.detail, detail != story.text {
                                    Text(detail).font(.custom("Georgia",size:15)).lineSpacing(3)
                                }
                            }.multilineTextAlignment(.center).frame(maxWidth:.infinity).padding(.horizontal,6).padding(.bottom,8)
                        }.id("\(day)-\(tab)-\(model.mark.indices[tab])")
                        Text("\(model.mark.indices[tab]+1)   /   \(count)").font(.system(size:11,weight:.bold,design:.monospaced)).foregroundStyle(red)
                    }.padding(.horizontal,19).padding(.vertical,15)
                } else if c.isPreview ? c.previewState == .loading : model.busy || (model.book == nil && model.error.isEmpty) {
                    Text("Gathering today’s stories…").font(press(17))
                } else if c.isPreview ? c.previewState == .failed : !model.error.isEmpty {
                    VStack(spacing:15) {
                        Text(c.isPreview ? "Today’s edition is unavailable." : model.error)
                        Button("Try again") { Task { await model.load() } }.foregroundStyle(red)
                    }.font(press(16)).multilineTextAlignment(.center).padding()
                } else {
                    Text("No entries here today.\nTry another section.").font(press(17)).multilineTextAlignment(.center)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(LinearGradient(colors:[cream,Color(red:0.96,green:0.86,blue:0.69)],startPoint:.top,endPoint:.bottom))
            .clipShape(Paper(rip:rip))
            .rotationEffect(.degrees(Double(fall)*28-Double(rip)*2),anchor:.topTrailing)
            .offset(x:-fall*46,y:fall*550)
            .frame(maxWidth:.infinity,maxHeight:.infinity).clipped()
            HStack {
                if let story {
                    Button {
                        Task {
                            do { try await DM.openURL(story.link); linkError = false }
                            catch { linkError = true }
                        }
                    } label:{
                        Label(linkError ? "Can’t open · Retry" : "Read article",systemImage:"arrow.up.right.square").frame(height:36)
                    }
                    Spacer()
                    if count > 1 {
                        Button(action:turn) {
                            Label("Tear off",systemImage:"doc.on.doc").padding(.horizontal,18).frame(height:36)
                                .background(red,in:RoundedRectangle(cornerRadius:8))
                        }.keyboardShortcut(.rightArrow,modifiers:[])
                    }
                }
            }.font(.system(size:14,weight:.semibold)).foregroundStyle(cream).padding(.horizontal,20).frame(height:62)
        }.buttonStyle(.plain).foregroundStyle(ink).background(ink).disabled(turning)
        .task { if !c.isPreview { await model.load() } }
    }
}
