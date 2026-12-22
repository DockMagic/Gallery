import DockMagicKit
import SwiftUI

struct CircuitBloom: DockWidget {
    let id = "circuit-bloom"
    let name = "Circuit Bloom"
    let symbol = "camera.macro"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Gallery","Finished","Seven"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:474,height:610)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { BloomTile(c:c) }
    func popup(_ c: PopupContext) -> some View { BloomPopup(c:c) }
}
struct BloomTile:View {
    let c:TileContext
    @ObservedObject var shelf = Shelf.shared
    var body:some View {
        let g = c.isPreview ? (c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? nil:Garden.tree(c.previewExample == "Seven" ? 7:4,seed:42)) : shelf.book.history.first
        let side = min(c.size.width,c.size.height)*0.89
        let rim = RoundedRectangle(cornerRadius:side*0.16)
        Mosaic(garden:g).frame(width:side,height:side).clipShape(rim)
            .overlay(rim.strokeBorder(c.isPopupOpen ? mint:gold,lineWidth:c.isPopupOpen ? 2.5:1.2))
            .brightness(c.isHovered ? 0.14:0).scaleEffect(c.isPressed ? 0.86:1)
            .frame(width:c.size.width,height:c.size.height)
            .tileValue(g == nil ? "Circuit Bloom":"Last finished garden")
            .task { if !c.isPreview { await shelf.load() } }
    }
}

struct Board:View {
    let c:PopupContext
    let g:Garden
    let play:(Int)->Void
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var arrivals:[Int:Double] = [:]
    @State private var moving = false
    @State private var hover:Int?
    private var now:Double { Date.timeIntervalSinceReferenceDate }
    func draw(_ t:Double)->some View {
        let flow = g.flow()
        let incoming = Dictionary(uniqueKeysWithValues:flow.map { ($0.0,$0.1) })
        return Canvas { ctx,size in
            let u = size.width/Double(g.n)
            for i in g.cells.indices {
                var a = ctx
                a.translateBy(x:(Double(i%g.n)+0.5)*u,y:(Double(i/g.n)+0.5)*u)
                a.scaleBy(x:u/100,y:u/100)
                let age = incoming[i] == nil ? -1:t-(arrivals[i] ?? (arrivals.isEmpty ? t-2:t+1))
                square(&a,i,g.cells[i],i==g.root,incoming[i] ?? -2,age,false)
                if hover == i && !g.won {
                    a.stroke(Path(roundedRect:CGRect(x:-47,y:-47,width:94,height:94),cornerRadius:6),with:.color(ivory),lineWidth:3)
                }
            }
        }
    }
    var body:some View {
        ZStack {
            if moving && !reduce {
                DMAnimation(c,fps:20) { _ in draw(now) }
            } else { draw(now+100) }
            VStack(spacing:0) {
                ForEach(0..<g.n,id:\.self) { row in
                    HStack(spacing:0) {
                        ForEach(0..<g.n,id:\.self) { col in
                            let i = row*g.n+col
                            Button { play(i) } label:{
                                Color.clear.contentShape(Rectangle())
                            }.buttonStyle(.plain).disabled(g.won || g.cells[i]==15)
                            .accessibilityLabel("Rotate row \(row+1), column \(col+1)")
                            .onHover { on in hover = on ? i:(hover == i ? nil:hover) }
                        }
                    }
                }
            }
        }
        .task(id:g.cells) {
            guard !reduce && !c.isPreview else { return }
            if arrivals.isEmpty || g.moves == 0 {
                moving = false
                arrivals = Dictionary(uniqueKeysWithValues:g.flow().map { ($0.0,now-2) })
                return
            }
            let t = now
            var next = [Int:Double]()
            var end = t
            for (i,d,_) in g.flow() {
                let parent = d<0 ? nil:g.neighbor(i,d)
                let start = arrivals[i] ?? max(t,(parent.flatMap{next[$0]} ?? (t-1))+0.16)
                next[i] = start
                end = max(end,start+0.74)
            }
            arrivals = next
            moving = end > t
            try? await Task.sleep(for:.seconds(end-t))
            if !Task.isCancelled { moving = false }
        }
    }
}

