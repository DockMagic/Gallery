import DockMagicKit
import SwiftUI

struct TurnKeeper: DockWidget {
    let id = "turn-keeper"
    let name = "Turn Keeper"
    let symbol = "person.2.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var popupSizing:PopupSizing {
        let s = CGSize(width:480,height:640)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["History","Setup"] }
    func tile(_ c:TileContext) -> some View { Face(c:c) }
    func popup(_ c:PopupContext) -> some View { Panel(c:c) }
}
let ink = Color(red:0.06,green:0.21,blue:0.23)
let paint = Color(red:0.12,green:0.41,blue:0.43)
let ivory = Color(red:1,green:0.96,blue:0.84)
let honey = Color(red:1,green:0.76,blue:0.32)
let metal = LinearGradient(colors:[ivory,honey,.brown,honey],startPoint:.topLeading,endPoint:.bottomTrailing)
func typeface(_ n:CGFloat) -> Font { .system(size:n,weight:.bold,design:.rounded) }

struct PaintedStrip: View {
    var radius: CGFloat = 9
    var body: some View {
        RoundedRectangle(cornerRadius:radius)
            .fill(LinearGradient(colors:[Color(red:0.32,green:0.65,blue:0.62),paint,paint,ink],
                                 startPoint:.top,endPoint:.bottom))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(.white.opacity(0.26),lineWidth:1))
            .shadow(color:.black.opacity(0.25),radius:1,y:2)
    }
}

// The bottom of the brass bend and the loop share a pivot at (16, 20).
struct Hook:View {
    var lit = false
    var body:some View {
        ZStack {
            if lit {
                Circle().fill(honey).frame(width:30,height:30)
                    .overlay(Circle().strokeBorder(ivory,lineWidth:1.5))
                    .shadow(color:honey,radius:4)
            }
            Capsule().fill(metal).frame(width:11,height:21).position(x:10,y:14)
            Circle().fill(ink).frame(width:3,height:3).position(x:10,y:8)
            let bend = Path { p in
                p.move(to:CGPoint(x:10,y:13))
                p.addCurve(to:CGPoint(x:23,y:13),control1:CGPoint(x:9,y:24),control2:CGPoint(x:24,y:24))
            }
            bend.stroke(ink.opacity(0.8),style:StrokeStyle(lineWidth:6,lineCap:.round))
            bend.stroke(metal,style:StrokeStyle(lineWidth:4.5,lineCap:.round))
            Circle().fill(metal).frame(width:8,height:8).position(x:23,y:13)
        }.frame(width:32,height:32).shadow(color:.black.opacity(0.35),radius:1,y:1)
    }
}

