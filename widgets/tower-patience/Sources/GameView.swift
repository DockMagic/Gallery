import SwiftUI
import DockMagicKit

enum Sheet { case rules, stats, replace }

struct GameView: View {
    let c: PopupContext
    @ObservedObject var model: Cabinet
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var panel: Sheet?
    @State private var dragged: Int?
    @State private var offset = CGSize.zero
    @State private var hover: Int?
    @State private var notice = ""
    @State private var flying = [Int:UUID]()
    @State private var stacked = false
    @State private var day = Journal.day(.now)
    private var book: Journal { model.shown(c.isPreview,c.previewState,c.previewExample) }
    private var sheet: Sheet? {
        if c.isPreview && c.previewExample == "Rules" { return .rules }
        if c.isPreview && c.previewExample == "Statistics" { return .stats }
        return panel
    }
    private var animation: Animation? { reduced ? nil : .spring(response:0.39,dampingFraction:0.86) }
    var body: some View {
        GeometryReader { geo in
            let t = Table(size:geo.size)
            let phase = model.status(c.isPreview,c.previewState)
            ZStack {
                RadialGradient(colors:[Color(ink:0x27274b),Color.night],center:.center,startRadius:20,endRadius:t.w*0.65)
                RoundedRectangle(cornerRadius:14,style:.continuous)
                    .strokeBorder(Color.brass.opacity(0.35),lineWidth:0.8).padding(7)
                if phase == .ready, let b = book.current.replay() {
                    game(t,b)
                        .onAppear {
                            day = Journal.day(.now)
                            if book.current.moves.isEmpty { fan() }
                        }
                    if let sheet {
                        Color.night.opacity(0.81).onTapGesture { panel = nil }
                        page(sheet,t)
                    }
                } else {
                    VStack(spacing:16) {
                        Specimen(kind:.amber,gilt:true).frame(width:114,height:90)
                        Text("Moth Patience").font(.system(size:32,design:.serif))
                        Ornament().frame(width:208)
                        Text(phase == .loading ? "Opening the collection…" : "Your saved game couldn’t be opened.")
                        if phase == .failed {
                            control("Try again","arrow.clockwise",1,true) { Task { await model.load() } }
                        }
                    }.foregroundStyle(Color.vellum)
                }
            }
            .frame(width:t.w,height:t.h)
            .coordinateSpace(name:"plate")
            .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in day = Journal.day(.now) }
        }
    }
    func fan() {
        guard !reduced && !c.isPreview else { return }
        stacked = true
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(60))
            stacked = false
        }
    }
    func game(_ t: Table, _ b: Board) -> some View {
        let k = t.k
        let round = book.current
        let showDaily = book.onDaily && (c.isPreview || round.seed == UInt64(day))
        return ZStack {
            HStack(spacing:10*k) {
                Specimen(kind:.amber,gilt:true).frame(width:51*k,height:42*k)
                Text("Moth Patience").font(.system(size:31*k,weight:.medium,design:.serif))
                    .foregroundStyle(Color.vellum)
                Spacer(minLength:0)
                control("Rules","book",k) { panel = .rules }
                control("Statistics","chart.bar",k) { panel = .stats }
            }.padding(.horizontal,t.edge).position(x:t.w/2,y:43*k)
            ForEach(Species.allCases,id:\.self) { s in
                let i = s.rawValue
                LampView(s:s,b:b,k:k,highlight:dragged.map { $0/9 == i && b.accepts($0) } ?? false)
                    .frame(width:t.lampWidth,height:t.lampHeight).position(t.lamp(i).center)
            }
            VStack(spacing:6*k) {
                Glass().frame(height:54*k)
                Text("Jar").font(.system(size:16*k,weight:.semibold,design:.serif)).foregroundStyle(Color.faded)
            }.frame(width:t.width,height:t.lampHeight)
                .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(Color.faded.opacity(dragged == nil ? 0.48:1),style: StrokeStyle(lineWidth:1.2,dash:[4,4])))
                .opacity(b.jar == nil ? 1:0).position(t.jar.center)
            ForEach(0..<6) { i in
                if b.columns[i].isEmpty && !b.won {
                    RoundedRectangle(cornerRadius:8).strokeBorder(Color.brass.opacity(0.22))
                        .overlay(Specimen(kind:.amber,gilt:true).padding(14).opacity(0.24))
                        .frame(width:t.width,height:t.height).position(t.slot(i).center)
                }
            }
            if b.won {
                VStack(spacing:12*k) {
                    HStack(spacing:24*k) {
                        ForEach(Species.allCases,id:\.self) { species in
                            Specimen(kind:species).frame(width:106*k,height:88*k)
                        }
                    }
                    Ornament().frame(width:322*k)
                    Text("All four lamps lit").font(.system(size:32*k,weight:.medium,design:.serif))
                        .foregroundStyle(Color.vellum)
                    Text("Collection complete").italic().font(.system(size:18*k,design:.serif))
                        .foregroundStyle(Color.brass)
                }.position(x:t.w/2,y:(t.start+t.bottom)/2)
            }
            VStack(spacing:0) {
                status(b,t)
                    .frame(height:43*k)
                Ornament()
                Spacer(minLength:0)
                HStack(spacing:11*k) {
                    control("Undo","arrow.uturn.backward",k) {
                        withAnimation(animation) {
                            _ = model.journal.undo()
                            notice = ""
                            flying.removeAll()
                        }
                        model.save()
                    }.keyboardShortcut("z",modifiers:.command)
                        .disabled(round.moves.isEmpty).opacity(round.moves.isEmpty ? 0.54:1)
                    Text("\(round.moves.count) " + (round.moves.count == 1 ? "move":"moves"))
                        .font(.system(size:14*k,design:.serif)).foregroundStyle(Color.faded)
                    Spacer(minLength:0)
                    control(showDaily ? "Regular deal":"Deal of the day",showDaily ? "rectangle.stack":"calendar",k) {
                        if showDaily { model.journal.onDaily = false }
                        else { model.journal.today(Journal.day(.now)) }
                        changed()
                    }
                    control("New deal","shuffle",k,true) {
                        if book.regular.played && !book.regular.credited { panel = .replace }
                        else { newDeal() }
                    }.keyboardShortcut("n",modifiers:.command)
                }
            }.frame(width:t.w-2*t.edge,height:96*k)
                .position(x:t.w/2,y:t.bottom+48*k)
            ForEach(0..<36,id:\.self) { id in card(id,t,b) }
            ForEach(0..<4) { i in
                if let token = flying[i], let s = Species(rawValue:i) {
                    Flight(kind:s,k:k).id(token).position(t.lamp(i).center).zIndex(120)
                }
            }
        }
        .allowsHitTesting(!c.isPreview && sheet == nil)
    }
    func changed() {
        model.save()
        day = Journal.day(.now)
        flying = [:]
        hover = nil
        dragged = nil
        offset = .zero
        notice = ""
        panel = nil
        fan()
    }
    func newDeal() {
        model.journal.newDeal()
        changed()
    }
    @ViewBuilder func status(_ b: Board, _ t: Table) -> some View {
        if model.saveError {
            Button("Couldn’t save · Try again") { model.save() }.buttonStyle(.plain).foregroundStyle(Color.brass)
        } else {
            let daily = book.onDaily ? (c.isPreview || book.current.seed == UInt64(day) ? "Daily deal  ·  " : "Past daily deal  ·  ") : ""
            let hint = b.won ? "\(book.wins) " + (book.wins == 1 ? "win":"wins") :
                b.stuck ? "No moves left. Undo to try another path." :
                !notice.isEmpty ? notice : b.jar == nil ? "Drag or double-click a moth to move it" : "Drag or double-click the jar’s moth when it fits"
            Text(daily+hint).font(.system(size:(b.won ? 18:15)*t.k,weight:b.won ? .semibold:.regular,design:.serif))
                .italic().foregroundStyle(b.won || !notice.isEmpty || b.stuck ? Color.brass:Color.faded)
        }
    }
    func card(_ id: Int, _ t: Table, _ b: Board) -> some View {
        let src = (0...6).first { b.exposed($0) == id }
        let hidden = b.lamps[id/9].contains(id)
        let active = dragged == id
        let hot = hover == id && src != nil && dragged == nil
        let m = Moth(id)
        let p = t.center(id,b)
        let place = stacked ? CGPoint(x:t.w/2,y:t.start+t.height/2) : p
        let depth = b.jar == id ? 7 : Int(round((p.y-t.start-t.height/2)/t.step))
        let delay = max(0,Double(depth)*0.046 + Double(p.x/t.w)*0.16)
        let slide: Animation? = stacked || reduced ? nil : .spring(response:0.51,dampingFraction:0.85).delay(delay)
        let scale: CGFloat = hidden ? 0.32 : active ? 1.04 : b.jar == id ? t.lampHeight/t.height : 1
        return MothCard(m:m,table:t,front:src != nil || hidden,hover:hot || active)
            .contentShape(Rectangle())
            .scaleEffect(scale)
            .rotationEffect(.degrees(active ? Double(min(5,max(-5,offset.width*0.03))) : 0))
            .opacity(hidden ? 0:1)
            .animation(reduced ? nil : .easeOut(duration:0.18).delay(hidden ? 0.14:0),value:hidden)
            .allowsHitTesting(src != nil && !stacked)
            .onHover { inside in
                withAnimation(reduced ? nil:.easeOut(duration:0.18)) {
                    if inside { hover = id } else if hover == id { hover = nil }
                }
            }
            .gesture(DragGesture(minimumDistance:4,coordinateSpace:.named("plate"))
                .onChanged { v in
                    dragged = id
                    offset = v.translation
                }
                .onEnded { v in
                    let end = CGPoint(x:p.x+v.translation.width,y:p.y+v.translation.height)
                    let aim = t.target(v.location,id,b) ?? t.target(end,id,b)
                    move(id,src,aim,b)
                })
            .simultaneousGesture(TapGesture(count:2).onEnded {
                move(id,src,b.accepts(id) || src == 6 ? id/9:7,b)
            })
            .accessibilityLabel("\(m.species.name) \(m.rank)")
            .accessibilityHidden(src == nil)
            .position(place)
            .animation(slide,value:stacked)
            .offset(active ? offset:.zero)
            .zIndex(active ? 100:hidden ? 80:Double(depth+1))
    }
    func move(_ id: Int, _ src: Int?, _ target: Int?, _ b: Board) {
        var next = b
        let i = id/9
        withAnimation(animation) {
            dragged = nil
            offset = .zero
            hover = nil
            guard let src, let target, b.exposed(src) == id else {
                notice = "Drop on the matching lamp or in the empty jar"
                return
            }
            let step = target == 7 ? src+7:src
            guard model.journal.push(step,board:&next,day:Journal.day(.now)) else {
                notice = target == 7 ? "The jar holds just one moth" : "Choose a number " + (b.up(i) ? "higher":"lower") + " than \(b.last(i) ?? 0)"
                return
            }
            notice = ""
            if next.lamps[i].count == 9 && !reduced { flying[i] = UUID() }
            model.save()
        }
    }
}

