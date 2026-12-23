import DockMagicKit
import SwiftUI

struct RecordTelescope: DockWidget {
    let id = "record-telescope"
    let name = "Record Telescope"
    let symbol = "star.circle"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 60 }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 564, height: 592)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Offline","Lookup error","Checking","Change log","Edit","Many records","Match flare","Storage error"] }
    func tile(_ c: TileContext) -> some View { ScopeTile(c:c) }
    func popup(_ c: PopupContext) -> some View { ObservatoryPanel(c:c) }
}

struct Reading {
    var book: Book
    var trouble: [UUID:Trouble] = [:]
    var checking = false
    var loading = false
    var readError = false
    var saveError = false
    var sweep = 0
    var lit: UUID?
    var flarePreview: Double?
    var problem: Trouble? { trouble.values.contains(.offline) ? .offline : trouble.values.first }
    // Reserve the whole face for states with no answer to count.
    var face: String? {
        if book.watches.contains(where: { $0.answer != nil }) { return nil }
        if readError { return "Read error" }
        if saveError { return "Save error" }
        if loading { return "Loading" }
        if book.watches.isEmpty { return "Add DNS" }
        if problem != nil { return problem == .offline ? "Offline" : "Failed" }
        return checking ? "Checking" : "Unchecked"
    }

    var countWarning: String? {
        if problem == .offline { return "Offline" }
        if problem != nil || saveError || readError { return "Error" }
        return nil
    }

    var label: String {
        if let face { return face }
        let count = book.countLabel + " DNS records matched"
        return countWarning.map { $0 + ", " + count } ?? count
    }

    static func get(_ model: Observatory, _ preview: Bool, _ state: PreviewState?, _ example: String?) -> Reading {
        guard preview else {
            return Reading(book:model.book,trouble:model.trouble,checking:model.checking,
                           loading: !model.ready && !model.readError,readError:model.readError,
                           saveError:model.saveError,sweep:model.sweep,lit:model.lastLit)
        }
        if state == .empty { return Reading(book:Book()) }
        if state == .loading { return Reading(book:Book(),loading:true) }
        if example == "Storage error" { return Reading(book:Book(),readError:true) }
        if example == "Checking" { return Reading(book:sample,checking:true) }
        if example == "Match flare" { return Reading(book:sample,flarePreview:1.0/3) }
        var demo = sample
        if example == "Lookup error", let first = demo.watches.first {
            return Reading(book:demo,trouble:[first.id:.failed])
        }
        if example == "Many records" {
            for i in 1...10 {
                var w = sample.watches[0]
                w.id = UUID()
                w.log = []
                w.target.host = "edge-\(i).example.org"
                demo.watches.append(w)
            }
        }
        if state == .failed || example == "Offline" {
            if state == .failed {
                for i in demo.watches.indices {
                    demo.watches[i].answer = nil
                    demo.watches[i].checked = nil
                    demo.watches[i].log = []
                }
            }
            return Reading(book:demo,trouble:Dictionary(uniqueKeysWithValues:demo.watches.map { ($0.id, example == "Offline" ? Trouble.offline : .failed) }))
        }
        if example == "Edit", let w = demo.watches.first {
            demo.draft = Draft(id:w.id,host:w.target.host,kind:w.target.kind,value:w.target.expected)
        }
        return Reading(book:demo)
    }

    private static let sample: Book = {
        let items: [(String,Kind,String,String)] = [
            ("atlas.example",.A,"192.0.2.42","192.0.2.42"),
            ("mail.example",.MX,"10 mx.example","20 old.example"),
            ("docs.example",.CNAME,"pages.example","pages.example"),
            ("nova.example",.AAAA,"2001:db8::4","2001:db8::2"),
            ("studio.example",.TXT,"site-verification","site-verification")
        ]
        var book = Book()
        for (i,item) in items.enumerated() {
            var watch = Watch(target: Target(host:item.0,kind:item.1,expected:item.2))
            let date = Date(timeIntervalSince1970: 1782906600 - Double(i)*57)
            if i == 0 { _ = watch.observe(Answer(values:["192.0.2.8"],ttl:600),at:date.addingTimeInterval(-540)) }
            _ = watch.observe(Answer(values:[item.3],ttl:300),at:date)
            book.watches.append(watch)
        }
        return book
    }()
}

// Telescope and sky get disjoint rectangles, including during a press or flare.
struct MiniatureLayout {
    let telescope: CGRect
    let sky: CGRect
    let overflow: CGRect?
    let visible: Int
    let radius: CGFloat