struct BloomPopup:View {
    let c:PopupContext
    @ObservedObject var shelf = Shelf.shared
    @State private var gallery = false
    @State private var selected:Garden?
    @State private var last:Date?
    @State private var showNew = false
    var browsing:Bool { gallery || c.previewExample == "Gallery" }
    var book:Book {
        if !c.isPreview { return shelf.book }
        if c.previewState == .empty { return Book(game:Garden.tree(4,seed:42).mixed) }
        var b = Book(game:Garden.tree(c.previewExample == "Seven" ? 7:4,seed:42))
        b.history = (0..<6).map { index in
            var item = Garden.tree(4+index%4,seed:42+index)
            item.moves = 23+index*9
            item.seconds = 93+Double(index*24)
            return item
        }
        if c.previewExample != "Finished" { b.game = b.game.mixed }
        b.game.moves = 23
        b.game.seconds = 93
        return b
    }
    func advance(_ date:Date) {
        if let last, !c.isPreview {
            let old = Int(shelf.book.game.seconds)
            shelf.book.game.tick(date.timeIntervalSince(last))
            if Int(shelf.book.game.seconds)/10 != old/10 { shelf.save() }
        }
        last = date
    }
    func action(_ title:String,_ icon:String,_ run:@escaping ()->Void)->some View {
        Button(action:run) {
            Label(title,systemImage:icon).font(.system(size:13,weight:.semibold))
                .padding(.horizontal,11).frame(height:32)
                .background(gold.opacity(0.12),in:Capsule())
        }.buttonStyle(.plain).foregroundStyle(gold)
    }
    var body:some View {
        let b = book
        let g = b.game
        VStack(spacing:0) {
            HStack {
                Text(browsing ? "Garden Gallery":"Circuit Bloom").font(.custom("Baskerville-SemiBold",size:31))
                Spacer()
                action(browsing ? "Back":"Gallery",browsing ? "chevron.left":"square.grid.2x2") {
                    if selected != nil { selected = nil } else { gallery.toggle() }
                }
            }.frame(height:44)
            if c.previewState == .loading || c.previewState == .failed || (!c.isPreview && !shelf.ready) {
                let failed = c.previewState == .failed || shelf.error
                Spacer()
                Mosaic(garden:nil).frame(width:106,height:106).clipShape(Circle())
                Text(failed ? "Couldn’t open your gardens":"Opening your garden").padding()
                if failed { action("Retry","arrow.clockwise") { Task { await shelf.load() } } }
                Spacer()
            } else if browsing {
                if let selected {
                    Spacer()
                    Mosaic(garden:selected).frame(width:432,height:432)
                    Text("\(selected.n) × \(selected.n)   ·   \(selected.moves) turns" + (b.hidden ? "":"   ·   "+selected.clock)).padding()
                    Spacer()
                } else if b.history.isEmpty {
                    Spacer()
                    Mosaic(garden:nil).frame(width:108,height:108).clipShape(Circle())
                    Text("Your first garden awaits").font(.title2).padding()
                    Text("Connect every vine to frame it here.")
                    Spacer()
                } else {
                    ScrollView {
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:2),spacing:18) {
                            ForEach(b.history.indices,id:\.self) { i in
                                let item = b.history[i]
                                Button { selected = item } label:{
                                    VStack {
                                        Mosaic(garden:item).frame(width:198,height:198).border(gold)
                                        Text("\(item.n) × \(item.n)   ·   \(item.moves) turns" + (b.hidden ? "":"   ·   "+item.clock)).font(.system(size:13))
                                    }
                                }.buttonStyle(.plain)
                            }
                        }.padding(.vertical,12)
                    }
                }
            } else {
                HStack {
                    let wet = Set(g.flow().map{$0.0})
                    Text(g.won ? "In full bloom":"\(g.buds.filter{wet.contains($0)}.count) of \(g.buds.count) blooming").foregroundStyle(mint)
                    Spacer()
                    Text(g.moves == 1 ? "1 turn":"\(g.moves) turns")
                    Button {
                        shelf.book.hidden.toggle()
                        shelf.save()
                    } label:{
                        Label(b.hidden ? "Show timer":g.clock,systemImage:b.hidden ? "eye":"clock").padding(5)
                    }.buttonStyle(.plain).help(b.hidden ? "Show timer":"Hide timer")
                }.font(.system(size:14,weight:.medium)).monospacedDigit().frame(height:36)
                Board(c:c,g:g) { i in
                    advance(.now)
                    shelf.book.play(i)
                    shelf.save()
                }.frame(width:432,height:432)
                    .overlay(Rectangle().strokeBorder(gold,lineWidth:1.5).allowsHitTesting(false))
                    .id(g.n)
                Spacer()
                HStack {
                    Text(shelf.error ? "Couldn’t save this garden" : g.won ? "Saved to your gallery" : "Click to rotate. Link every vine to the pot.")
                        .font(.system(size:13))
                    Spacer()
                    action("New garden","leaf") { showNew = true }
                        .popover(isPresented:$showNew) {
                            VStack(spacing:14) {
                                Text("Choose a grid size").font(.headline)
                                if !g.won && g.moves>0 { Text("This replaces your unfinished garden.") }
                                HStack {
                                    ForEach(4...7,id:\.self) { n in
                                        Button("\(n) × \(n)") {
                                            shelf.book.game = .fresh(n)
                                            last = .now
                                            shelf.save()
                                            showNew = false
                                        }.padding(3)
                                    }
                                }
                            }.padding()
                        }
                }.frame(height:46)
                if !c.isPreview && g.moves>0 && !g.won {
                    TimelineView(.periodic(from:.now,by:1)) { timeline in
                        Color.clear.frame(height:0).onChange(of:timeline.date,initial:true) { _,date in advance(date) }
                    }
                }
            }
        }.padding(.horizontal,20).padding(.vertical,18)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .foregroundStyle(ivory).background(LinearGradient(colors:[pigment(0x183b40),lead,pigment(0x142e33)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .task { if !c.isPreview { await shelf.load() } }
            .onChange(of:gallery) { _,_ in last = nil }
            .onDisappear { if !c.isPreview { shelf.save(); last = nil } }
    }
}
extension Garden {
    var mixed:Garden {
        var g = self
        for i in cells.indices where i%n == n-1 || i==1 || (i==6 && n>4) { g.cells[i] = Self.spin(cells[i]) }
        return g
    }
}
