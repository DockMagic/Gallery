import DockMagicKit
import SwiftUI

struct SideLot: DockWidget {
    let id = "side-lot"
    let name = "Side Lot"
    let symbol = "car.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Follow-up","Resolved"] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:500,height:510)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { LotTile(c:c) }
    func popup(_ c:PopupContext) -> some View { Panel(c:c) }
}

struct Asphalt:View {
    @Environment(\.dmTheme) var t
    var body:some View {
        Canvas { g,size in
            let rect = Path(CGRect(origin:.zero,size:size))
            g.fill(rect,with:.linearGradient(Gradient(colors:[t.raised,t.surface]),startPoint:.zero,endPoint:CGPoint(x:size.width,y:size.height)))
            var grain = Path()
            for i in 0..<min(4500,Int(size.width*size.height/10)) {
                let x = (Double(i)*17.31).truncatingRemainder(dividingBy:max(1,size.width))
                let y = (Double(i*i)*0.731).truncatingRemainder(dividingBy:max(1,size.height))
                grain.addRect(CGRect(x:x,y:y,width:0.8,height:0.7))
            }
            g.fill(grain,with:.color(t.primaryText.opacity(0.09)))
        }
    }
}

struct Bay:View {
    @Environment(\.dmTheme) var t
    var paint:Int? = nil
    var ticket = false
    var lines = true
    var mirrored = false
    var travel:CGFloat = 0
    var body:some View {
        Canvas { g,size in
            let s = min(size.width/100,size.height/60)
            g.translateBy(x:(size.width-100*s)/2,y:(size.height-60*s)/2)
            g.scaleBy(x:s,y:s)
            func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ color:Color) {
                g.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(color))
            }
            if lines {
                for y:CGFloat in [1,55] { box(1,y,96,4,1,t.primaryText.opacity(0.75)) }
                box(1,2,4,56,1,t.primaryText.opacity(0.75))
            }
            guard let index = paint else {
                if mirrored { g.translateBy(x:100,y:0); g.scaleBy(x:-1,y:1) }
                g.draw(Text("P").font(.system(size:36,weight:.bold)).foregroundColor(t.secondaryText.opacity(0.52)),at:CGPoint(x:50,y:30))
                return
            }
            let paint:Color
            switch index {
            case 0: paint = t.hue(.teal,.mark)
            case 1: paint = t.hue(.orange,.mark)
            case 2: paint = t.hue(.blue,.mark)
            case 3: paint = t.hue(.pink,.mark)
            case 4: paint = t.hue(.lime,.mark)
            case 5: paint = t.hue(.violet,.mark)
            case 6: paint = t.hue(.yellow,.mark)
            default: paint = t.hue(.cyan,.mark)
            }
            g.translateBy(x:travel*106,y:-travel*10)
            g.translateBy(x:51,y:30)
            g.rotate(by:.degrees(-Double(travel)*19))
            g.translateBy(x:-51,y:-30)
            box(12,11,79,41,13,t.surface)
            box(11,9,79,41,13,paint)
            box(15,10,69,4,2,t.primaryText.opacity(0.38))
            box(20,13,54,33,10,t.surface)
            box(29,12,26,35,6,paint)
            box(31,16,22,27,5,t.primaryText.opacity(0.32))
            for y:CGFloat in [15,36] {
                box(84,y,5,9,2,t.primaryText)
                box(12,y,4,9,2,t.critical)
            }
            for y:CGFloat in [6,47] { box(59,y,6,6,2,paint) }
            if ticket {
                var paper = g
                paper.translateBy(x:64,y:24)
                paper.rotate(by:.degrees(-12))
                paper.fill(Path(roundedRect:CGRect(x:-7,y:-10,width:14,height:20),cornerRadius:1),with:.color(.white))
                paper.fill(Path(CGRect(x:-7,y:-10,width:14,height:7)),with:.color(.yellow))
                paper.fill(Path(CGRect(x:-5,y:0,width:9,height:1.6)),with:.color(t.surface))
            }
            var blade = Path()
            blade.move(to:CGPoint(x:73,y:41))
            blade.addLine(to:CGPoint(x:67,y:32))
            blade.addLine(to:CGPoint(x:56,y:28))
            g.stroke(blade,with:.color(t.secondaryText),lineWidth:3.6)
            g.stroke(blade,with:.color(.black),lineWidth:2.1)
        }.aspectRatio(5/3,contentMode:.fit)
    }
}

