import SwiftUI
import DockMagicKit

let ink = Color(red:0.02,green:0.19,blue:0.34)
let pool = Color(red:0,green:0.42,blue:0.71)
let ice = Color(red:0.86,green:0.96,blue:1)
let red = Color(red:0.89,green:0.13,blue:0.2)
func clubFont(_ s:CGFloat)->Font { .system(size:s,weight:.heavy,design:.rounded) }

struct Diver: View {
    let mood:String
    var time:Double = 0
    var body:some View {
        Canvas { ctx,size in
            let k = min(size.width,size.height)/100
            ctx.translateBy(x:size.width/2,y:size.height/2)
            ctx.scaleBy(x:k,y:k)
            ctx.translateBy(x:-50,y:-50)
            func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color) {
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
            }
            func line(_ points:[CGPoint],_ color:Color,_ w:Double) {
                var p = Path()
                p.addLines(points)
                ctx.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
            }
            let a = time * 1.65
            let base = ctx
            ctx.translateBy(x:50+(mood == "Brr" ? 1.2*sin(9*time) : 0),y:49+4*sin(a))
            ctx.rotate(by:.degrees(-6+3*sin(a+0.6)))
            ctx.translateBy(x:-50,y:-49)
            oval(11,44,78,18,ink)
            oval(14,46,72,13,.orange)
            oval(17,9,66,73,ink)
            oval(21,13,58,65,Color(red:1,green:0.79,blue:0.54))
            oval(19,10,62,41,red)
            line([.init(x:50,y:14),.init(x:50,y:34)],.white,8)
            line([.init(x:21,y:36),.init(x:79,y:36)],ink,11)
            line([.init(x:21,y:35),.init(x:79,y:35)],.white,7)
            line([.init(x:21,y:49),.init(x:79,y:49)],ink,6)
            for x:Double in [36,64] {
                oval(x-14,37,28,23,ink)
                oval(x-10,41,20,15,.white)
                if mood == "Lovely" {
                    line([.init(x:x-5,y:50),.init(x:x,y:46),.init(x:x+5,y:50)],ink,3.5)
                } else {oval(x-3,44,7,9,ink)}
                oval(x-5,61,8,4,.pink.opacity(0.55))
            }
            if mood == "Brr" {
                line((0...4).map{CGPoint(x:42+4*$0,y:68-4*($0%2))},ink,4)
            } else if mood == "Lovely" {oval(43,62,14,10,ink);oval(46,67,8,4,red)}
            else {line([.init(x:44,y:64),.init(x:50,y:67),.init(x:56,y:64)],ink,4)}
            ctx = base
            for j in 0...1 {
                var p = [CGPoint]()
                for i in 6...94 {
                    let y = Double(79+j*11)+3*sin(Double(i)*0.15-a+Double(j))
                    p.append(CGPoint(x:Double(i),y:y))
                }
                line(p,j == 0 ? .white : .cyan,6)
            }
        }.aspectRatio(1,contentMode:.fit)
    }
}
struct SeaDip:DockWidget {
    let id = "sea-dip", name = "Sea Dip", symbol = "figure.pool.swim"
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var tileWidth:TileWidth {.wide}
    var refreshInterval:TimeInterval? {10800}
    var popupSizing:PopupSizing {
        let s = CGSize(width:414,height:396)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Brr","Lovely","Town search"]}
    func tile(_ c:TileContext)->some View { Badge(c:c) }
    func popup(_ c:PopupContext)->some View { Sheet(c:c) }
}
func demo(_ example:String?)->Report {
    let town = Town(id:1,name:"Brighton",timezone:"Europe/London",admin1:"England",country:"United Kingdom",latitude:50.82,longitude:-0.14)
    let w = example == "Brr" ? 9.6 : example == "Lovely" ? 24.2 : 18.4
    let d = Date(timeIntervalSince1970:1782907200)
    let keys = ["06-28","06-29","06-30","07-01","07-02","07-03","07-04"]
    var days = [String:Double]()
    for (i,v) in [-1.2,-0.7,-0.8,0.1,0.6,1,0.8].enumerated(){days["2026-"+keys[i]]=w+v}
    return Report(town:town,water:w,air:21.5,waves:0.65,days:days,fetched:d)
}
struct Badge:View {
    let c:TileContext
    @ObservedObject var m = DipModel.shared
    var body:some View {
        let r = c.isPreview ? (c.previewState != .loading && c.previewState != .empty && c.previewState != .failed ? demo(c.previewExample) : nil) : m.club.report
        let loading = c.isPreview ? c.previewState == .loading : m.busy
        let failed = c.isPreview ? c.previewState == .failed : !m.message.isEmpty
        let mood = r.map{m.club.mood($0.water)} ?? "Nice"
        let old = !c.isPreview && (m.stale || (r?.fetched.timeIntervalSinceNow ?? 0) < -11100)
        let value = r.map{String(Int($0.water.rounded()))+"°"} ?? (loading ? "Wait" : failed ? "Oops" : "Pick")
        let w = c.size.width, h = c.size.height
        let tall = w >= 76 && h >= 46
        let face = min(h-5,w*(w < 60 ? 0.39 : 0.46))
        let shape = RoundedRectangle(cornerRadius:h*0.25)
        HStack(spacing:0){
            if w >= 49 && (r != nil || w >= 62) {
                DMAnimation(c,fps:12){ t in Diver(mood:mood,time:t) }.frame(width:face,height:face)
            }
            VStack(spacing:0) {
                Text(r == nil && tall ? (loading ? "Please" : failed ? "Try" : "Pick") : value)
                    .font(clubFont(max(12,min(h*0.46,w*(r == nil ? 0.17 : 0.25)))))
                    .minimumScaleFactor(0.65)
                if tall {
                    Text(r != nil ? (old ? "Saved" : mood) : loading ? "wait" : failed ? "again" : "town")
                        .font(clubFont(max(10,min(h*0.2,w*0.13)))).minimumScaleFactor(0.8)
                }
            }.lineLimit(1).frame(maxWidth:.infinity)
        }
        .foregroundStyle(.white).padding(.horizontal,4)
        .frame(width:w,height:h)
        .background(c.isPressed ? ink : c.isHovered ? pool.opacity(0.78) : pool)
        .overlay(alignment:.bottom){Rectangle().fill(old ? Color.orange : red).frame(height:max(2,h*0.07))}
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPopupOpen ? Color.cyan : .white,lineWidth:c.isPopupOpen ? 3 : 1.3))
        .scaleEffect(c.isPressed ? 0.93 : 0.98)
        .tileValue(r == nil ? "Choose a town" : "\(value) Celsius, \(old ? "saved" : mood)")
        .dmRefresh { if !c.isPreview {await m.refresh()} }
    }
}
struct Sheet:View {
    let c:PopupContext
    @ObservedObject var m = DipModel.shared
    var report:Report? {
        if !c.isPreview {return m.club.report}
        if c.previewState == .empty || c.previewState == .loading || c.previewState == .failed {return nil}
        return demo(c.previewExample)
    }
    var body:some View {
        let busy = c.isPreview ? c.previewState == .loading : m.busy
        let error = c.isPreview ? (c.previewState == .failed ? "Couldn’t load conditions. Try again." : "") : m.message
        let towns = c.previewExample == "Town search" ? [demo(nil).town] : m.matches
        VStack(spacing:10){
            HStack {
                Text("Sea Dip").italic().font(clubFont(26))
                VStack(spacing:3){Rectangle();Rectangle()}.foregroundStyle(red).frame(height:9)
                Text("SWIM CLUB").tracking(1.3).font(clubFont(12))
            }.foregroundStyle(pool)
            HStack {
                Image(systemName:"magnifyingglass")
                TextField("",text:Binding(get:{m.club.query},set:{m.club.query=String($0.prefix(100));m.matches=[];m.message=""}),prompt:Text("Coastal town").foregroundColor(ink.opacity(0.6)))
                    .textFieldStyle(.plain).font(.system(size:15,weight:.medium))
                    .onSubmit {Task{await m.search()}}
                Button(busy ? "Loading" : "Find"){Task{await m.search()}}
                    .padding(.horizontal,16).frame(height:30).background(pool,in:Capsule()).foregroundStyle(.white)
            }.buttonStyle(.plain).disabled(busy || !m.ready && !c.isPreview)
            .padding(.leading,12).padding(.trailing,4).frame(height:38).background(.white,in:Capsule())
            if !towns.isEmpty {
                VStack {
                    HStack {Text("Choose your town");Spacer();Button("Cancel"){m.matches=[]}.buttonStyle(.plain).foregroundStyle(pool)}
                    ScrollView {
                        ForEach(towns){ t in
                            Button {Task{await m.load(t)}} label:{
                                HStack {Text(t.title);Spacer();Image(systemName:"chevron.right")}.padding(10).background(.white,in:RoundedRectangle(cornerRadius:10))
                            }.buttonStyle(.plain)
                        }
                    }
                }.frame(height:190)
            } else {
                TimelineView(.periodic(from:.now,by:60)){ clock in
                    let now = c.isPreview ? demo(nil).fetched : clock.date
                    VStack(spacing:8){
                        HStack {
                            Text(report?.town.name ?? (error.isEmpty ? (busy ? "Checking the coast" : "Where do you swim?") : error))
                                .foregroundStyle(error.isEmpty ? ink : red).lineLimit(1).minimumScaleFactor(0.85)
                            Spacer()
                            if let r = report {
                                let minutes = max(0,Int(now.timeIntervalSince(r.fetched)/60))
                                let age = minutes < 60 ? "\(minutes) min ago" : "\(minutes/60) hr ago"
                                Text((m.stale || minutes > 185 ? "Saved · " : "") + age).font(clubFont(12)).fixedSize()
                                Button {Task{await m.load(r.town)}} label:{Image(systemName:"arrow.clockwise").frame(width:24,height:24)}.buttonStyle(.plain).accessibilityLabel("Refresh").disabled(busy)
                            }
                        }.frame(height:24)
                        HStack(spacing:10) {
                            let mood = report.map{m.club.mood($0.water)} ?? "Nice"
                            DMAnimation(c,fps:12){ t in Diver(mood:mood,time:t) }.frame(width:82,height:82)
                            if let r = report {
                                VStack(spacing:0){
                                    Text("Water").font(clubFont(13))
                                    Text(String(format:"%.1f°C",r.water)).font(clubFont(32)).minimumScaleFactor(0.75)
                                    Text(mood+"!").font(clubFont(15))
                                }.frame(maxWidth:.infinity)
                                VStack(spacing:10){
                                    metric("Air",r.air.map{String(format:"%.1f°C",$0)})
                                    metric("Waves",r.waves.map{String(format:"%.2f m",$0)})
                                }.frame(width:126)
                            } else {
                                VStack(alignment:.leading,spacing:4){
                                    Text(busy ? "Checking the water" : "Pick your beach").font(clubFont(19))
                                    Text("Search for a town to see water, air and wave conditions.").font(.system(size:14,weight:.medium)).fixedSize(horizontal:false,vertical:true)
                                }
                                Spacer()
                            }
                        }.foregroundStyle(.white).padding(.horizontal,12).frame(height:92).background(pool,in:RoundedRectangle(cornerRadius:18))
                        if let r = report {
                            VStack(spacing:3) {
                                Text(error.isEmpty ? "Sea temperature at local noon · °C" : error).font(clubFont(12)).foregroundStyle(error.isEmpty ? ink : red)
                                let week = r.week(now)
                                HStack(spacing:3) {
                                    ForEach(0..<7,id:\.self){ i in
                                        VStack(spacing:1){
                                            Text(week[i].0).font(clubFont(11))
                                            Text(week[i].1.map{String(format:"%.1f°",$0)} ?? "—").font(clubFont(14))
                                        }.frame(maxWidth:.infinity).frame(height:37)
                                        .foregroundStyle(i == 3 ? Color.white : ink).background(i == 3 ? pool : .white,in:RoundedRectangle(cornerRadius:9))
                                    }
                                }
                            }
                        } else {
                            Text("Set your comfort limits below. The swimmer shivers below Nice and beams at Lovely.").multilineTextAlignment(.center).padding(.horizontal,12).frame(height:55)
                        }
                    }.frame(height:190)
                }
            }
            HStack(spacing:12){
                limit("Nice from",$m.club.nice,0...(m.club.lovely-1))
                limit("Lovely from",$m.club.lovely,(m.club.nice+1)...35)
            }.disabled(!m.ready && !c.isPreview)
        }.padding(16).font(clubFont(14)).foregroundStyle(ink).frame(maxWidth:.infinity,maxHeight:.infinity).background(ice).environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en"))
    }
    func metric(_ label:String,_ value:String?)->some View {
        HStack{Text(label).font(clubFont(13));Spacer();Text(value ?? "No data").font(clubFont(16))}.lineLimit(1).minimumScaleFactor(0.8)
    }
    func limit(_ title:String,_ n:Binding<Int>,_ range:ClosedRange<Int>)->some View {
        VStack(spacing:3){
            Text(title).font(clubFont(12)).foregroundStyle(pool)
            HStack {
                ForEach([-1,0,1],id:\.self){ i in
                    if i == 0 {Text("\(n.wrappedValue)°C").font(clubFont(18)).frame(maxWidth:.infinity)}
                    else {
                        Button {n.wrappedValue += i} label:{
                            Image(systemName:i<0 ? "minus":"plus").frame(width:30,height:30).background(ice,in:Circle())
                        }.buttonStyle(.plain).disabled(!range.contains(n.wrappedValue+i)).accessibilityLabel((i<0 ? "Lower ":"Raise ")+title)
                    }
                }
            }
        }.padding(8).background(.white,in:RoundedRectangle(cornerRadius:14))
    }
}
