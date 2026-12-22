import DockMagicKit
import SwiftUI

struct AntGallery: DockWidget {
    let id = "ant-gallery"
    let name = "Ant Gallery"
    let symbol = "ant.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        PopupSizing(preferred:CGSize(width:550,height:472),min:CGSize(width:500,height:434),max:CGSize(width:640,height:526))
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Diary","Lower level","Carrying","Ten years","Long diary"] }
    func tile(_ c: TileContext) -> some View { AntGalleryTile(c:c) }
    func popup(_ c: PopupContext) -> some View { AntGalleryPopup(c:c) }
}

struct AntGalleryTile: View {
    let c: TileContext
    @ObservedObject var farm = Farm.shared

    var body: some View {
        let h = Double(c.size.height)
        let rim = max(2.1,min(6,h*0.092))
        let preview = c.isPreview
        let state = c.previewState
        let sample = preview && (state == .empty || state == .loading || state == .failed)
        let colony = farm.colony
        let knock = farm.knock
        let small = min(h,c.size.width) < 33
        let open = c.isPopupOpen
        ZStack {
            Oak(rim:rim)
            GeometryReader { proxy in
                let w = Double(proxy.size.width), height = Double(proxy.size.height)
                let long = w>height*1.51
                let tiny = height<25 || w<36
                let first = Trail([p(w*0.46,height*0.16),p(w*0.43,height*0.43),p(w*0.62,height*0.55),p(w*0.81,height*0.78)])
                let second = Trail([p(w*0.45,height*0.42),p(w*0.31,height*0.62),p(w*0.1,height*0.72)])
                let across = Trail([p(w*0.08,height*0.58),p(w*0.48,height*0.53),p(w*0.91,height*0.64)])
                let count = tiny ? (w>43 ? 2 : 1) : (long && height>35 ? 3 : 2)
                let scale = tiny && w<43 ? min(0.87,height*0.052) : min(1.43,max(0.68,height*0.022))
                Canvas { g,size in
                    let box = CGRect(origin:.zero,size:size)
                    g.wash(Path(box),[0xd48843,0x8a3d1d,0x532115],.zero,p(0,height))
                    var rng = Grain()
                    for i in 0..<Int(w*height/17) {
                        let x = rng.next()*w, y = rng.next()*height
                        let r = 0.4+rng.next()*0.65
                        g.oval(x,y,r,r*0.8,i%2 == 0 ? 0xffb855 : 0x361409,0.56)
                    }
                    g.wash(Path(CGRect(x:0,y:0,width:w,height:height*0.19)),[0x7db5af,0xe3ecc1],.zero,p(0,height*0.19))
                    for i in 0..<Int(w/3) {
                        let x = Double(i)*3
                        leaf(&g,p(x,height*0.21),p(x+rng.next()*5-3,height*(0.03+rng.next()*0.12)),3,i%2 == 0 ? 0x426728 : 0x95a938)
                    }
                    for (offset,color) in [(3.3,0x58200e),(1.7,0xd28035),(0.0,0xffce77)] {
                        for trail in tiny ? [across] : [first,second] {
                            g.stroke(trail.path(1),with:.color(ink(color)),style:StrokeStyle(lineWidth:14*scale+offset,lineCap:.round,lineJoin:.round))
                        }
                        if !tiny { g.oval(w*0.78,height*0.76,10*scale+offset/2,7.5*scale+offset/2,color) }
                    }
                }
                DMAnimation(c,fps:6) { seconds in
                    Canvas { g,_ in
                        let now = preview ? 6.5 : Date.now.timeIntervalSince1970
                        let alarm = preview ? 0 : burst(now-knock)
                        let age = preview ? (sample ? 0 : 12000) : colony?.age(now) ?? 0
                        if !tiny {
                            let rise = height*(0.047+min(0.095,age/90000))
                            for side in [-1.0,1.0] {
                                let x = w*0.46+side*scale*6.5
                                let y = height*0.21
                                let tip = p(x+side*rise*0.38,y-rise)
                                g.patch([p(x,y),tip,p(x+side*rise*1.9,y)],0xb56629)
                                g.line([tip,p(x+side*rise*1.9,y)],0xf2a849,1.4)
                                g.oval(x+side*rise*0.62,y-rise*0.38,rise*0.28,rise*0.21,0x874417)
                            }
                        }
                        for i in 0..<count {
                            let trail = tiny ? across : (i==1 ? second : first)
                            let t = preview ? 6.5 : seconds
                            let wave = sin(t*0.71+Double(i)*2.1)
                            let center = tiny ? (count == 1 ? 0.5 : i == 0 ? 0.25 : 0.75) : [count>2 ? 0.25 : 0.73,0.60,0.78][i]
                            let travel = tiny ? (count == 1 ? min(0.15,max(0.04,(w-20*scale)/w*0.45)) : 0.047) : count>2 ? 0.085 : 0.135
                            let fraction = center+travel*wave+(i%2 == 0 ? -0.18 : 0.18)*alarm
                            let forward = cos(t*0.71+Double(i)*2.1)>0
                            let lo = tiny ? (count == 1 ? 0.5-travel : 0.19) : (i==1 ? 0.34 : 0.16)
                            let hi = tiny ? (count == 1 ? 0.5+travel : 0.81) : (i==1 ? 0.74 : 0.865)
                            walker(g,trail,trail.length*min(hi,max(lo,fraction)),scale,t*11,forward)
                        }
                    }
                }
                Canvas { g,_ in
                    g.patch([p(0,0),p(w*0.29,0),p(0,height*0.69)],0xfffdf7,0.18)
                    g.line([p(w*0.86,1),p(w-1,1),p(w-1,height*0.4)],0xffffff,1,0.65)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius:rim*0.45))
            .padding(rim)
        }
        .overlay(RoundedRectangle(cornerRadius:rim).strokeBorder(open ? ink(0xa4fada) : .white.opacity(c.isHovered ? 0.94 : 0.15),lineWidth:open ? 2 : 1))
        .brightness(c.isHovered ? 0.08 : 0)
        .padding(small ? 1.4 : 2)
        .scaleEffect(c.isPressed ? 0.89 : 1)
        .tileValue(farm.issue ? "Storage unavailable" : "Living ant farm")
        .task { if !preview { await farm.load() } }
    }
}

