import DockMagicKit
import SwiftUI

let navy = Color(red:0.045,green:0.16,blue:0.25)
let gold = Color(red:1,green:0.82,blue:0.49)
let paper = Color(red:1,green:0.964,blue:0.86)
let inks = [0x096861,0xad392c,0x314d97,0x803e81,0x965009].map { n in
    Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
}
struct CapitalQuiz: DockWidget {
    let id = "capital-quiz"
    let name = "Capital Quiz"
    let symbol = "globe"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading] }
    var previewExamples:[String] { ["Passport","Typing","Stamped","Missed"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:452,height:444)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { Cover(c:c) }
    func popup(_ c: PopupContext) -> some View { Pages(c:c) }
}

struct Lace: Shape {
    func path(in rect:CGRect) -> Path {
        var path = Path()
        for j in 0..<10 {
            for i in 0...240 {
                let t = Double(i)*Double.pi/120
                let radius = rect.width * (0.34 + 0.15*cos(9*t + Double(j)*0.29))
                let p = CGPoint(x:rect.midX+radius*cos(t),y:rect.midY+radius*sin(t))
                if i == 0 { path.move(to:p) } else { path.addLine(to:p) }
            }
        }
        return path
    }
}
struct Cover:View {
    let c:TileContext
    @ObservedObject var model = Journal.shared
    var body:some View {
        let w = c.size.width, h = c.size.height
        let small = w < 47 || h < 30
        let wide = w >= 126
        let count = c.isPreview ? (c.previewState == .empty ? 0 : 18) : model.book.stamps.count
        let pending = c.isPreview ? c.previewState == .loading : !model.ready
        let number = "\(count)"
        TimelineView(.periodic(from:.now,by:60)) { time in
            let country = c.isPreview ? "Morocco" : atlas[daily(dayNumber(time.date))].name
            HStack(spacing:wide ? 9 : 0) {
                if w >= 203 && !pending {
                    Image(systemName:"globe").font(.system(size:min(h*0.51,40)))
                }
                VStack(spacing:h < 40 ? -3 : -1) {
                    if pending { Image(systemName:model.problem ? "exclamationmark.circle" : "globe").font(.system(size:min(32,h*0.43))) } else { Text(number).font(.system(size:min(42,h*(small ? 0.56 : wide ? 0.45 : 0.42)),weight:.bold,design:.serif)) }
                    if !small {
                        Text(count == 1 ? "Stamp" : "Stamps").font(.system(size:10,weight:.semibold))
                    }
                    if !wide && h >= 63 {
                        Text(country+"?").font(.system(size:11,weight:.medium)).foregroundStyle(paper)
                    }
                }
                if wide {
                    Rectangle().frame(width:1,height:h*0.56).opacity(0.5)
                    VStack(spacing:1) {
                        Text("Capital of").font(.system(size:11,weight:.medium))
                        Text(country+"?").font(.system(size:min(17,w*0.083),weight:.bold,design:.serif)).foregroundStyle(paper)
                    }
                }
            }
            .foregroundStyle(gold).lineLimit(1)
            .frame(width:w,height:h)
            .background(RoundedRectangle(cornerRadius:min(h*0.2,12)).fill(c.isPopupOpen ? inks[0] : navy)
                .overlay(RoundedRectangle(cornerRadius:min(h*0.2,12)).strokeBorder(gold.opacity(c.isHovered ? 1 : 0.52),lineWidth:c.isHovered ? 2 : 1)).padding(1))
            .brightness(c.isHovered ? 0.08 : 0)
            .scaleEffect(c.isPressed ? 0.91 : 1)
            .animation(.easeOut(duration:0.16),value:c.isPressed)
            .tileValue("\(count) stamps. Capital of \(country)?")
        }.task { if !c.isPreview { await model.load() } }
    }
}