    init(width w: CGFloat, height h: CGFloat, count: Int, showOverflow: Bool) {
        let narrow = w < 30
        let capacity = w >= 110 ? 12 : w >= 64 && h >= 42 ? 8 : 5
        let clipped = count > capacity && showOverflow
        visible = min(count,narrow && clipped && w < 17 ? 3 : capacity)
        let field: CGRect
        if narrow {
            let side = min(w, h * (clipped ? 0.36 : 0.55))
            telescope = CGRect(x:(w-side)/2,y:h-side-0.6,width:side,height:side)
            field = CGRect(x:0,y:0,width:w,height:max(1,h-side-0.6))
        } else {
            let side = min(w * 0.52, h * 0.9)
            let offset = max(1,(w * 0.50-side)*0.62)
            telescope = CGRect(x:offset,y:(h-side)/2,width:side,height:side)
            let left = telescope.maxX
            field = CGRect(x:left,y:1,width:w-left,height:h-2)
        }
        let label: CGFloat = clipped ? (narrow ? 11 : 13) : 0
        overflow = clipped ? CGRect(x:field.minX,y:field.maxY-label,width:field.width,height:label) : nil
        sky = CGRect(x:field.minX,y:field.minY,width:field.width,height:max(1,field.height-label))
        let factor: CGFloat = visible > 8 ? 0.105 : visible > 5 ? 0.12 : visible > 1 ? (narrow ? 0.128 : 0.17) : 0.245
        radius = max(0.85,min(10,min(sky.width,sky.height)*factor))
    }

    func point(_ index: Int) -> CGPoint {
        // Stagger the five stars into a small constellation. Denser skies get extra rows.
        let x: CGFloat
        let y: CGFloat
        if sky.height < 5 {
            return CGPoint(x:sky.minX+sky.width*(CGFloat(index)+0.5)/CGFloat(max(1,visible)),y:sky.midY+0.4)
        } else if visible > 5 {
            let columns = visible > 8 ? 3 : 2
            let rows = (visible + columns - 1) / columns
            x = CGFloat(index % columns) / CGFloat(columns - 1)
            y = (CGFloat(index / columns) + (index % 2 == 0 ? 0 : 0.27)) / (CGFloat(rows) - 0.73)
        } else {
            let positions: [(CGFloat,CGFloat)] = [(0,0.04),(1,0.16),(0.46,0.5),(0,0.84),(1,0.98)]
            (x,y) = visible == 1 ? (0.5,0.5) : positions[index]
        }
        let margin = radius*1.7 + 0.6
        return CGPoint(x:sky.midX+(x-0.5)*max(0,sky.width-margin*2),
                       y:sky.midY+(y-0.5)*max(0,sky.height-margin*2))
    }
}

struct ScopeTile: View {
    let c: TileContext
    @ObservedObject private var model = Observatory.shared
    @Environment(\.accessibilityReduceMotion) var reduced