let parchment = ink(0xffefc9)
let forest = ink(0x18483b)
let umber = ink(0x6d4023)
let dark = ink(0x362317)

struct AntGalleryPopup: View {
    let c: PopupContext
    @ObservedObject var farm = Farm.shared
    @State private var diary = false
    @State private var floor = 0
    @State private var page = 0
    @State private var spot = p(250,150)

    var preview: Bool { c.isPreview }
    var showDiary: Bool { preview ? (c.previewExample == "Diary" || c.previewExample == "Long diary") : diary }
    var sample: Colony {
        var colony = Colony(founded:1735600000)
        if c.previewState != .empty && c.previewState != .loading && c.previewState != .failed {
            for i in 0..<13 { colony.feed(at:colony.founded+Double(i)*60) }
            if c.previewExample == "Carrying" { colony.feed(at:colony.founded+11995) }
        }
        return colony
    }

    var body: some View {
        let saved = preview ? sample : farm.colony
        let loading = preview ? c.previewState == .loading : saved == nil && !farm.issue
        let issue = preview ? c.previewState == .failed : farm.issue
        let colony = saved ?? Colony(founded:Date.now.timeIntervalSince1970)
        let offset = c.previewExample == "Ten years" || c.previewExample == "Long diary" ? 315360000.0 : preview && c.previewExample == "Lower level" ? 143000.0 : colony.stored == 0 ? 0 : 12000.0
        TimelineView(.periodic(from:.now,by:1)) { tick in
            let now = preview ? colony.founded+offset : tick.date.timeIntervalSince1970
            let depth = colony.depth(now)
            let level = preview ? depth : min(depth,floor)
            let food = colony.settled(at:now)
            let nest = Nest(colony,now,level)
            let waiting = food.trips.count>=3 || now-(food.trips.last ?? food.latestDrop ?? -2)<1.5
            VStack(spacing:0) {
                header(colony,now,loading,issue)
                if showDiary {
                    journal(colony,now)
                } else {
                    habitat(nest,food.trips,now)
                }
                if issue || loading {
                    HStack {
                        Image(systemName:loading ? "hourglass" : "exclamationmark.triangle.fill")
                            .foregroundStyle(umber)
                        Text(loading ? "Opening the colony…" : saved == nil || preview ? "Can’t read the colony." : "Changes aren’t saved yet.")
                        Spacer()
                        if issue {
                            Button("Retry") {
                                if farm.colony == nil { Task { await farm.load() } }
                                else { farm.save() }
                            }.buttonStyle(.plain).foregroundStyle(forest)
                        }
                    }.font(.system(size:14,weight:.semibold)).padding(.horizontal,20).frame(height:91)
                } else {
                    if !showDiary {
                        details(nest,food)
                    }
                    HStack(spacing:10) {
                        kitButton("Drop crumb","plus.circle.fill",true) {
                            floor = 0
                            diary = false
                            farm.drop()
                        }
                        .disabled(waiting).opacity(waiting ? 0.59 : 1)
                        kitButton("Tap glass","hand.tap",false) {
                            diary = false
                            knock(at:p(248,150))
                        }
                        kitButton(showDiary ? "Colony" : "Diary",showDiary ? "ant.fill" : "book.closed.fill",false) {
                            page = 0
                            diary.toggle()
                        }
                    }
                    .padding(.horizontal,14)
                    .padding(.bottom,13)
                    .padding(.top,showDiary ? 12 : 0)
                }
            }
            .foregroundStyle(dark)
            .background(LinearGradient(colors:[ink(0xfff3d8),parchment,ink(0xedd4a1)],startPoint:.top,endPoint:.bottom))
            .overlay(Rectangle().strokeBorder(ink(0x603313),lineWidth:1))
            .padding(13)
            .background(Oak(rim:13))
            .padding(4)
        }
        .environment(\.locale,Locale(identifier:"en_US"))
        .task { if !preview { await farm.load() } }
    }