struct HangingPin: View {
    let index:Int
    let diameter:CGFloat
    var body:some View {
        ZStack(alignment:.top) {
            Capsule().strokeBorder(ink.opacity(0.72),lineWidth:4).frame(width:11,height:18)
            Capsule().strokeBorder(metal,lineWidth:2.6).frame(width:11,height:18)
            Pin(index:index).scaleEffect(diameter/36)
                .frame(width:diameter,height:diameter).padding(.top,13)
        }
    }
}
struct Pin:View {
    let index:Int
    var body:some View {
        let i = max(0,index) % 6
        let colors:[Color] = [.indigo,.pink,.orange,.blue,.green,.purple]
        Image(systemName:["moon.fill","heart.fill","sun.max.fill","drop.fill","leaf.fill","star.fill"][i])
            .font(typeface(19)).foregroundStyle(ivory).shadow(color:ink.opacity(0.5),radius:0.6,y:1)
            .frame(width:36,height:36).background(colors[i].gradient,in:Circle())
            .overlay(Circle().strokeBorder(metal,lineWidth:2.5))
            .overlay(Circle().trim(from:0.56,to:0.76).stroke(.white.opacity(0.55),lineWidth:2).padding(5))
            .shadow(color:.black.opacity(0.24),radius:1,y:2)
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var model = Keeper.shared
    var body:some View {
        let (b,status) = model.display(c.isPreview,c.previewState)
        let w = c.size.width, h = c.size.height
        let tiny = w < 53
        let title = status.isEmpty && b.ready ? b.focus : "Turn Keeper"
        let word = !status.isEmpty ? status : !b.ready ? (b.kids.isEmpty ? "Add names" : "Add hook") : b.next(b.focus) ?? "Away"
        let short = !status.isEmpty ? (status == "Loading" ? "Wait" : "Help") : !b.ready ? "Add" : word
        let big = w >= 85 && w > h*1.6
        let inset:CGFloat = h >= 50 ? 9:6
        let scale = max(0,h - 2*inset) / 70
        let stripHeight = h >= 37 ? inset + 26*scale : h*0.33
        HStack(spacing:big ? max(4,h*0.1):2) {
            if big {
                ZStack(alignment:.top) {
                    Hook()
                    if let name = b.next(b.focus),status.isEmpty {
                        HangingPin(index:b.kids.firstIndex(of:name) ?? 0,diameter:42).padding(.top,15)
                    }
                }.frame(width:42,height:70,alignment:.top)
                    .scaleEffect(scale).frame(width:42*scale,height:70*scale)
            }
            VStack(alignment:big ? .leading:.center,spacing:0) {
                if h >= 37 {
                    ViewThatFits(in:.horizontal) {
                        Text(title).font(typeface(max(10,min(16,h*0.21)))).fixedSize()
                        Text(title).font(typeface(10)).fixedSize()
                        Text("Next").font(typeface(10))
                    }.foregroundStyle(honey).lineLimit(1)
                        .frame(height:big ? stripHeight:nil)
                } else if big {
                    Color.clear.frame(width:1,height:stripHeight)

                }
                HStack(spacing:2) {
                if !big, w >= 47, let name = b.next(b.focus),status.isEmpty {
                    let d = min(18,h*0.4)
                    Pin(index:b.kids.firstIndex(of:name) ?? 0).scaleEffect(d/36).frame(width:d,height:d)
                }
                let value = tiny ? short : word
                ViewThatFits(in:.horizontal) {
                    Text(value).font(typeface(max(12,min(46,h*0.42)))).fixedSize()
                    Text(value).font(typeface(h >= 50 ? 17:12)).fixedSize()
                    Text(value).font(typeface(10)).fixedSize()
                    Text("Open").font(typeface(10))
                }.lineLimit(1).padding(.horizontal,2)
                    .foregroundStyle(c.isPopupOpen ? honey : ivory)
                }.frame(height:big ? h-stripHeight:nil)
            }
        }.padding(.horizontal,big ? 9:(tiny ? 2:5)).frame(width:w,height:h)
        .background {
            ZStack(alignment:.top) {
                LinearGradient(colors:[paint,ink],startPoint:.top,endPoint:.bottom)
                if big { PaintedStrip(radius:0).frame(height:stripHeight) }
            }.clipShape(RoundedRectangle(cornerRadius:h*0.24))
        }
        .overlay(RoundedRectangle(cornerRadius:h*0.24).strokeBorder(metal,lineWidth:c.isHovered ? 3:1))
        .brightness(c.isHovered ? 0.09:0).scaleEffect(c.isPressed ? 0.92:1)
        .tileValue(title + ", " + word)
    }
}

struct Panel:View {
    let c:PopupContext
    @ObservedObject var m = Keeper.shared
    @State var tab = "Turns"
    @State var deleting:(name:String,child:Bool)?
    var body:some View {
        let (b,status) = m.display(c.isPreview,c.previewState)
        let page = c.previewExample == "History" || tab == "History" ? "History" : c.previewExample == "Setup" || !b.ready ? "Setup" : tab
        VStack(spacing:13) {
            HStack {
                Text("Turn Keeper").font(.system(size:23,weight:.heavy,design:.rounded))
                Spacer()
                if status.isEmpty && (b.ready || !b.history.isEmpty) {
                    ForEach(b.ready ? ["Turns","History","Setup"]:["History","Setup"],id:\.self) { t in
                        Button { tab = t; deleting = nil } label: {
                            Text(t).padding(.horizontal,9).frame(height:29)
                                .foregroundStyle(page == t ? ivory:ink)
                                .background(page == t ? ink:Color.clear,in:Capsule())
                        }
                    }
                }
            }

            if !status.isEmpty {
                Hook().frame(maxWidth:.infinity).padding(6).background(paint.gradient,in:RoundedRectangle(cornerRadius:10))
                Spacer()
                Text(status == "Loading" ? "Getting your hooks ready" : status == "Unsaved" ? "Changes are only in memory. Retry before closing." : "Couldn’t read your turns. Saved data is untouched.")
                    .font(typeface(16)).multilineTextAlignment(.center)
                if status != "Loading" {
                    Button("Retry") { if status == "Unsaved" { m.save() } else { m.load() } }.badgeStyle()
                }
                Spacer()
            } else if page == "Setup" {
                setup(b)
            } else if page == "History" {
                Text("Last 20 turns across all hooks").font(typeface(16))
                if b.history.isEmpty { Text("Tap a pin in Turns to record the first turn.") }
                ScrollView {
                    VStack {
                        ForEach(b.history.indices,id:\.self) { i in
                            let e = b.history[i]
                            HStack {
                                if e.retiredChild == true {
                                    Image(systemName:"clock").frame(width:36)
                                } else { Pin(index:b.kids.firstIndex(of:e.child) ?? 0) }
                                VStack(alignment:.leading) {
                                    Text(e.child).font(typeface(15))
                                    Text(e.thing)
                                }
                                Spacer()
                                Text(e.stamp()).font(typeface(12)).fixedSize()
                            }.padding(7).background(.white.opacity(0.58),in:RoundedRectangle(cornerRadius:12))
                        }
                    }
                }
            } else {
                queue(b)
            }
            if status.isEmpty && (page == "Turns" || (page == "History" && b.previousLine != nil)) {
                HStack {
                    VStack(alignment:.leading) {
                        if page == "Turns" {
                        Text("Tap a pin to log a turn.")
                        Text("Skip holds their place until Return.").font(typeface(12))
                        } else { Text("Restore the previous order") }
                    }
                    Spacer()
                    Button("Undo last turn") { m.edit { $0.undo() } }.badgeStyle()
                        .disabled(b.previousLine == nil)
                }
            }
            Spacer(minLength:0)
        }.buttonStyle(.plain).font(typeface(13)).foregroundStyle(ink)
        .padding(16).frame(width:480,height:640).background(ivory.gradient)
        .environment(\.colorScheme,.light)
    }
    func field(_ b:Book,_ child:Bool) -> some View {
        let raw = (child ? b.nameDraft:b.hookDraft) ?? ""
        let problem = b.problem(raw,child:child)
        let add = { tab = "Setup"; m.edit { $0.add(raw,child:child) } }
        return VStack(alignment:.leading) {
            HStack {
                TextField(child ? "Child’s name" : "Privilege, like front seat",text:Binding(get:{raw},set:{ value in
                    m.edit { book in
                        let draft = String(decoding:value.utf8.prefix(256),as:UTF8.self)
                        if child { book.nameDraft = draft } else { book.hookDraft = draft }
                    }
                })).textFieldStyle(.plain).padding(10).background(.white,in:RoundedRectangle(cornerRadius:10)).onSubmit(add)
                Button(child ? "Add child":"Add hook",action:add).badgeStyle().disabled(problem != nil).opacity(problem == nil ? 1:0.85)
            }
            if !raw.isEmpty, let problem { Text(problem).font(typeface(12)) }
        }
    }
    @ViewBuilder func setup(_ b:Book) -> some View {
        if !b.ready {
            Text(b.kids.isEmpty ? "Who’s taking turns?" : "What will you share?").font(typeface(21))
            Text("Add each child’s name and a privilege to share.")
        }
        if let old = b.editTarget, let child = b.editChild {
            let draft = b.editDraft ?? ""
            Text(child ? "Rename child":"Rename privilege").font(typeface(18))
            TextField("New name",text:Binding(get:{draft},set:{ v in
                m.edit { $0.editDraft = String(decoding:v.utf8.prefix(256),as:UTF8.self) }
            })).textFieldStyle(.plain).padding(10).background(.white,in:RoundedRectangle(cornerRadius:10))
            let ok = b.canRename(old,to:draft,child:child)
            if !ok { Text("Enter a different, unique name up to \(child ? 16:24) characters.") }
            HStack {
                Button("Cancel") { m.edit { $0.clearEdit() } }.badgeStyle()
                Button("Save") { m.edit { $0.rename(old,to:draft,child:child) } }.badgeStyle().disabled(!ok)
            }
        } else if let item = deleting {
            Text("Delete \(item.child ? "child":"privilege") “\(item.name)”?").font(typeface(18))
            Text("Past turns will stay in History. Deletion is permanent.")
            HStack {
                Button("Cancel") { deleting = nil }.badgeStyle()
                Button("Confirm delete") {
                    m.edit { $0.delete(item.name,child:item.child) }
                    deleting = nil
                }.badgeStyle()
            }
        } else {
            field(b,true)
            field(b,false)
            if b.kids.isEmpty && b.hooks.isEmpty {
                emptyRails.padding(.top,12)
            } else {
            ScrollView {
                VStack(alignment:.leading,spacing:8) {
                    roster(b.kids,child:true)
                    roster(b.hooks,child:false)
                }
            }
            }
        }
    }
    var emptyRails:some View {
        VStack(spacing:12) {
            ForEach(0..<3,id:\.self) { _ in
                HStack(spacing:0) {
                    ForEach(0..<3,id:\.self) { _ in
                        VStack(spacing:4) {
                            Hook().scaleEffect(1.45).frame(height:54)
                            Circle().strokeBorder(paint.opacity(0.35),style:StrokeStyle(lineWidth:1.6,dash:[4,4]))
                                .frame(width:42,height:42)
                        }.frame(width:112)
                    }
                }.frame(maxWidth:.infinity)
                    .background(alignment:.top) { PaintedStrip().frame(height:48) }
            }
        }.accessibilityHidden(true)
    }
    @ViewBuilder func roster(_ list:[String],child:Bool) -> some View {
        if !list.isEmpty {
            Text(child ? "Children":"Privileges").font(typeface(17))
            ForEach(list,id:\.self) { s in
                HStack {
                    if child { Pin(index:list.firstIndex(of:s) ?? 0) } else { Hook() }
                    Text(s).font(typeface(15))
                    Spacer()
                    Button("Edit") {
                        m.edit { $0.editTarget = s; $0.editChild = child; $0.editDraft = s }
                    }.badgeStyle()
                    Button("Delete") { deleting = (s,child) }.foregroundStyle(.red).frame(width:60,height:34)
                }.padding(5).background(.white.opacity(0.7),in:RoundedRectangle(cornerRadius:12))
            }
        }
    }
    func queue(_ b:Book) -> some View {
        ScrollView {
            VStack(spacing:8) {
                ForEach(b.hooks,id:\.self) { h in
                    Rail(book:b,hook:h,model:m)
                }
            }
        }
    }
}

struct Rail:View {
    let book:Book
    let hook:String
    let model:Keeper
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var moving = ""
    @State private var turn = 0
    var body:some View {
        let active = book.focus == hook
        let line = book.lines[hook] ?? []
        let step:CGFloat = 112
        VStack(spacing:2) {
            Button {
                model.edit { $0.selected = hook }
            } label: {
                HStack {
                    Text(hook).font(typeface(17)).lineLimit(1).minimumScaleFactor(0.65)
                    Spacer()
                    Text(active ? "On Dock":"Show on Dock").font(typeface(12)).fixedSize()
                        .padding(.horizontal,10).frame(height:23)
                        .background(active ? honey:paint.opacity(0.12),in:Capsule())
                }.padding(.horizontal,4).contentShape(Rectangle())
            }
            ScrollView(.horizontal,showsIndicators:line.count > 4) {
                ZStack(alignment:.top) {
                    HStack(spacing:0) {
                        ForEach(line.indices,id:\.self) { i in
                            Hook(lit:book.next(hook) == line[i]).frame(width:step,height:36)
                        }
                    }.allowsHitTesting(false)
                    HStack(spacing:0) {
                    ForEach(line,id:\.self) { s in
                        let away = book.away(hook).contains(s)
                        let next = book.next(hook) == s
                        VStack(spacing:0) {
                            Button {
                                guard !away else { return }
                                moving = s
                                if !reduce { turn &+= 1 }
                                withAnimation(reduce ? nil:.easeInOut(duration:0.32)) {
                                    model.edit { $0.selected = hook; $0.use(s) }
                                }
                            } label: {
                                pendant(s,next:next,away:away)
                                    .keyframeAnimator(initialValue:0.0,trigger:moving == s ? turn:0) { view,angle in
                                        view.rotationEffect(.degrees(reduce || moving != s ? 0:angle),anchor:UnitPoint(x:0.5,y:0.06))
                                    } keyframes: { _ in
                                        CubicKeyframe(-9.0,duration:0.16)
                                        CubicKeyframe(0.0,duration:0.15)
                                        CubicKeyframe(15.0,duration:0.10)
                                        CubicKeyframe(-8.0,duration:0.14)
                                        CubicKeyframe(3.0,duration:0.12)
                                        CubicKeyframe(0.0,duration:0.13)
                                    }
                            }.allowsHitTesting(!away).accessibilityLabel("\(s), \(hook), \(away ? "away":"record turn")")
                            Button(away ? "Return":"Skip") {
                                model.edit { $0.selected = hook; $0.toggle(s) }
                            }.frame(width:66,height:23).foregroundStyle(away ? ivory:ink)
                                .background(away ? paint:paint.opacity(0.11),in:Capsule())
                        }.frame(width:step).zIndex(moving == s ? 1:0)
                    }
                    }.padding(.top,17)
                }.frame(minWidth:448).padding(.bottom,line.count > 4 ? 12:1)
            }.frame(width:448)
                .background(alignment:.top) { PaintedStrip().frame(height:31) }
        }
    }
    func pendant(_ s:String,next:Bool,away:Bool) -> some View {
        VStack(spacing:0) {
            HangingPin(index:book.kids.firstIndex(of:s) ?? 0,diameter:next ? 44:32)
                .saturation(away ? 0:1)
            Text(s).font(typeface(next ? 17:14)).lineLimit(2).minimumScaleFactor(0.75)
                .multilineTextAlignment(.center).frame(width:106,height:32)
        }.frame(height:90,alignment:.top)
        .overlay(alignment:.bottom) {
            if away { Text("Away").font(typeface(11)).padding(.bottom,1) }
        }
    }
}
extension View {
    func badgeStyle() -> some View {
        padding(.horizontal,14).frame(height:34).foregroundStyle(ivory).background(paint.gradient,in:Capsule())
    }
}