struct MiniLot:View {
    let cars:[Car]
    let slots:Int
    let now:Date
    var moving:UUID?
    var travel:CGFloat = 0
    @Environment(\.dmTheme) var t
    var body:some View {
        HStack(spacing:2) {
            column(0)
            if slots == 4 {
                VStack(spacing:3) {
                    ForEach(0..<4,id:\.self) { _ in Rectangle().fill(t.warning.opacity(0.84)) }
                }.frame(width:1.5)
                column(2)
            }
        }.padding(2).background(Asphalt()).clipShape(RoundedRectangle(cornerRadius:4))
    }
    func column(_ start:Int) -> some View {
        VStack(spacing:0) {
            ForEach(start..<(start + min(slots,2)),id:\.self) { i in
                let car = cars.indices.contains(i) ? cars[i] : nil
                Bay(paint:car?.paint,ticket:car?.ticket(now) ?? false,mirrored:start != 0,travel:car?.id == moving ? travel : 0)
                    .scaleEffect(x:start == 0 ? 1 : -1,y:1)
                    .clipped()
            }
        }
    }
}

// Sleep until a visible age or ticket changes. SwiftUI cancels the
// pending wake when the deadline changes or the face disappears.
struct AgeContent<Content:View>:View {
    let cars:[Car]
    @ViewBuilder var content:(Date)->Content
    @State private var revision = 0

    var body:some View {
        let _ = revision
        let now = Date()
        let deadline = cars.compactMap { $0.nextChange(after:now) }.min()
        content(now)
            .task(id:deadline) {
                guard let deadline else { return }
                do {
                    try await Task.sleep(for:.seconds(max(0.05,min(86400,deadline.timeIntervalSinceNow))))
                    try Task.checkCancellation()
                    revision &+= 1
                } catch { return }
            }
            .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in
                if !cars.isEmpty { revision &+= 1 }
            }
    }
}

struct LotTile:View {
    let c:TileContext
    @ObservedObject var store = Store.shared
    @Environment(\.dmTheme) var t
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var start:Date?
    var body:some View {
        let lot = c.isPreview ? (c.previewState == .empty ? Lot() : Lot.sample(Date())) : store.lot
        let bad = c.isPreview ? c.previewState == .failed : store.checkLot
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        let full = c.tier == .full
        let wide = c.edge == .bottom
        let h = c.size.height
        let count = lot.parked.count
        let slots = full || wide ? 4 : c.tier == .glyph ? 1 : 2
        let cars = bad || loading ? [] : slots == 1 ? Array(lot.spaces(2).suffix(1)) : lot.spaces(slots)
        AgeContent(cars:c.isPreview ? [] : cars) { now in
            let age = lot.oldest?.age(now) ?? "Empty"
            let caption = count == 0 ? "Empty" : "Oldest " + age.lowercased()
            let art = Group {
                if let start, !reduced, !c.isPreview, !bad, !loading {
                    DMAnimation(c,fps:30) { _ in
                        MiniLot(cars:cars,slots:slots,now:now,moving:store.arrival,
                                travel:drivePosition(elapsed:Date().timeIntervalSince(start),leaving:false))
                    }
                } else {
                    MiniLot(cars:cars,slots:slots,now:now)
                }
            }
            let number = Text(!wide && !full && count > 99 ? "99+" : count > 999 ? "999+" : String(count))
                .font(.system(size:full ? min(26,max(19,h*0.38)) : max(12,h*0.43),weight:.bold)).monospacedDigit()
                .fontWidth(count >= 10 ? .condensed : .standard).minimumScaleFactor(0.86).layoutPriority(1)
            let title = Text("Side Lot").font(.system(size:11,weight:.semibold)).foregroundStyle(t.hue(.teal,.text))
            let label = Text(caption).font(.system(size:wide && h > 64 ? 13 : caption.count > 14 ? 10 : 11,weight:.medium)).fontWidth(.condensed).minimumScaleFactor(0.91)
            if bad || loading {
                HStack(spacing:3) {
                    if full { Bay().frame(width:c.size.width*0.32) }
                    VStack(spacing:1) {
                        Image(systemName:bad ? "exclamationmark.triangle" : "hourglass").font(.system(size:12))
                        if full && wide { Text(bad ? "Check lot" : "Loading").font(.system(size:11)) }
                    }
                }.foregroundStyle(t.secondaryText)
            } else if full && wide {
                HStack(spacing:4) {
                    art.frame(width:c.size.width*0.445,height:h*0.95)
                    VStack(spacing:1) {
                        HStack(spacing:4) { number; if count < 100 { title } }
                        label
                    }
                }.tileValue("\(count) parked, oldest \(age)")
            } else if full {
                VStack(spacing:0) {
                    HStack(spacing:4) { number; art.frame(width:count >= 100 ? 27 : 44,height:h*0.52) }
                    title
                    label
                }.tileValue("\(count) parked, oldest \(age)")
            } else {
                HStack(spacing:2) {
                    art.frame(width:c.size.width*(wide ? 0.53 : count >= 10 ? 0.33 : 0.55),height:h)
                    number
                }.tileValue("\(count) parked")
            }
        }.foregroundStyle(t.primaryText).lineLimit(1)
        .onChange(of:store.arrival) { _,id in
            if !reduced && !c.isPreview && id != nil { start = Date() }
        }
        .task(id:start) {
            guard start != nil else { return }
            do {
                try await Task.sleep(for:.milliseconds(430))
                start = nil
            } catch { return }
        }
    }
}