    func knock(at point: Pt) {
        spot = point
        farm.knock = Date.now.timeIntervalSince1970
    }

    func header(_ colony:Colony,_ now:Double,_ loading:Bool,_ issue:Bool) -> some View {
        HStack(spacing:11) {
            Canvas { g,_ in
                g.oval(23,23,23,23,0x18483b)
                g.stroke(Path(ellipseIn:CGRect(x:3,y:3,width:40,height:40)),with:.color(ink(0xd8bf7d)),lineWidth:1)
                ant(g,p(23,23),-0.7,1.87,0,color:0xffedb0)
            }.frame(width:46,height:46)
            VStack(alignment:.leading,spacing:2) {
                Text("Ant Gallery").font(.system(size:26,weight:.bold,design:.serif)).foregroundStyle(forest)
                if loading || (issue && (farm.colony == nil || preview)) {
                    Text("Colony records").font(.system(size:13))
                } else {
                    ViewThatFits(in:.horizontal) {
                        Text("Day \(colony.day(now))  ·  \(colony.workers(now)) workers  ·  \(colony.count(now)) chambers").fixedSize()
                        VStack(alignment:.leading,spacing:0) {
                            Text("Day \(colony.day(now))  ·  \(colony.workers(now)) workers")
                            Text("\(colony.count(now)) chambers")
                        }
                    }.font(.system(size:13,weight:.medium,design:.serif)).monospacedDigit()
                }
            }
            Spacer(minLength:4)
            if !loading && !issue {
                VStack(alignment:.trailing,spacing:3) {
                    Text("QUEEN’S STORES").font(.system(size:10.5,weight:.bold)).tracking(1).foregroundStyle(umber)
                    let stored = colony.settled(at:now).stored
                    HStack(spacing:5) {
                        Canvas { g,_ in crumb(&g,p(8,8),6.5) }.frame(width:16,height:16)
                        Text(stored == 1 ? "1 crumb" : "\(stored) crumbs").font(.system(size:18,weight:.bold,design:.serif)).monospacedDigit()
                    }
                }.fixedSize()
            }
        }.padding(.horizontal,15).frame(height:70)
    }

