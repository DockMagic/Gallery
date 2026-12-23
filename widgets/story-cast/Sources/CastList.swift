import SwiftUI
import DockMagicKit

struct CastList: DockWidget {
    let id = "cast-list"
    let name = "Cast List"
    let symbol = "person.2.fill"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var popupSizing: PopupSizing {
        let size = CGSize(width:720,height:620)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Chapter one","Profile","New thread","Empty book","New character"] }
    func tile(_ c: TileContext) -> some View { CastListTile(c:c) }
    func popup(_ c: PopupContext) -> some View { CastListPopup(c:c) }
}
enum Phase {
    case loading, failed, empty, live
    @MainActor static func get(_ preview: Bool, _ state: PreviewState?, _ model: Archive) -> Phase {
        if preview {
            switch state {
            case .empty: return .empty
            case .failed: return .failed
            case .loading: return .loading
            default: return .live
            }
        }
        return model.failed ? .failed : !model.ready ? .loading : model.library.books.isEmpty ? .empty : .live
    }
    var message: String {
        switch self {
        case .loading: "Opening"
        case .failed: "Retry"
        case .empty: "Add book"
        case .live: "Cast List"
        }
    }
}
enum SampleCast {
    static let book: Volume = {
        var v = Volume(title:"Ashfall",chapter:12)
        for (i, name) in ["Iris Vale","Edwin","Sylvie","Arthur","Nell","Felix"].enumerated() {
            let spot = v.nextPlace()
            v.people.append(Person(name:name,chapter:[1,1,3,4,8,10][i],face:i,x:spot.x,y:spot.y))
        }
        v.people[0].facts = [Fact(alias:true,text:"The Wren",chapter:3),Fact(alias:false,text:"Keeps a key to the west orchard in her locket.",chapter:7)]
        func add(_ a:Int,_ b:Int,_ text:String,_ ch:Int) {
            v.links.append(ThreadLink(from:v.people[a].id,to:v.people[b].id,label:text,chapter:ch))
        }
        add(0,3,"Parent of",6)
        add(1,4,"Parent of",8)
        add(1,2,"Rival",4)
        add(2,5,"Friend",10)
        add(3,4,"Friend",9)
        add(4,5,"Rival",11)
        add(0,1,"Married",2)
        return v
    }()
    static func preview(_ example:String?) -> Volume {
        var v = book
        if example == "Chapter one" { v.chapter = 1 }
        if example == "Empty book" { return Volume(title:"Ashfall") }
        return v.revealed
    }
}
struct CastListTile: View {
    let c: TileContext
    @ObservedObject private var model = Archive.shared
    var body: some View {
        let state = Phase.get(c.isPreview,c.previewState,model)
        let book = state == .live ? (c.isPreview ? SampleCast.preview(c.previewExample) : model.library.current) : nil
        let w = c.size.width, h = c.size.height
        let horizontal = w > h*1.65
        let sideGlyph = c.tier == .glyph && c.edge != .bottom
        let frame = RoundedRectangle(cornerRadius:min(13,h*0.18))
        let title = book?.title ?? "Cast List"
        let count = book?.people.count ?? 0
        let value = book == nil ? state.message : "\(count) met"
        let stacked = !horizontal && h >= 50
        let small = !horizontal && !stacked
        let artW = stacked ? w : horizontal ? w*0.53 : w*0.365
        let artH = stacked ? max(25,h*0.49) : h
        let compactState = small && book == nil && w < 55
        let name = compactState ? "Cast" : title
        let detail = compactState ? (state == .empty ? "Start" : state == .failed ? "Retry" : "Wait") : value
        let textW = stacked ? w-8 : w-artW-(small ? 3 : 5)
        let textH = stacked ? h-artH-3 : h-(small ? 2 : 5)
        ZStack {
            Wall().clipShape(frame)
            picture(book,width:artW,height:artH,sideGlyph:sideGlyph)
                .position(x:artW/2,y:artH/2)
            TileWords(title:name,value:detail,chapter:horizontal && h >= 65 && String(book?.chapter ?? 1).count < 10 ? book?.chapter : nil,
                      compact:small || h < 42,hasBook:book != nil,sideGlyph:sideGlyph)
                .frame(width:textW,height:textH)
                .position(x:stacked ? w/2 : artW+textW/2+(small ? 1.5 : 0),y:stacked ? artH+textH/2 : h/2)
            frame.strokeBorder(c.isPressed ? .white : c.isPopupOpen ? Color(0xfc9069) : Color.brass.opacity(c.isHovered ? 1 : 0.52),lineWidth:c.isPopupOpen || c.isPressed ? 2.5 : c.isHovered ? 2 : 1)
            if c.isPressed { frame.fill(.black.opacity(0.21)) }
        }.foregroundStyle(Color.paper).lineLimit(1).frame(width:w,height:h)
            .tileValue("\(title), \(value)")
            .task { if !c.isPreview { await model.load() } }
    }
    func picture(_ book:Volume?,width:CGFloat,height:CGFloat,sideGlyph:Bool) -> some View {
        MiniMap(book:book, pin:model.movingPin, event:c.isPreview ? nil : model.motion, linkID:model.movingLink,sideGlyph:sideGlyph)
            .frame(width:width,height:height)
    }
}

struct TileWords: View {
    let title: String
    let value: String
    let chapter: Int?
    let compact: Bool
    let hasBook: Bool
    let sideGlyph: Bool