struct Seal:View {
    let id:Int
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var landed = false
    var animate = false
    var body:some View {
        let color = inks[id % inks.count]
        VStack(spacing:3) {
            Text(atlas[id].name.count > 11 ? atlas[id].name : atlas[id].name.uppercased()).font(.system(size:11,weight:.bold,design:.rounded))
            Text(atlas[id].city).font(.system(size:12,weight:.semibold,design:.serif))
        }.lineLimit(1).minimumScaleFactor(0.91)
        .frame(width:100,height:45).padding(.horizontal,7)
        .foregroundStyle(color)
        .overlay {
            RoundedRectangle(cornerRadius:id%2==0 ? 11 : 21).stroke(color,lineWidth:1.8)
            RoundedRectangle(cornerRadius:id%2==0 ? 8 : 18).inset(by:3).stroke(color,style:StrokeStyle(lineWidth:0.85,dash:[2,1]))
        }
        .rotationEffect(.degrees(Double((id*7)%11-5) + 0.6))
        .scaleEffect(animate && !reduced && !landed ? 1.28 : 1)
        .opacity(animate && !reduced && !landed ? 0.15 : 1)
        .onAppear { withAnimation(.spring(duration:0.35,bounce:0.23)) { landed = true } }
    }
}
struct Pages:View {
    let c:PopupContext
    @ObservedObject var model = Journal.shared
    @State private var passport = false
    @FocusState var focus:Bool
    var book:ProgressBook {
        guard c.isPreview else { return model.book }
        var b = ProgressBook()
        b.start(3)
        b.options = [5,3,7,0]
        if c.previewState != .empty { b.stamps = Set([0,1,3,5,6,7,10,11]+Array(12...21)) }
        if c.previewExample == "Typing" { b.typing = true }
        if c.previewExample == "Stamped" { b.submit(atlas[b.current].city) }
        if c.previewExample == "Missed" { b.submit("London") }
        return b
    }
    var showing:Bool { c.isPreview ? c.previewExample == "Passport" : passport }
    var body:some View {
        VStack(spacing:0) {
            HStack(spacing:9) {
                Image(systemName:"globe").font(.system(size:23))
                Text("Capital Quiz").font(.system(size:21,weight:.bold,design:.serif))
                Spacer()
                forTab(false,"Quiz")
                forTab(true,"Passport")
            }.foregroundStyle(gold).padding(.horizontal,20).frame(height:60)
            VStack(spacing:0) {
                if c.isPreview ? c.previewState == .loading : !model.ready {
                    Spacer()
                    Lace().stroke(inks[0],lineWidth:0.65).frame(width:88,height:88)
                    Text(model.problem ? "Passport unavailable" : "Opening your passport").font(.headline).padding()
                    if model.problem { Button("Try again") { Task { await model.load() } } }
                    Spacer()
                } else if showing { collection(book) }
                else { quiz(book) }
            }.padding(.horizontal,20)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .foregroundStyle(navy)
            .background(paper)
            .overlay(alignment:.leading) {
                LinearGradient(colors:[navy.opacity(0.23),.clear,navy.opacity(0.1),.clear],startPoint:.leading,endPoint:.trailing).frame(width:13)
            }
            .clipShape(RoundedRectangle(cornerRadius:10))
            .padding([.horizontal,.bottom],9)
        }.font(.system(size:13,weight:.medium)).buttonStyle(.plain)
        .background(navy).environment(\.colorScheme,.light)
        .task { if !c.isPreview { await model.load(); if model.ready { model.book.start(dayNumber(Date())) } } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in
            if model.ready { model.book.start(dayNumber(Date())) }
        }
    }
    func forTab(_ value:Bool,_ label:String) -> some View {
        Button { passport = value } label:{
            Text(label).padding(.horizontal,13).frame(height:30)
                .foregroundStyle(showing == value ? navy : paper)
                .background(showing == value ? gold : Color.white.opacity(0.09),in:Capsule())
        }
    }
    func quiz(_ b:ProgressBook) -> some View {
        let place = atlas[b.current]
        return VStack(spacing:0) {
            HStack {
                Menu {
                    Button("Question of the day") { model.book.region = 0; model.book.isDaily = true; model.book.deal() }
                    Divider()
                    ForEach(regions.indices,id:\.self) { i in
                        Button(regions[i]) { model.book.select(i) }
                    }
                } label:{
                    HStack {
                        Image(systemName:"map")
                        Text(b.isDaily ? "Choose region" : regions[b.region])
                        
                    }.frame(height:32)
                }.menuStyle(.borderlessButton).menuIndicator(.visible).fixedSize()
                Spacer()
                HStack(spacing:2) {
                    ForEach([false,true],id:\.self) { mode in
                        Button { model.book.typing = mode; focus = mode } label:{
                            Text(mode ? "Type" : "Choices").padding(.horizontal,11).frame(height:26)
                                .foregroundStyle(mode == b.typing ? paper : navy)
                                .background(mode == b.typing ? navy : .clear,in:Capsule())
                        }
                    }
                }.padding(3).background(navy.opacity(0.08),in:Capsule())
            }.frame(height:60)
            Divider()
            HStack {
                ornament
                Spacer()
                VStack(spacing:6) {
                    Text("WHAT IS THE CAPITAL OF").tracking(1.3).font(.system(size:11,weight:.bold)).foregroundStyle(inks[0])
                    Text(place.name+"?").font(.system(size:32,weight:.bold,design:.serif)).lineLimit(1).minimumScaleFactor(0.68)
                }
                Spacer()
                ornament
            }.frame(height:106)
            Group {
                if let hit = b.result {
                    HStack(spacing:22) {
                        if hit { Seal(id:b.current,animate:!c.isPreview) }
                        else { Image(systemName:"arrow.counterclockwise").font(.system(size:31)).foregroundStyle(inks[1]) }
                        VStack(alignment:.leading,spacing:5) {
                            Text(hit ? "Correct!" : place.city).font(.system(size:22,weight:.bold,design:.serif))
                            Text(hit ? "In your passport" : "This one will come back.")
                        }
                    }
                } else if b.typing {
                    HStack {
                        TextField("Enter the capital",text:Binding(get:{ model.book.draft },set:{ model.book.draft = String($0.prefix(80)) })).textFieldStyle(.plain).font(.system(size:16)).focused($focus)
                            .onSubmit { model.book.submit(model.book.draft) }
                        Button { model.book.submit(model.book.draft) } label:{
                            Text("Check").padding(12).foregroundStyle(paper).background(navy,in:RoundedRectangle(cornerRadius:7))
                        }.disabled(normalized(b.draft).isEmpty)
                    }.padding(8).background(.white.opacity(0.72),in:RoundedRectangle(cornerRadius:9))
                } else {
                    LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:9) {
                        ForEach(Array(b.options.enumerated()),id:\.offset) { i,id in
                            Button { model.book.submit(atlas[id].city) } label:{
                                HStack {
                                    Text(String(i+1)).font(.system(size:12,weight:.bold)).foregroundStyle(inks[0])
                                    Text(atlas[id].city).font(.system(size:15,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                                    Spacer(minLength:0)
                                }.padding(.horizontal,12).frame(height:46)
                                .background(.white.opacity(0.58),in:RoundedRectangle(cornerRadius:9))
                                .overlay(RoundedRectangle(cornerRadius:9).stroke(navy.opacity(0.26)))
                            }.keyboardShortcut(KeyEquivalent(Character(String(i+1))),modifiers:[])
                        }
                    }
                }
            }.frame(height:112)
            Spacer()
            Divider()
            HStack {
                Label("\(b.stamps.count) of \(atlas.count) stamps",systemImage:"book.closed")
                Spacer()
                if model.problem { Button("Retry save") { model.save() } }
                else if b.result != nil {
                    Button { model.book.next() } label:{
                        Label("Next question",systemImage:"arrow.right").padding(.horizontal,13).frame(height:34).background(navy,in:Capsule()).foregroundStyle(paper)
                    }.keyboardShortcut(.defaultAction)
                } else {
                    Text(b.isDaily ? "Question of the day" : regions[place.region]).foregroundStyle(inks[0])
                }
            }.frame(height:56)
        }
    }
    var ornament:some View {
        Lace().stroke(inks[0].opacity(0.5),lineWidth:0.6).frame(width:65,height:65)
    }
    func collection(_ b:ProgressBook) -> some View {
        let ids = pool(b.page)
        let total = ids.filter { b.stamps.contains($0) }.count
        return VStack(spacing:0) {
            HStack {
                arrow(-1)
                Spacer()
                Text(regions[b.page]).font(.system(size:24,weight:.bold,design:.serif))
                Spacer()
                arrow(1)
            }.frame(height:52)
            Divider()
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:0) {
                ForEach(ids,id:\.self) { id in
                    Group {
                        if b.stamps.contains(id) { Seal(id:id) }
                        else {
                            Text(atlas[id].name).font(.system(size:12,weight:.medium))
                                .frame(width:112,height:45)
                                .overlay(RoundedRectangle(cornerRadius:12).stroke(navy.opacity(0.32),style:StrokeStyle(lineWidth:1,dash:[3,3])))
                                .foregroundStyle(navy.opacity(0.65))
                        }
                    }.frame(height:64)
                }
            }
            Spacer()
            Divider()
            HStack {
                Text(total == 0 ? "Answer correctly to earn a stamp" : "\(total) of \(ids.count) stamps")
                Spacer()
                Text("Page \(b.page) of 6")
            }.frame(height:48)
        }
    }
    func arrow(_ direction:Int) -> some View {
        Button { model.book.page = (model.book.page+5+direction)%6+1 } label:{
            Image(systemName:direction < 0 ? "chevron.left" : "chevron.right").frame(width:32,height:32).background(navy.opacity(0.08),in:Circle())
        }.accessibilityLabel(direction < 0 ? "Previous continent" : "Next continent")
    }
}