    func details(_ nest:Nest,_ food:Colony) -> some View {
        HStack(spacing:7) {
            if nest.last > 0 {
                arrow("chevron.left", "Go up",nest.level == 0) { floor = nest.level-1 }
            } else { Image(systemName:"leaf.fill") }
            Text(nest.level == 0 ? "Surface" : "Level \(nest.level+1)")
            if nest.last > 0 {
                arrow("chevron.right", "Go deeper",nest.level == nest.last) { floor = nest.level+1 }
                if nest.last>1 {
                    let atEnd = nest.level == nest.last
                    arrow(atEnd ? "backward.end.fill" : "forward.end.fill",atEnd ? "Surface" : "Newest level",false) {
                        floor = atEnd ? 0 : nest.last
                    }
                }
            }
            Spacer()
            if !food.trips.isEmpty {
                Image(systemName:"ant.fill")
                Text(food.trips.count == 1 ? "Carrying a crumb" : "Carrying \(food.trips.count) crumbs")
            } else {
                Text("Digging chamber \(nest.total+1)")
                GeometryReader { geo in
                    Capsule().fill(ink(0xcaa879))
                    Capsule().fill(forest).frame(width:geo.size.width*nest.progress)
                }.frame(width:65,height:6)
            }
        }.font(.system(size:13,weight:.semibold,design:.serif)).foregroundStyle(umber).padding(.horizontal,17).frame(height:37)
    }
    func arrow(_ icon:String,_ label:String,_ disabled:Bool,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Image(systemName:icon).frame(width:25,height:25).background(umber.opacity(0.1),in:Circle())
        }.buttonStyle(.plain).accessibilityLabel(label).disabled(disabled)
    }

    func kitButton(_ title:String,_ icon:String,_ main:Bool,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            HStack(spacing:7) {
                Image(systemName:icon)
                Text(title)
            }.font(.system(size:15,weight:.semibold,design:.serif)).frame(maxWidth:.infinity).frame(height:38)
              .foregroundStyle(main ? parchment : dark)
              .background(main ? forest : ink(0xffefce),in:RoundedRectangle(cornerRadius:8))
              .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(main ? forest : ink(0xb88953)))
              .shadow(color:umber.opacity(0.26),radius:0,y:1.5)
        }.buttonStyle(.plain)
    }

    func habitat(_ nest:Nest,_ trips:[Double],_ now:Double) -> some View {
        let alarm = farm.knock
        return GeometryReader { geo in
            let sx = geo.size.width/500, sy = geo.size.height/300
            ZStack {
                Landscape(level:nest.level,load:min(16,Int((Double(nest.total-3)+nest.progress)*2))).equatable()
                Canvas { g,_ in
                    g.scaleBy(x:sx,y:sy)
                    passages(&g,nest)
                }
                DMAnimation(c,fps:12) { seconds in
                    Canvas { g,_ in
                        g.scaleBy(x:sx,y:sy)
                        let time = preview ? now : Date.now.timeIntervalSince1970
                        activity(&g,nest,time,alarm,spot,trips,preview ? now.truncatingRemainder(dividingBy:86400) : seconds)
                    }
                }
                Canvas { g,size in
                    g.scaleBy(x:sx,y:sy)
                    g.patch([p(0,0),p(75,0),p(0,190)],0xffffff,0.10)
                    g.patch([p(86,0),p(100,0),p(0,252),p(0,222)],0xffffff,0.07)
                    g.line([p(5,38),p(5,5),p(97,5)],0xfffff4,2,0.48)
                    g.line([p(493,216),p(493,293),p(453,293)],0xfffff4,1.5,0.27)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { point in knock(at:p(point.x/sx,point.y/sy)) }
        }
        .clipShape(RoundedRectangle(cornerRadius:5))
        .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(ink(0x472510),lineWidth:2))
        .padding(.horizontal,12)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Ant colony behind glass. Tap to scatter the workers.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { knock(at:p(250,150)) }
    }

    func journal(_ colony:Colony,_ now:Double) -> some View {
        let entries = colony.diary(now)
        let pages = (entries.count+3)/4
        let index = min(page,pages-1)
        return VStack(alignment:.leading,spacing:6) {
            HStack {
                Image(systemName:"book.fill")
                Text("Colony diary")
                Spacer()
                if pages > 1 {
                    HStack(spacing:8) {
                        arrow("chevron.left","Newer entries",index == 0) { page = index-1 }
                        Text("\(index+1) of \(pages)")
                        arrow("chevron.right","Older entries",index+1 == pages) { page = index+1 }
                    }.font(.system(size:13,weight:.semibold))
                }
            }.font(.system(size:20,weight:.bold,design:.serif)).foregroundStyle(forest)
            VStack(alignment:.leading,spacing:0) {
                    ForEach(Array(entries.dropFirst(index*4).prefix(4))) { entry in
                        HStack(spacing:12) {
                            Image(systemName:entry.symbol).frame(width:28).foregroundStyle(umber)
                            VStack(alignment:.leading,spacing:3) {
                                Text("Day \(colony.day(entry.when))  ·  " + Self.stamp.string(from:Date(timeIntervalSince1970:entry.when)))
                                    .font(.system(size:12,weight:.semibold)).foregroundStyle(umber)
                                Text(entry.id).font(.system(size:15,design:.serif))
                            }
                        }.frame(maxHeight:72)
                        Divider().overlay(umber.opacity(0.25))
                    }
            }.frame(maxHeight:.infinity,alignment:.top)
            if colony.count(now)>37 {
                Text("Includes the 30 most recent chambers and founding milestones.").font(.system(size:12))
            }
        }.padding(15).background(ink(0xfff6df)).overlay(RoundedRectangle(cornerRadius:5).strokeBorder(ink(0xbe945e))).padding(.horizontal,13)
    }

    static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = "MMM d, yyyy  ·  HH:mm"
        return f
    }()
}
