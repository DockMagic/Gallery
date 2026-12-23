import SwiftUI
import DockMagicKit

struct HotPotato: DockWidget {
    let id = "hot-potato"
    let name = "Hot Potato"
    let symbol = "flame.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:520,height:604)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Passing","Catch","One-to-one","People","Quick add","Snooze","Edit"] }
    func tile(_ c:TileContext) -> some View {
        PotatoTile(c:c,store:c.isPreview ? Pantry(sample:c.previewState,example:c.previewExample) : .shared)
    }
    func popup(_ c:PopupContext) -> some View {
        Kitchen(c:c,store:c.isPreview ? Pantry(sample:c.previewState,example:c.previewExample) : .shared)
    }
}

struct PotatoTile:View {
    let c: TileContext
    @ObservedObject var store: Pantry
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let items = store.book.list()
        let lead = items.first
        let count = store.book.overdue(store.today)
        let heat = lead?.heat(store.today) ?? .idle
        let issue = store.phase == .failed || store.problem != nil
        let loading = store.phase == .loading
        let showsCount = lead != nil && !loading && !issue
        let label = issue ? "Retry" : loading ? (side && w<48 ? "Wait" : "Loading") : store.book.items.isEmpty ? "Add" : "Done"
        let accent:Color = issue ? .ember : heat.tint
        let value = showsCount ? "\(count) overdue" : label
        let toss = !reduce && (store.flight != nil || c.previewExample == "Passing" || c.previewExample == "Catch")
        let shape = RoundedRectangle(cornerRadius:min(18,h*0.23),style:.continuous)
        ZStack {
            shape.fill(LinearGradient(colors:[Color(0x472b31),.pan],startPoint:.topLeading,endPoint:.bottomTrailing))
            shape.fill(accent.opacity(c.isPressed ? 0.32 : c.isPopupOpen ? 0.18 : c.isHovered ? 0.11 : 0))
            shape.strokeBorder(accent.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.9 : c.isPressed ? 0.65 : 0.28),lineWidth:c.isPopupOpen ? 2 : 1)
            if side && tiny && showsCount && !toss && count < 100 {
                HStack(spacing:0) {
                    drawing(false,heat:heat).frame(width:w-20,height:h-5)
                    VStack(spacing:-2) {
                        Text(String(count)).font(.system(size:11,weight:.heavy,design:.rounded)).foregroundStyle(accent)
                        Text("late").font(.system(size:10,weight:.bold).width(.condensed))
                    }.frame(width:17)
                }
            } else if side && !full && !tiny && showsCount && !toss && count < 100 {
                HStack(spacing:0) {
                    drawing(false,heat:heat).frame(width:w*0.51,height:h-4)
                    VStack(spacing:-2) {
                        Text(String(count)).font(.system(size:min(20,h*0.48),weight:.heavy,design:.rounded)).foregroundStyle(accent)
                        Text("late").font(.system(size:max(10,h*0.27),weight:.bold,design:.rounded))
                    }.frame(width:w*0.45)
                }
            } else if side {
                let font:CGFloat = full ? min(23,h*0.31) : tiny ? 11 : 14
                let band = tiny ? 11.5 : font*1.16
                VStack(spacing:0) {
                    HStack(spacing:1) {
                        drawing(toss,heat:showsCount ? heat : .idle)
                        if tiny && showsCount && count > 9 {
                            Text(String(count)).font(.system(size:11,weight:.heavy).width(.condensed))
                                .foregroundStyle(accent).fixedSize()
                        }
                    }.frame(width:w-4,height:max(1,h-band-(tiny ? 2 : 3)))
                    if showsCount {
                        if tiny && count > 9 {
                            Text("late").font(.system(size:10,weight:.bold,design:.rounded)).frame(height:band)
                        } else {
                            countView(count,word:tiny || w<66 || count>9 ? "late" : "overdue",font:font,accent:accent)
                                .frame(width:w-5,height:band)
                        }
                    } else {
                        Text(label).font(.system(size:min(14,font),weight:.bold,design:.rounded))
                            .minimumScaleFactor(0.82).frame(width:w-4,height:band)
                    }
                }
            } else {
                let space = min(w*0.43,h*(toss ? 1.48 : 1.12))
                HStack(spacing:1) {
                    drawing(toss,heat:showsCount ? heat : .idle).frame(width:space,height:h-6)
                    VStack(alignment:.leading,spacing:0) {
                        if full || (!tiny && !showsCount) {
                            Text("Hot Potato").font(.system(size:max(10,min(16,h*0.2)),weight:.bold,design:.rounded))
                                .foregroundStyle(Color.toast)
                        }
                        if showsCount {
                            countView(count,word:tiny || count>9 ? "late" : "overdue",font:max(14,h*(full ? 0.39 : 0.43)),accent:accent)
                            if full {
                                Text("\(items.count) open").font(.system(size:max(10,h*0.18),weight:.medium,design:.rounded))
                                    .foregroundStyle(Color.dim)
                            }
                        } else {
                            Text(full && !issue && !loading ? (store.book.items.isEmpty ? "Add first" : "All done") : label)
                                .font(.system(size:max(11,min(18,h*0.32)),weight:.bold,design:.rounded))
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading).minimumScaleFactor(0.8)
                }.padding(.horizontal,4)
            }
        }
        .lineLimit(1).foregroundStyle(Color.milk)
        .frame(width:w,height:h)
        .tileValue("Hot Potato, \(value)")
        .onAppear { store.checkDay() }
        .onChange(of:c.dockVisible) { _,_ in store.checkDay() }
    }
    func countView(_ n:Int,word:String,font:CGFloat,accent:Color) -> some View {
        HStack(alignment:.firstTextBaseline,spacing:font>16 ? 4 : 2) {
            Text(String(n)).font(.system(size:n>99 ? max(12,font*0.76) : font,weight:.heavy,design:.rounded)).monospacedDigit()
                .foregroundStyle(accent)
            Text(word).font(.system(size:max(10,font*0.59),weight:.bold,design:.rounded))
        }.minimumScaleFactor(0.75)
    }
    @ViewBuilder func drawing(_ tossing:Bool,heat:Heat) -> some View {
        if tossing {
            Toss(heat:store.flight?.potato.heat(store.today) ?? heat,preview:c.previewExample).id(store.flight?.id)
        } else {
            Portrait(heat:heat,active:!c.isPreview && c.dockVisible)
                .id(c.isHovered)
                .id(store.today)
        }
    }
}
