import DockMagicKit
import SwiftUI

let chalk = Color(red:1,green:0.96,blue:0.83)
let gold = Color(red:1,green:0.73,blue:0.28)
let board = Color(red:0.06,green:0.16,blue:0.15)
let mint = Color(red:0.62,green:0.86,blue:0.74)
func lettering(_ size:Double) -> Font { .custom("ChalkboardSE-Bold",size:size) }

struct TaproomCharts: DockWidget {
    let id = "taproom-charts"
    let name = "Taproom Charts"
    let symbol = "mug.fill"
    var tileWidth:TileWidth { .wide }
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var refreshInterval:TimeInterval? { 86400 }
    var previewStates:[PreviewState] { [.loading,.empty,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:466,height:589)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { Sign(c:c) }
    func popup(_ c:PopupContext) -> some View { Blackboard(c:c) }
}

let flight = ["wget","jq","xz","tree","sqlite","pkgconf","readline","zstd","cmake","libffi","pcre2","lz4","glib","brotli","gettext","libpng","unzip","curl","make","grep"].enumerated().map {
    Pour(number:$0.offset+1,id:$0.element,count:548263*5/(5+$0.offset))
}
struct Pint:View, Animatable {
    var level:Double
    var phase:Double = 1
    var animatableData:Double {
        get { phase }
        set { phase = newValue }
    }
    var body:some View {
        Canvas { ctx,size in
            let scale = min(size.width/32,size.height/42)
            ctx.translateBy(x:(size.width-32*scale)/2,y:(size.height-42*scale)/2)
            ctx.scaleBy(x:scale,y:scale)
            var glass = Path()
            glass.move(to:.init(x:2,y:8))
            glass.addLines([.init(x:2,y:8),.init(x:6,y:38),.init(x:8,y:40),.init(x:24,y:40),.init(x:26,y:38),.init(x:30,y:8)])
            glass.closeSubpath()
            let y = level == 0 ? 40 : 37-28*level*phase
            var inside = ctx
            inside.clip(to:glass)
            inside.fill(glass,with:.color(chalk.opacity(0.10)))
            inside.fill(Path(CGRect(x:0,y:y,width:32,height:40)),with:.linearGradient(Gradient(colors:[gold,.orange,Color(red:0.78,green:0.29,blue:0.02)]),startPoint:.init(x:10,y:y),endPoint:.init(x:25,y:40)))
            for i in 0..<9 {
                let x = Double(9+i*7%14)+sin(phase*7+Double(i))
                let rise = (Double(i)*0.37+phase*1.25).truncatingRemainder(dividingBy:1)
                let d = i%3 == 0 ? 2.6 : 1.6
                inside.fill(Path(ellipseIn:CGRect(x:x,y:36-rise*max(0,36-y),width:d,height:d)),with:.color(chalk.opacity(level*phase*0.85)))
            }
            ctx.stroke(glass,with:.color(chalk),style:StrokeStyle(lineWidth:2.2,lineJoin:.round))
            if level > 0 {
                let f = 0.74+0.26*level*phase
                for i in 0..<5 {
                    let h = [8.0,11,9,12,8][i]*f
                    ctx.fill(Path(ellipseIn:CGRect(x:16+(Double(i)-2)*5.6*f-4*f,y:min(39,y+3)-h,width:8*f,height:h+Double(i%2)*1.4)),with:.color(chalk))
                }
            }
        }.aspectRatio(32/42,contentMode:.fit)
    }
}
struct Sign:View {
    let c:TileContext
    @ObservedObject var model = Tavern.shared
    var body:some View {
        let w = c.size.width, h = c.size.height
        let top = c.isPreview ? (c.previewState == .sample ? flight.first : nil) : model.state.chart?.rows.first
        let failed = c.isPreview ? c.previewState == .failed : model.errors.contains(model.state.key)
        let loading = c.isPreview ? c.previewState == .loading : model.busy.contains(model.state.key)
        let label = failed ? "Retry" : loading ? "Loading" : "Open"
        let tiny = w < 48
        let shape = RoundedRectangle(cornerRadius:min(13,h*0.22))
        HStack(spacing:w < 57 ? 1 : 3) {
            Pint(level:top.map { min(1,Double($0.count)/Double(model.state.days*25000)) } ?? (loading ? 0.35 : 0))
                .frame(width:tiny ? w-10 : w < 57 ? 11 : min(w*(w < 70 ? 0.28 : 0.32),h*0.68))
                .overlay { if top == nil && tiny { Image(systemName:failed ? "exclamationmark.circle.fill" : loading ? "clock.fill" : "arrow.up.circle.fill").font(.system(size:12)).background(board,in:Circle()) } }
            if !tiny {
                VStack(spacing:0) {
                    if let top {
                        Text(top.short).font(.system(size:max(10.3,min(h*0.38,w*0.19)),weight:.heavy,design:.rounded)).foregroundStyle(gold)
                        if h >= 52 { Text(failed ? "Saved" : w >= 120 && top.id.count <= 10 ? top.id : "installs").font(lettering(11)) }
                    } else {
                        Text(w < 85 && loading ? "Wait" : label).font(lettering(w < 57 ? 10 : w < 85 ? 11 : 15))
                    }
                }.lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .foregroundStyle(chalk).padding(.vertical,4).padding(.horizontal,w < 57 ? 3 : 4).frame(width:w,height:h)
        .background(c.isHovered ? Color(red:0.15,green:0.29,blue:0.25) : board,in:shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? gold : mint.opacity(0.4),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.91 : 0.97)
        .tileValue(top.map { "\($0.id), \($0.count) installs" } ?? label)
        .dmRefresh { if !c.isPreview { await model.start() } }
    }
}

struct Blackboard:View {
    let c:PopupContext
    @ObservedObject var model = Tavern.shared
    @State private var query = ""
    @State private var selected = ""
    @State private var copied = ""
    @Environment(\.accessibilityReduceMotion) var reduced
    var state:MenuState { model.state }
    var rows:[Pour] { c.isPreview ? (c.previewState == .sample ? flight : []) : state.chart?.rows ?? [] }
    var failed:Bool { c.isPreview ? c.previewState == .failed : model.errors.contains(state.key) }
    var loading:Bool { c.isPreview ? c.previewState == .loading : model.busy.contains(state.key) }
    var body:some View {
        let filtered = rows.filter{$0.matches(query)}
        let current = filtered.first(where:{$0.id == selected}) ?? filtered.first
        VStack(spacing:10) {
            HStack(spacing:14) {
                barley
                Text("Taproom Charts").font(lettering(30))
                barley.scaleEffect(x:-1,y:1)
            }
            HStack(spacing:4) {
                option("Formulae",false,state.days)
                option("Casks",true,state.days)
                Spacer()
                ForEach([30,90,365],id:\.self) { option("\($0) days",state.apps,$0) }
            }
            HStack {
                Image(systemName:"magnifyingglass")
                TextField("Search the top 20",text:$query).textFieldStyle(.plain)
                if !query.isEmpty {
                    Button { query = "" } label:{ Image(systemName:"xmark.circle.fill") }.accessibilityLabel("Clear search")
                }
            }.padding(.horizontal,10).frame(height:32).background(chalk.opacity(0.09),in:RoundedRectangle(cornerRadius:8))
            HStack {
                Text(state.apps ? "Top 20 apps" : "Top 20 tools & dependencies")
                Spacer()
                Text(rows.isEmpty ? "Installs" : failed ? "Saved · \(state.chart?.end ?? "Offline")" : "Installs · \(c.isPreview ? "2026-12-22" : state.chart?.end ?? "Daily")")
            }.font(lettering(13)).foregroundStyle(mint)
            if let current {
                ScrollView {
                    LazyVStack(spacing:2) {
                        ForEach(filtered) { item in
                            Button { selected = item.id } label:{
                                HStack(spacing:10) {
                                    Text(String(item.number)).font(lettering(16)).foregroundStyle(gold).frame(width:25)
                                    Serving(level:item.fraction(rows.first?.count ?? 1),animate:!c.isPreview && !reduced)
                                        .frame(width:26,height:34)
                                    Text(item.id).font(lettering(17)).lineLimit(1).minimumScaleFactor(0.72)
                                    Spacer(minLength:2)
                                    Text(item.count.formatted()).font(.system(size:15,weight:.bold,design:.rounded).monospacedDigit()).fixedSize()
                                    Image(systemName:current.id == item.id ? "checkmark" : "chevron.right").foregroundStyle(gold).frame(width:14)
                                }.padding(.horizontal,8).frame(height:43)
                                .background(current.id == item.id ? mint.opacity(0.15) : .clear,in:RoundedRectangle(cornerRadius:7)).contentShape(Rectangle())
                            }
                        }
                    }.padding(.trailing,8)
                }.id(state.key+query)
                card(current)
            } else {
                Spacer()
                Pint(level:loading ? 0.45 : 0).frame(height:76)
                Text(!rows.isEmpty ? "No matches on this menu" : failed ? "Couldn’t load the chart" : loading ? "Pouring the top 20" : "The board is ready").font(lettering(21))
                Text(!rows.isEmpty ? "Try another package name." : failed ? "Check your connection and network permission." : "Daily install counts for the past \(state.days) days").foregroundStyle(mint)
                if !loading {
                    Button(!rows.isEmpty ? "Clear search" : failed ? "Try again" : "Load chart") {
                        if rows.isEmpty { Task { await model.load() } } else { query = "" }
                    }.padding(8).background(gold,in:Capsule()).foregroundStyle(board)
                }
                Spacer()
            }
        }.font(.system(size:14)).foregroundStyle(chalk).buttonStyle(.plain).padding(20)
        .frame(width:c.size.width,height:c.size.height)
        .background {
            LinearGradient(colors:[board,Color(red:0.035,green:0.095,blue:0.10)],startPoint:.topLeading,endPoint:.bottomTrailing)
            RoundedRectangle(cornerRadius:14).strokeBorder(mint.opacity(0.4),style:StrokeStyle(lineWidth:1.5,dash:[17,2,3,1])).padding(6)
        }.environment(\.locale,Locale(identifier:"en_US"))
    }
    var barley:some View {
        Canvas { ctx,size in
            for i in 0..<5 {
                for side in [-1.0,1.0] {
                    var p = Path()
                    let x = Double(i)*9+5
                    p.move(to:.init(x:x,y:11+side*8))
                    p.addQuadCurve(to:.init(x:x+10,y:11+side),control:.init(x:x,y:11))
                    p.addQuadCurve(to:.init(x:x,y:11+side*8),control:.init(x:x+8,y:11+side*8))
                    ctx.fill(p,with:.color(gold))
                }
            }
        }.frame(width:54,height:22)
    }
    func option(_ title:String,_ apps:Bool,_ days:Int)->some View {
        let active = title.hasSuffix("days") ? days == state.days : apps == state.apps
        return Button { selected = ""; query = ""; model.choose(apps,days) } label:{
            Text(title).font(lettering(14)).padding(.horizontal,9).frame(height:32)
                .foregroundStyle(active ? board : chalk).background(active ? gold : chalk.opacity(0.07),in:RoundedRectangle(cornerRadius:7))
        }
    }
    func card(_ item:Pour)->some View {
        let token = state.key+":"+item.id
        let info = c.isPreview ? Notes(desc:"Retrieve files over HTTP, HTTPS and FTP",homepage:"https://www.gnu.org/software/wget/") : state.notes[token]
        let command = item.command(state.apps)
        return VStack(alignment:.leading,spacing:6) {
            HStack {
                Text(item.id).font(lettering(18)).foregroundStyle(gold).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                Button {
                    Task {
                        do { try await DM.copy(command); copied = command }
                        catch { copied = "error" }
                        try? await Task.sleep(for:.seconds(1.6))
                        if copied == command || copied == "error" { copied = "" }
                    }
                } label:{
                    Label(copied == command ? "Copied" : copied == "error" ? "Retry copy" : "Copy command",systemImage:copied == command ? "checkmark" : "doc.on.doc")
                        .font(.system(size:12,weight:.bold)).padding(7).foregroundStyle(board).background(gold,in:RoundedRectangle(cornerRadius:7))
                }.fixedSize()
            }
            Text(command).font(.system(size:13,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.8).textSelection(.enabled)
            ScrollView {
                VStack(alignment:.leading,spacing:4) {
                    if let info {
                        Text(info.desc ?? "No description available")
                        Text(verbatim:info.homepage ?? "No homepage listed").foregroundStyle(mint).textSelection(.enabled)
                    } else if model.errors.contains(token) {
                        Button("Details unavailable · Retry") { Task { await model.detail(item) } }
                    } else { Text("Loading package details") }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.font(.system(size:13)).frame(height:52)
        }.padding(12).background(chalk.opacity(0.065),in:RoundedRectangle(cornerRadius:10))
        .task(id:token+String(state.chart?.fetched.timeIntervalSince1970 ?? 0)) { if !c.isPreview { await model.detail(item) } }
    }
}
struct Serving:View {
    let level:Double
    let animate:Bool
    @State var poured = false
    var body:some View {
        Pint(level:level,phase:poured || !animate ? 1 : 0)
            .onAppear { if animate { withAnimation(.easeOut(duration:1.35)) { poured = true } } }
    }
}
