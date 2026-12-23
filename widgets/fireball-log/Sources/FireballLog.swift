import DockMagicKit
import SwiftUI

struct FireballLog: DockWidget {
    let id = "fireball-log"
    let name = "Fireball Log"
    let symbol = "sparkles"
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var tileWidth:TileWidth {.extraWide}
    var refreshInterval:TimeInterval? {3600}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var popupSizing:PopupSizing {
        let size = CGSize(width:502,height:575)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Drawer(c:c)}
}

struct Face:View {
    let c:TileContext
    @ObservedObject var model = Ledger.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var travel:CGFloat = 0
    var body:some View {
        let data = c.isPreview ? Cabinet.preview(c.previewState) : model.cabinet
        let w = c.size.width,h = c.size.height
        let wide = w > h*1.7
        let full = h >= 54
        let event = data.list.first
        let days = c.isPreview ? 3 : event?.days(model.now) ?? 0
        let age = days == 0 ? "Today" : days == 1 ? "1 day ago" : "\(days) days ago"
        let short = days == 0 ? "Today" : "\(days)d ago"
        let label = event == nil ? data.status : (!wide && (w < 76 || days >= 10) ? short : age)
        let ratio = event?.ratio(data.peak) ?? 0.6
        let title = !data.status.isEmpty && event != nil ? "Saved" : "Fireball"
        let art = Meteor(ratio:ratio,seed:event?.stoneSeed ?? 9)
        let value = Text(label).font(.system(size:event == nil ? min(13,h*0.4) : min(32,h*0.34),weight:.bold,design:.serif))
            .minimumScaleFactor(0.43).lineLimit(1).foregroundStyle(ink)
        let energy = Text(event?.impact ?? "Fireball Log").font(.system(size:min(16,max(10,h*0.21)),weight:.bold)).minimumScaleFactor(0.65).lineLimit(1)
        ZStack {
            Surface()
            Group {
                if wide && full {
                    HStack(spacing:max(3,h*0.055)){
                        art.frame(width:w*0.35)
                        VStack(spacing:0){
                            Text(title == "Saved" ? "Fireball · saved" : "Latest fireball").font(.system(size:max(10,h*0.17),weight:.bold)).minimumScaleFactor(0.85).lineLimit(1).padding(.leading,9)
                            value
                            if event != nil {energy.foregroundStyle(rust)}
                        }.padding(.horizontal,3).frame(maxWidth:.infinity,maxHeight:.infinity).background(Slip())
                    }
                } else if full {
                    VStack(spacing:2){
                        HStack(spacing:3){
                            art
                            Text(title).font(.system(size:max(10,h*0.15),weight:.bold)).foregroundStyle(cream).padding(.trailing,3)
                        }.frame(height:h*0.33)
                        VStack(spacing:0){value
                            if event != nil {energy.foregroundStyle(rust)}
                        }.padding(.leading,9).padding(.trailing,2).frame(maxWidth:.infinity,maxHeight:.infinity).background(Slip())
                    }
                } else if !wide && w < 62 {
                    let tiny = w < 43
                    HStack(spacing:tiny ? 0 : 1){
                        art.frame(width:w*0.24)
                        VStack(spacing:tiny ? -1 : 0){
                            if let event {
                                Text(short).font(.system(size:tiny ? 10 : 12,weight:.bold))
                                Text(event.impact).font(.system(size:tiny ? 9.5 : 10,weight:.semibold)).foregroundStyle(rust)
                            } else {
                                Text(data.status).font(.system(size:10,weight:.bold))
                            }
                        }.fontWidth(tiny ? .compressed : .condensed)
                            .minimumScaleFactor(0.48).lineLimit(1)
                            .frame(maxWidth:.infinity,maxHeight:.infinity).background(cream)
                    }
                } else {
                    HStack(spacing:1.5){
                        art.frame(width:w*0.29)
                        VStack(spacing:0){
                            if h >= 47 || (!wide && h >= 39) {
                                Text(title).font(.system(size:10,weight:.bold)).minimumScaleFactor(0.85).lineLimit(1).padding(.leading,-6).padding(.top,6)
                            }
                            Text(label).font(.system(size:min(15,h*0.37),weight:.bold)).minimumScaleFactor(0.5).lineLimit(1)
                            if event != nil && h >= 31 {energy.foregroundStyle(rust)}
                        }.padding(.leading,9).padding(.trailing,2).frame(maxWidth:.infinity,maxHeight:.infinity).background(Slip())
                    }
                }
            }.foregroundStyle(ink).clipShape(RoundedRectangle(cornerRadius:4)).padding(full ? max(4,h*0.06) : (w < 43 ? 1 : 2))
            RoundedRectangle(cornerRadius:full ? 7 : 5).strokeBorder(c.isPressed ? .orange : c.isPopupOpen ? .yellow : c.isHovered ? cream : brass.opacity(0.72),lineWidth:w < 43 ? 1 : c.isPressed ? 3 : c.isHovered || c.isPopupOpen ? 2 : 1)
            if !reduce {
                Streak(progress:travel)
            }
        }.clipShape(RoundedRectangle(cornerRadius:full ? 7 : 5))
        .tileValue(event.map{ "Latest fireball, "+age+", "+$0.impact+" "+data.status } ?? data.status)
        .dmRefresh {if !c.isPreview {await model.load()}}
        .onChange(of:model.flash){_,_ in
            guard !reduce,c.dockVisible else{return}
            travel = 0
            withAnimation(.linear(duration:1.0),completionCriteria:.logicallyComplete){travel = 1} completion:{travel = 0}
        }
    }
}