    var body: some View {
        let view = Reading.get(model,c.isPreview,c.previewState,c.previewExample)
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let stacked = side && h >= 48
        let tiny = side && !stacked
        let top = stacked ? h*0.51 : h
        // Leave room for the whole warning on the 35-point side glyph.
        let sideArt = view.countWarning == nil ? w*0.38 : min(w*0.38,max(9,w-26))
        let width = stacked ? w : (side ? sideArt : w*0.465)
        let shape = RoundedRectangle(cornerRadius:min(13,h*0.21),style:.continuous)
        ZStack {
            Ink.deep
            Firmament()
                .mask(LinearGradient(stops:[.init(color:.white,location:0),.init(color:.white,location:stacked ? 0.36 : 0.33),.init(color:.clear,location:stacked ? 0.53 : 0.46)],startPoint:stacked ? .top : .leading,endPoint:stacked ? .bottom : .trailing))
            if c.isHovered { Ink.ice.opacity(0.1) }
            if c.isPopupOpen { Ink.gold.opacity(0.13) }
            if c.isPressed { Ink.deep.opacity(0.48) }
            if tiny, let face = view.face {
                VStack(spacing:0) {
                    HStack(spacing:1) {
                        miniature(view,14,h*0.48)
                        Text("DNS").foregroundStyle(Ink.gold)
                    }
                    Text(face == "Add DNS" ? "Add" : face == "Offline" ? "Offline" :
                        view.problem != nil || view.readError || view.saveError ? "Error" :
                        face == "Unchecked" ? "Check" : "Wait")
                        .foregroundStyle(view.problem == nil && !view.readError && !view.saveError ? Ink.pale : Ink.coral)
                }.font(.system(size:10,weight:.semibold)).fontWidth(.condensed)
            } else if stacked {
                VStack(spacing:0) {
                    miniature(view,width,top)
                    legend(view,side:true,tiny:false,height:h-top)
                        .frame(width:w-6,height:h-top)
                }
            } else {
                HStack(spacing:0) {
                    miniature(view,width,h)
                    legend(view,side:side,tiny:tiny,height:h)
                        .frame(width:max(1,w-width-(tiny ? 1 : 4)),height:h)
                    Spacer(minLength:0)
                }
            }
        }
        .frame(width:w,height:h)
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPressed ? .white : c.isPopupOpen ? Ink.gold : c.isHovered ? Ink.ice : Ink.gold.opacity(0.48),lineWidth:c.isPressed || c.isPopupOpen ? 2 : 1))
        .tileValue(view.label)
        .task { if !c.isPreview { await model.load() } }
    }

    func miniature(_ view: Reading,_ w:CGFloat,_ h:CGFloat) -> some View {
        let layout = MiniatureLayout(width:w,height:h,count:view.book.watches.count,showOverflow:view.face == nil)
        var list = Array(view.book.watches.prefix(layout.visible))
        var revealed: UUID?
        if let lit = view.lit, !list.isEmpty, !list.contains(where: { $0.id == lit }),
           let recent = view.book.watches.first(where: { $0.id == lit && $0.matches }) {
            list[0] = recent
            revealed = recent.id
        }
        let extra = view.book.watches.count-list.count
        return ZStack {
            Sweep(tick:view.sweep)
            Telescope(pitch:c.isHovered && !c.isPressed ? 18 : 0).frame(width:layout.telescope.width,height:layout.telescope.height)
                .scaleEffect(c.isPressed ? 0.82 : 1)
                .animation(reduced ? nil : .easeOut(duration:0.22),value:c.isHovered)
                .animation(reduced ? nil : .easeOut(duration:0.18),value:c.isPressed)
                .position(x:layout.telescope.midX,y:layout.telescope.midY)
            ForEach(Array(list.enumerated()),id:\.element.id) { index,watch in
                Star(matched:watch.matches,radius:layout.radius,rising:watch.id == revealed,
                     previewPhase:index == 0 ? view.flarePreview : nil)
                    .position(layout.point(index))
            }
            if let area = layout.overflow {
                Text("+\(extra)").font(.system(size:10,weight:.semibold)).fontWidth(.condensed).foregroundStyle(Ink.mist)
                    .lineLimit(1).minimumScaleFactor(0.78)
                    .frame(width:area.width,height:area.height).clipped()
                    .position(x:area.midX,y:area.midY)
            }
        }.frame(width:w,height:h).clipped()
    }

    @ViewBuilder func legend(_ view:Reading,side:Bool,tiny:Bool,height h:CGFloat) -> some View {
        let book = view.book
        let small = h < 40
        let warning = view.countWarning
        let title = side ? (tiny ? "DNS" : "DNS match") : small ? "DNS match" : "DNS MATCHED"
        let ratio = side || h < 48 || book.watches.count > 99 ? "\(book.matched)/\(book.watches.count)" : book.countLabel
        let font = side ? min(22,h*0.49) : min(40,h*0.48)
        VStack(spacing:0) {
            if let face = view.face {
                if face != "Add DNS" && !tiny {
                    Text("DNS").font(.system(size:10,weight:.bold)).foregroundStyle(Ink.mist)
                }
                Text(face)
                    .font(.system(size:min(16,max(10,h*0.28)),weight:.semibold,design:.rounded))
                    .foregroundStyle(view.problem == nil && !view.readError && !view.saveError ? Ink.pale : Ink.coral)
                    .minimumScaleFactor(0.7)
            } else {
                Text(warning ?? title)
                    .font(.system(size:side || small ? 10 : min(16,h*0.18),weight:.bold))
                    .fontWidth(tiny && warning != nil ? .compressed : small && !side ? .condensed : .standard)
                    .tracking(side || small ? 0 : 0.6)
                    .foregroundStyle(warning == nil ? Ink.gold : Ink.coral).minimumScaleFactor(0.84)
                Text(ratio).font(.system(size:max(11,font),weight:.semibold,design:.rounded)).monospacedDigit()
                    .fontWidth(ratio.count > 4 && tiny ? .compressed : .standard).minimumScaleFactor(0.6).foregroundStyle(Ink.pale)
            }
        }.lineLimit(1).padding(.bottom,side && !tiny ? 3 : 0)
    }
}