    var body: some View {
        Canvas { ctx,size in
            let h = size.height
            let tall = chapter != nil
            let main = min(hasBook ? 34.0 : 14.0,max(11,h*(tall ? 0.33 : 0.45)))
            let label = min(tall ? 17 : 14,max(10,h*(tall ? 0.18 : 0.32)))
            func draw(_ string:String,_ y:CGFloat,_ fontSize:CGFloat,_ color:Color,_ shorten:Bool) {
                var font = fontSize
                var narrow = compact && size.width < 44
                var str = String(string.prefix(56)).replacingOccurrences(of:"\n",with:" ").replacingOccurrences(of:"\r",with:" ")
                func resolve() -> GraphicsContext.ResolvedText {
                    ctx.resolve(Text(verbatim:str).font(narrow ? .custom("AvenirNextCondensed-Bold",size:font) : .book(font)).foregroundColor(color))
                }
                let proposal = CGSize(width:10000,height:1000)
                while resolve().measure(in:proposal).width > size.width && font > 10 {
                    font = max(10,font-1)
                }
                if resolve().measure(in:proposal).width > size.width { narrow = true }
                if shorten {
                    while resolve().measure(in:proposal).width > size.width && str.count > 1 { str.removeLast() }
                }
                let line = resolve()
                let length = line.measure(in:proposal).width
                var g = ctx
                g.translateBy(x:size.width/2,y:h*y)
                g.scaleBy(x:min(1,size.width/max(1,length)),y:1)
                g.draw(line,at:.zero,anchor:.center)
            }
            if sideGlyph {
                draw(value,0.5,min(15,h*0.64),.paper,false)
                return
            }
            draw(title,tall ? 0.21 : 0.26,label,.brass,true)
            draw(value,tall ? 0.5 : 0.72,main,.paper,false)
            if let chapter, String(chapter).count < 10 {
                draw("Chapter \(String(chapter))",0.81,min(16,max(10,h*0.14)),.brass,false)
            }
        }
    }
}

struct MiniMap: View {
    let book: Volume?
    let pin: UUID?
    let event: UUID?
    let linkID: UUID?
    let sideGlyph: Bool
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let link = book?.links.last
            let people = book?.people ?? []
            let pair = [book?.person(link?.from),book?.person(link?.to)].compactMap { $0 }
            let order = pair + people.filter { p in !pair.contains(where: { $0.id == p.id }) }
            let large = w > 83 && h > 46
            let limit = sideGlyph || w < 38 ? 1 : 2
            let n = min(limit,people.count)
            let extra = sideGlyph ? 0 : people.count - n
            let showTag = large && link != nil && w > 100
            let tagWidth = showTag ? min(68,w*0.39) : 0
            let narrow = w < 38
            let side = sideGlyph ? min(w*0.78,h*0.52) : narrow ? min(w*0.69,h*0.385) : min((w-8-tagWidth)/CGFloat(max(1,n))*0.78,(h-11)*0.6)
            let inset = (w-tagWidth)/CGFloat(max(1,n))
            let x1 = inset*0.5 + (sideGlyph ? 1.3 : 0), x2 = inset*1.5+tagWidth
            let cy = narrow && extra > 0 ? h*0.365 : h*0.52
            Seating(event:event,enabled:true) { amount,slack,lift,drawing in
                ZStack {
                    if n == 0 {
                        ZStack {
                            Stock()
                            Cameo(face:0).padding(max(1,side*0.1)).opacity(0.55)
                            Tack().frame(width:max(4,side*0.22),height:max(4,side*0.22)).offset(y:-side*0.55)
                        }.frame(width:side,height:side*1.16).rotationEffect(.degrees(-8)).position(x:w/2,y:cy)
                    }
                    if let link, narrow && !sideGlyph {
                        Cord(a:CGPoint(x:x1,y:cy),b:CGPoint(x:w-2.5,y:h-12),color:link.color,progress:linkID == link.id ? amount : 1,sag:linkID == link.id ? slack*3 : 0,thin:true)
                    }
                    if let link, n > 1 {
                        Cord(a:CGPoint(x:x1,y:cy-2),b:CGPoint(x:x2,y:cy+2),color:link.color,
                             clearance:CGSize(width:side*0.4,height:side*0.45),
                             progress:linkID == link.id ? amount : 1,
                             sag:linkID == link.id ? min(14,h*0.21)*slack : 0,thin:h<50)
                        if showTag && !(drawing && link.id == linkID) {
                            HStack(spacing:2) {
                                Text(link.label).font(.script(min(15,tagWidth*0.23))).lineLimit(1).minimumScaleFactor(0.72)
                                if link.directional { Image(systemName:"arrow.right").font(.system(size:11,weight:.heavy)) }
                            }.padding(.horizontal,3)
                                .frame(maxWidth:tagWidth-2).foregroundStyle(Color.ink)
                                .background(Color.paper).rotationEffect(.degrees(-4)).position(x:(x1+x2)/2,y:cy-3)
                        }
                    }
                    ForEach(0..<n,id:\.self) { i in
                        let p = order[i]
                        Portrait(person:p,compact:true,lift:(p.id == pin || (i == n-1 && pin != nil)) ? lift : 0)
                            .frame(width:side,height:side*1.18) 
                            .rotationEffect(.degrees(i%2 == 0 ? -9 : 8))
                            .position(x:x1+inset*CGFloat(i)+(i>0 ? tagWidth : 0),y:cy+(narrow ? 0 : i%2 == 0 ? -1 : 2))
                    }
                    if extra > 0 && !(drawing && linkID != nil && linkID == link?.id) {
                        Canvas { ctx,size in
                            let pts:CGFloat = h > 75 ? 14 : 10
                            let text = ctx.resolve(Text("+\(extra)").font(.custom("AvenirNextCondensed-Bold",size:pts)).foregroundColor(narrow ? .brass : .paper))
                            let textWidth = text.measure(in:CGSize(width:500,height:50)).width
                            let maxWidth = narrow ? w-2.5 : w*0.58
                            let y = narrow ? h-6 : h > 75 ? h-19 : h < 30 ? h-4 : h-9.5
                            ctx.translateBy(x:w/2+(narrow ? 0.3 : 0),y:y)
                            ctx.scaleBy(x:min(1,maxWidth/(textWidth+(narrow ? 0 : 6))),y:1)
                            if !narrow && h >= 30 {
                                ctx.fill(Path(roundedRect:CGRect(x:-textWidth/2-3,y:-pts*0.6,width:textWidth+6,height:pts*1.2),cornerRadius:3),with:.color(.rust))
                            }
                            ctx.draw(text,at:.zero,anchor:.center)
                        }.allowsHitTesting(false)
                    }
                }.frame(width:w,height:h)
            }
        }
    }
}