struct TagStyle:ButtonStyle {
    var active = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.bold,design:.serif)).foregroundStyle(active ? cream : ink)
            .padding(.horizontal,12).frame(height:30)
            .background(RoundedRectangle(cornerRadius:5).fill(active ? felt : brass).shadow(color:.black.opacity(0.6),radius:1,y:2))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(cream.opacity(0.55)))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

struct Card:View {
    let item:Report
    let peak:Double
    var place:String {
        guard let lat = item.lat,let lon = item.lon else{return Report.missing}
        return String(format:"%.1f°%@  %.1f°%@",abs(lat),lat < 0 ? "S":"N",abs(lon),lon < 0 ? "W":"E")
    }
    var body:some View {
        let ratio = item.ratio(peak)
        HStack(spacing:0){
            VStack(spacing:1){
                Specimen(size:ratio,seed:item.stoneSeed).frame(width:76,height:69)
                Text(item.impact).font(.system(size:14,weight:.bold,design:.serif)).foregroundStyle(cream).minimumScaleFactor(0.75).lineLimit(1)
            }.frame(width:96,height:105).background(Well())
            VStack(alignment:.leading,spacing:6){
                Text(Report.formatter("MMM d, yyyy  ·  HH:mm:ss",local:true).string(from:item.date)).font(.system(size:17,weight:.bold,design:.serif))
                HStack(spacing:4){
                    ForEach(0..<10,id:\.self){ i in
                        Circle().fill(Double(i)<(ratio == 1 ? 10 : min(9,ceil(ratio*10))) ? rust : ink.opacity(0.14)).frame(width:10,height:10)
                    }
                }.accessibilityLabel("Energy compared with largest impact")
                Text("Speed   "+Report.show(item.speed,"km/s"))
                Text("Altitude   "+Report.show(item.altitude,"km"))
            }.font(.system(size:13,weight:.medium)).padding(.leading,14)
            Spacer(minLength:0)
            VStack(spacing:5){
                Globe(item:item).frame(width:65,height:65)
                Text(place).font(.system(size:11,weight:.semibold))
            }.frame(width:116)
        }.foregroundStyle(ink).background(Surface(paper:true))
        .overlay(Rectangle().strokeBorder(brass,lineWidth:1)).padding(4).background(ink).shadow(color:.black.opacity(0.5),radius:2,y:3)
    }
}