extension GameView {
    func control(_ name: String, _ symbol: String, _ k: CGFloat, _ primary: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action:action) {
            HStack(spacing:6*k) {
                Image(systemName:symbol).font(.system(size:14*k,weight:.medium))
                Text(name).font(.system(size:15*k,weight:.semibold,design:.serif))
            }
            .fixedSize()
            .padding(.horizontal,13*k).frame(height:36*k)
            .foregroundStyle(primary ? Color.night:Color.vellum)
            .background(RoundedRectangle(cornerRadius:9*k).fill(primary ? Color.brass:Color.white.opacity(0.045)))
            .overlay(RoundedRectangle(cornerRadius:9*k).strokeBorder(Color.brass.opacity(0.52)))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    func page(_ which: Sheet, _ t:Table) -> some View {
        let k = t.k
        return VStack(spacing:15*k) {
            Specimen(kind:.amber,gilt:true).frame(width:64*k,height:49*k)
            Text(which == .rules ? "How to play" : which == .stats ? "Statistics" : "Start a new deal?")
                .font(.system(size:26*k,weight:.semibold,design:.serif))
            Ornament()
            if which == .rules {
                paragraph("Light all four lamps","Each lamp needs all nine moths of its colour. Only the last card in each column is free.",k)
                paragraph("Follow the arrow","Start each trio with any number. For ↑ play higher, for ↓ play lower. Gaps are fine. After three moths, the arrow flips and you start fresh.",k)
                paragraph("Leave room","Drag to a lamp or the one-card jar. Double-click tries the lamp first, then the jar. A jarred moth can only go to its lamp. Undo as often as you like.",k)
                paragraph("Deal of the day","Switch freely between regular and daily play. A new daily deal arrives at local midnight.",k)
            } else if which == .stats {
                HStack(spacing:25*k) {
                    number(String(book.wins),"Wins",k)
                    number(String(book.played),"Played",k)
                    number("\(book.percentage)%","Win rate",k)
                }
                HStack(spacing:25*k) {
                    number(String(book.dailyWins),"Daily wins",k)
                    number(String(book.tally[day] ?? 0),"Lamps today",k)
                }
                Text("A deal counts from your first move. Each lamp and win counts once, even if you undo.")
                    .multilineTextAlignment(.center).foregroundStyle(Color.faded)
            } else {
                Text("This replaces your unfinished regular deal. Your daily game and win record will stay safe.")
                    .multilineTextAlignment(.center)
            }
            HStack(spacing:12*k) {
                control(which == .replace ? "Cancel":"Back to game", "arrow.left",k) { panel = nil }
                if which == .replace { control("New deal","shuffle",k,true) { newDeal() } }
            }.padding(.top,6*k)
        }
        .font(.system(size:15*k,design:.serif))
        .foregroundStyle(Color.vellum)
        .frame(width:420*k).padding(24*k)
        .background(RoundedRectangle(cornerRadius:16).fill(Color(ink:0x1c1e3e)))
        .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(Color.brass.opacity(0.65)))
    }
    func paragraph(_ heading: String, _ detail: String, _ k: CGFloat) -> some View {
        VStack(alignment:.leading,spacing:3*k) {
            Text(heading).fontWeight(.bold).foregroundStyle(Color.brass)
            Text(detail).fixedSize(horizontal:false,vertical:true)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    func number(_ value: String, _ label: String, _ k: CGFloat) -> some View {
        VStack(spacing:4) {
            Text(value).font(.system(size:30*k,weight:.semibold,design:.serif))
                .lineLimit(1).minimumScaleFactor(0.55).foregroundStyle(Color.brass)
            Text(label)
        }
    }
}
