import DockMagicKit
import SwiftUI

struct RangeRibbon: DockWidget {
    let id = "range-ribbon"
    let name = "Range Ribbon"
    let symbol = "drop.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 508, height: 618)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["History","Target","Date picker","Single reading","Metric log"] }
    func tile(_ c: TileContext) -> some View { RibbonTile(c:c, model: c.isPreview ? example(c.previewState,c.previewExample) : .shared) }
    func popup(_ c: PopupContext) -> some View { RibbonPopup(model: c.isPreview ? example(c.previewState,c.previewExample) : .shared, example:c.previewExample) }

    private func example(_ state: PreviewState?, _ page: String?) -> LoomModel {
        var log = Book()
        if state == .empty { return LoomModel(preview:log) }
        if state == .loading { return LoomModel(preview:log,state:.loading) }
        if state == .failed { return LoomModel(preview:log,state:.failed) }
        let samples = [117,140,189,175,99,68,85,162,201,143,127,93,69,88,112,177,192,129,95,132,158,148,107,64,81,108,130,216,173,137,80,111]
        let now = Date()
        for (i,value) in samples.enumerated() {
            let time = now.addingTimeInterval(-Double(i*33360 + (i%3)*1340))
            log.readings.append(Reading(ticks:value*10,time:time,meal:Meal.allCases[i%4]))
        }
        if page == "Target" || page == "Metric log" { log.unit = .mmol }
        if page == "Single reading" {
            log.readings = [Reading(ticks: 1800, time: now, meal: .bed)]
            log.draft.field.text = "180"
            log.draft.time = now
            log.draft.editing = log.readings.first?.id
            log.draft.meal = .bed
        }
        return LoomModel(preview:log)
    }
}
struct RibbonTile: View {
    let c: TileContext
    @ObservedObject var model: LoomModel
    var stats: Summary { model.summary }
    var w: CGFloat { c.size.width }
    var h: CGFloat { c.size.height }
    var caption: String? {
        switch model.phase {
        case .loading: "Loading"
        case .failed: "Read error"
        case .unsaved: "Unsaved"
        case .ready: stats.items.isEmpty ? (model.book.readings.isEmpty ? "Add reading" : "No recent readings") : nil
        }
    }
    var event: Pull? { model.pull }
    func label(_ s:String, _ size: CGFloat, _ color: Color = .linen, _ bold: Bool = false) -> some View {
        Text(s).font(.system(size:size,weight:bold ? .heavy : .semibold,design:s.count > 7 || w < 40 ? .default : .rounded).width(.condensed))
            .monospacedDigit().foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.76)
    }
    @ViewBuilder var face: some View {
        let big = w >= 220 && h >= 80
        let side = c.edge != .bottom
        let value = stats.percent(.inside)
        let dye = stats.items.first.map { stats.target.band($0.ticks).dye } ?? .linen
        if let caption {
            let small = w < 60
            VStack(spacing: h > 40 ? 2 : 0) {
                if h >= 48 { label("Range Ribbon",big ? 19 : 11,.honey,true) }
                Loom(stats:Summary(Book(),now:Date()), event:nil)
                label(small ? shortCaption : caption,big ? 16 : 11,.linen,true)
            }.padding(.horizontal,small ? 3 : 6).padding(.vertical,h > 40 ? 5 : 2)
        } else if side || h < 43 {
            if side && h < 28 {
                HStack(spacing:1) {
                    Loom(stats:stats,event:event, miniature:h < 80, side:side).frame(width:h-3,height:6)
                        .rotationEffect(.degrees(-90)).frame(width:6,height:h-3)
                    VStack(spacing:0) {
                        label("Range",10,.flax).frame(height:10)
                        label(value,11,.sea,true).frame(height:11)
                    }
                }.padding(.horizontal,1.5)
            } else if side && h < 44 {
                VStack(spacing:0) {
                    label("In range",10,.flax).frame(height:9)
                    label(value,13,.sea,true).frame(height:11)
                    Canvas { context, size in
                        let font = Font.system(size:10,weight:.bold).width(.compressed)
                        let reading = context.resolve(Text(stats.latest).font(font).foregroundColor(dye))
                        let width = reading.measure(in: CGSize(width:200,height:20)).width
                        context.translateBy(x:size.width/2,y:size.height/2-0.6)
                        context.scaleBy(x:min(1,size.width/max(1,width)),y:1)
                        context.draw(reading,at:.zero,anchor:.center)
                    }.frame(height:10)
                }.padding(.horizontal,2)
            } else if side {
                VStack(spacing:0) {
                    label("In range",h >= 60 ? 11 : 10,.flax)
                        .frame(height:h < 60 ? 10 : 12)
                    label(value,min(23,max(13,h*0.32)),.sea,true).frame(height:h*0.33)
                    Loom(stats:stats,event:event, miniature:h < 80, side:side)
                    if h >= 44 {
                        label(w >= 94 && stats.latest.count <= 9 ? "Latest " + stats.latest : stats.latest,10.5,dye,true)
                            .frame(height:14)
                    }
                }.padding(.horizontal,3).padding(.vertical,h >= 60 ? 3 : 1)
            } else {
                VStack(spacing:0) {
                    HStack(alignment:.firstTextBaseline,spacing:3) {
                        label(value,h*0.44,.sea,true).fixedSize()
                        label("in range",10,.flax)
                    }
                    label(stats.latest,h*0.35,dye,true)
                }.padding(.horizontal,4)
            }
        } else {
            VStack(spacing:big ? 4 : 1) {
                HStack(alignment:.center,spacing:3) {
                    VStack(alignment:.leading,spacing:0) {
                        label(w >= 172 ? "In range · 14 days" : "In range",big ? 14 : 10,.flax)
                        label(value,big ? min(h*0.32,36) : 18,.sea,true)
                    }.fixedSize()
                    Spacer(minLength:0)
                    VStack(alignment:.trailing,spacing:0) {
                        label(w >= 172 ? "Latest glucose" : "Latest",big ? 14 : 10,.flax)
                        label(stats.latest,big ? 20 : 13,dye,true)
                    }
                }
                Loom(stats:stats,event:event, miniature:h < 80, side:side)
            }.padding(.horizontal,big ? 12 : 6).padding(.vertical,big ? 7 : 3)
        }
    }
    var shortCaption: String {
        switch model.phase {
        case .loading: "Loading"
        case .failed: "Error"
        case .unsaved: "Unsaved"
        case .ready: "Empty"
        }
    }
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: min(14,h*0.18),style:.continuous)
        face.frame(width:w,height:h)
            .background { Cloth().overlay(c.isPressed ? Color.black.opacity(0.4) : c.isHovered ? Color.honey.opacity(0.13) : .clear).clipShape(shape) }
            .overlay { shape.strokeBorder(c.isPressed ? Color.linen : c.isPopupOpen ? .sea : .honey.opacity(c.isHovered ? 0.9 : 0.32),lineWidth:c.isPopupOpen ? 2 : 1) }
            .tileValue(caption ?? "\(stats.percent(.inside)) in range over 14 days. Latest \(stats.latest).")
    }
}
