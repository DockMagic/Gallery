import DockMagicKit
import SwiftUI

struct StairRise: DockWidget {
    let id = "stair-rise"
    let name = "Stair Rise"
    let symbol = "stairs"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var popupSizing: PopupSizing {
        let size = CGSize(width:560,height:650)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Garden","Loft","Long flight","Invalid","Limit","Building"] }
    func tile(_ c: TileContext) -> some View { StairRiseTile(c:c) }
    func popup(_ c: PopupContext) -> some View { StairRisePopup(c:c) }
}

struct StairRiseTile: View {
    let c: TileContext
    @ObservedObject private var book = PlanBook.shared
    private var state: SheetState { c.isPreview ? .preview(c.previewState,c.previewExample) : book.state }
    private var stairs: some View { StairDrawing(draft:issue ? nil : state.draft,preview:c.isPreview,full:c.tier == .full,previewPhase:c.previewExample == "Building" ? 0.53 : 1) }
    private var issue: Bool { state == .failed || state.draft?.issue != nil || (!c.isPreview && book.unsaved) }
    private var caption: String { !c.isPreview && book.unsaved ? "Save error" : state.message }
    private var current: Flight? { !c.isPreview && book.unsaved ? nil : state.draft?.plan?.active }
    var body: some View {
        let w = c.size.width, h = c.size.height
        let rounding = min(13,h*0.17)
        let shape = RoundedRectangle(cornerRadius:rounding,style:.continuous)
        ZStack {
            Kraft(grid:true)
            if c.isHovered { Color.chalk.opacity(0.25) }
            if c.isPressed { Color.rust.opacity(0.26) }
            if let f = current, c.tier != .full, c.edge == .bottom || w >= 47 {
                compact(f,w:w,h:h)
            } else if c.edge == .bottom {
                HStack(spacing:w*0.025) {
                    stairs.frame(width:w*(h >= 46 ? 0.42 : 0.39))
                    info(w:w*0.48,h:h,side:false)
                }.padding(.horizontal,4).padding(.vertical,3)
            } else if h >= 55 {
                VStack(spacing:0) {
                    stairs.frame(height:h-43)
                    info(w:w-8,h:h,side:true)
                }.padding(.horizontal,4).padding(.bottom,3)
            } else {
                smallSide(w:w,h:h)
            }
        }
        .frame(width:w,height:h)
        .foregroundStyle(issue ? Color.rust : .ink)
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.isPressed ? Color.ink : c.isPopupOpen ? .rust : c.isHovered ? .chalk : .ink.opacity(0.55),
                                    lineWidth:c.isPopupOpen || c.isPressed ? 2.5 : c.isHovered ? 2 : 1))
        .tileValue(current.map { "\($0.steps) steps, rise \(Measure.label($0.rise)) mm, going \(Measure.label($0.going)) mm" } ?? caption)
        .task { if !c.isPreview { await book.load() } }
    }

    @ViewBuilder func compact(_ f:Flight,w:CGFloat,h:CGFloat) -> some View {
        let side = c.edge != .bottom
        let short = Measure.label(f.rise) + "/" + Measure.label(f.going) + "mm"
        let pair = Measure.label(f.rise) + " / " + Measure.label(f.going) + " mm"
        let available = side ? w-7 : w*0.67
        let fits = CGFloat(short.count)*4.45 <= available
        let sideSize = max(10.5,min(16,w * (f.steps > 9 ? 0.19 : 0.22)))
        let title = Text("\(f.steps) steps")
            .font(.system(size:side ? sideSize : min(18,max(12,h*0.41)),weight:.heavy,design:side ? .default : .serif))
            .fontWidth(side || f.steps >= 100 ? .compressed : .standard)
            .lineLimit(1).minimumScaleFactor(0.77)
        let sizes = ViewThatFits(in:.horizontal) {
            Text(pair).fontWidth(.condensed)
            Text(short).fontWidth(.compressed)
        }.font(.system(size:10,weight:.bold)).lineLimit(1).frame(width:available)
        if side && fits && f.steps < 100 {
            VStack(spacing:0) {
                HStack(spacing:1) {
                    stairs.frame(width:w < 57 ? 10 : w*0.27,height:h-17)
                    title.layoutPriority(1)
                }.frame(width:w-6)
                sizes
            }
        } else if side {
            smallSide(w:w,h:h)
        } else if fits && f.steps < 100 {
            HStack(spacing:1) {
                stairs.frame(width:w*0.23,height:h-7)
                VStack(spacing:-1) {
                    title
                    sizes
                }
            }
        } else {
            HStack(spacing:2) {
                stairs.frame(width:w*0.36,height:h-6)
                VStack(spacing:-1) {
                    Text("\(f.steps)").font(.system(size:h*0.41,weight:.heavy,design:.serif))
                    Text("steps").font(.system(size:10,weight:.bold))
                }.frame(width:w*0.54)
            }
        }
    }

    @ViewBuilder func info(w: CGFloat,h: CGFloat,side: Bool) -> some View {
        let large = !side && h >= 50
        let fontSize = side ? 15.0 : large ? min(34,h*0.345) : max(12,min(h*0.41,w*0.29))
        if let f = current {
            VStack(alignment:side ? .center : .leading,spacing:side ? -1 : large ? h*0.012 : 0) {
                Text("\(f.steps) steps")
                    .font(.system(size:fontSize,weight:.heavy,design:.serif)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.68)
                if side || large {
                    dimension("Rise",f.rise,size:side ? 10 : max(10,h*0.16),width:w)
                    dimension("Going",f.going,size:side ? 10 : max(10,h*0.16),width:w)
                }
            }.frame(width:w)
        } else {
            VStack(spacing:1) {
                if side || large {
                    Text("Stair Rise").font(.system(size:side ? 14 : fontSize*0.87,weight:.bold,design:.serif))
                }
                Text(caption).font(.system(size:side ? 11 : max(10,min(h*0.22,17)),weight:.bold))
            }.lineLimit(1).minimumScaleFactor(0.83).frame(width:w)
        }
    }
    func dimension(_ word:String,_ value:Double,size:CGFloat,width:CGFloat) -> some View {
        let label = Measure.label(value)
        let tight = width/size < 8.4 || label.count >= 5
        return HStack(spacing:1) {
            Text(word)
            Spacer(minLength:0)
            Text(label + (label.count > 5 && tight ? "mm" : " mm")).bold().monospacedDigit()
        }
        .font(.system(size:size,weight:.medium))
        .fontWidth(label.count > 6 && width/size < 8.4 ? .compressed : tight ? .condensed : .standard)
        .lineLimit(1).minimumScaleFactor(0.72).frame(width:width)
    }
    @ViewBuilder func smallSide(w:CGFloat,h:CGFloat) -> some View {
        if let f = current {
            if w >= 47 {
                HStack(spacing:1) {
                    stairs.frame(width:w*0.40,height:h-6)
                    VStack(spacing:-2) {
                        Text("\(f.steps)").font(.system(size:f.steps > 99 ? min(18,w*0.253) : min(22,h*0.5),weight:.heavy,design:f.steps > 99 ? .default : .serif)).fontWidth(f.steps > 99 ? .condensed : .standard).monospacedDigit()
                        Text("steps").font(.system(size:max(10,h*0.25),weight:.bold)).fontWidth(.condensed)
                    }.frame(width:w*0.45)
                }.minimumScaleFactor(0.75)
            } else {
                VStack(spacing:-1) {
                    HStack(spacing:1) {
                        Text("\(f.steps)").font(.system(size:max(11,h*0.42),weight:.heavy)).fontWidth(f.steps > 9 ? .compressed : .standard)
                        stairs.frame(width:max(10,w-8-CGFloat(String(f.steps).count)*5.5),height:h*0.47)
                    }
                    Text("steps").font(.system(size:10,weight:.bold))
                }
            }
        } else {
            VStack(spacing:0) {
                stairs.frame(width:w-8,height:max(9,h-16))
                Text(issue ? "Error" : state == .loading ? "Wait" : state.draft?.blank == true ? "Add" : "Edit")
                    .font(.system(size:10,weight:.bold))
            }
        }
    }
}