struct Drawer:View {
    let c:PopupContext
    @ObservedObject var model = Ledger.shared
    @State var energy = false
    var body:some View {
        let data = c.isPreview ? Cabinet.preview(c.previewState) : model.cabinet
        VStack(spacing:10){
            HStack {
                Text("Fireball Log").font(.system(size:26,weight:.bold,design:.serif))
                Spacer()
                if !data.list.isEmpty {
                    Button("Date"){energy = false}.buttonStyle(TagStyle(active:!energy))
                    Button("Energy"){energy = true}.buttonStyle(TagStyle(active:energy))
                }
                Button(model.busy ? "Checking" : "Refresh"){Task{await model.load()}}.buttonStyle(TagStyle()).disabled(model.busy)
            }
            if data.list.isEmpty {
                VStack(spacing:20){
                    Meteor(ratio:1).frame(width:186,height:128)
                    VStack(spacing:8){
                        Text(data.status).font(.system(size:22,weight:.bold,design:.serif))
                        Text(data.status == "Loading" ? "Checking for recent fireballs" : data.status == "Access denied" ? "Allow network access to read the log." : "Refresh to check for fireball reports.")
                    }.foregroundStyle(ink).padding(20).background(Surface(paper:true))
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(felt.gradient).overlay(Rectangle().strokeBorder(brass,lineWidth:3))
            } else {
                HStack {
                    Text("Impact in kilotons  ·  10 dots = largest impact")
                    Spacer()
                    Text("Local time")
                }.font(.system(size:13,weight:.medium))
                ScrollView {
                    LazyVStack(spacing:8){
                        ForEach(data.sorted(energy)){ item in Card(item:item,peak:data.peak) }
                    }.padding(.bottom,4)
                }.id(energy)
                if data.saved == nil && !data.status.isEmpty {Text(data.status+" · Saved reports").font(.system(size:12))}
                if let date = data.saved {
                    Text((data.status.isEmpty ? "Updated" : data.status+" · Last update")+" "+Report.formatter("MMM d, yyyy HH:mm",local:true).string(from:date)).font(.system(size:12))
                }
            }
        }.foregroundStyle(cream).padding(15).background(Surface())
    }
}


struct Streak:View,Animatable {
    var progress:CGFloat
    var animatableData:CGFloat {
        get {progress}
        set {progress = newValue}
    }
    static func head(_ progress:CGFloat, in size:CGSize)->CGPoint {
        let diagonal = max(1,hypot(size.width,size.height))
        let t = (progress*(1.47*diagonal+24)-12)/diagonal
        return CGPoint(x:size.width*(1-t),y:size.height*t)
    }
    var body:some View {
        Canvas { g,s in
            guard progress > 0,progress < 1 else{return}
            let point = Self.head(progress,in:s)
            let length = hypot(s.width,s.height)*0.47
            g.translateBy(x:point.x,y:point.y)
            g.rotate(by:.radians(-atan2(s.height,s.width)))
            var plume = Path()
            plume.addLines([.init(x:0,y:-2.9),.init(x:length,y:0),.init(x:0,y:2.9)])
            let colors = Gradient(colors:[.white,.yellow,.orange,rust.opacity(0)])
            g.fill(plume,with:.linearGradient(colors,startPoint:.zero,endPoint:.init(x:length,y:0)))
            for i in 1...6 {
                let x = length*(0.07+CGFloat(i)*0.115)
                let y = (i%2 == 0 ? 1.0 : -1.0)*(3.4+CGFloat(i)*0.7)
                let radius = 1.35-0.12*CGFloat(i)
                g.fill(Path(ellipseIn:CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius)),with:.color(i < 3 ? cream : .orange))
            }
            g.fill(Path(ellipseIn:CGRect(x:-11,y:-11,width:22,height:22)),with:.radialGradient(Gradient(colors:[.yellow,.orange.opacity(0.64),.clear]),center:.zero,startRadius:2,endRadius:11))
            g.fill(Path(ellipseIn:CGRect(x:-3,y:-3,width:6,height:6)),with:.color(.white))
        }.allowsHitTesting(false)
    }
}
