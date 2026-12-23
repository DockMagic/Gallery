import DockMagicKit
import SwiftUI

struct Submissions: DockWidget {
    let id = "submissions"
    let name = "Submissions"
    let symbol = "envelope"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:560,height:620)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Quiet","Draw","Edit","Calendar","Busy"] }
    func tile(_ c: TileContext) -> some View { SubmissionsTile(c:c) }
    func popup(_ c: PopupContext) -> some View { SubmissionsPopup(c:c) }
}

struct SubmissionsTile: View {
    let c: TileContext
    @ObservedObject var model = PostOffice.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var data: MailViewData { MailViewData(model,preview:c.isPreview,state:c.previewState,example:c.previewExample) }
    var body: some View {
        let d = data
        let queue = d.book.waiting
        let out = queue.count
        let late = d.book.lateCount(d.today)
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let stacked = side && h >= 60
        let tiny = side && (w < 59 || h < 38)
        let wide = !side && w >= 146
        let large = wide && h >= 98
        let label = d.face == .failed ? "Retry" : d.face == .loading ? "Loading" : d.face == .unsaved ? "Unsaved" : d.book.letters.isEmpty ? "Add mail" : "None out"
        let values = d.face == .ready && !queue.isEmpty
        let shape = RoundedRectangle(cornerRadius:min(15,h*0.21))
        let picture = stacked ? max(24,(h - 41)*1.11) : min(h*0.87,w*(side ? 0.38 : 0.36))
        let stamp = d.book.design(queue.first?.stamp)
        let urgent = values && late > 0
        ZStack {
            shape.fill(Color.desk)
            shape.strokeBorder(c.isPressed ? Color.coral : .paper.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.8 : 0.24),lineWidth:c.isPopupOpen || c.isPressed ? 2 : 1)
            if let flight = d.delivery {
                let size = min(h*0.73,w*0.41)
                let left = CGPoint(x:side ? w*0.42 : size*0.61+2,y:side ? h-size*0.46-2 : h*0.54)
                let right = CGPoint(x:side ? w*0.61 : w-size*0.42-2,y:side ? size*0.34+2 : h*0.42)
                MailFlight(flight:flight,start:left,end:right,width:size,lift:side ? 0 : h*0.07).id(flight.id)
            } else if tiny {
                VStack(spacing:h < 28 ? 0 : 1) {
                    HStack(spacing:1) {
                        Envelope(stamp:stamp).frame(width:urgent ? w*0.34 : min(19,w*0.43))
                        if values {
                            Text(urgent ? "\(out) out" : "\(out)")
                                .font(.system(size:h < 28 ? 11 : 13,weight:.heavy))
                                .fontWidth(.compressed)
                        }
                    }.frame(height:h*0.46)
                    Text(urgent ? "\(late) late" : values ? "out" : d.face == .failed ? "Retry" : d.face == .loading ? "Loading" : d.face == .unsaved ? "Unsaved" : d.book.letters.isEmpty ? "Add mail" : "None out")
                        .font(.system(size:10,weight:.bold)).fontWidth(.condensed).frame(height:10)
                        .foregroundStyle(urgent ? Color.coral : .paper)
                }.padding(.horizontal,2).foregroundStyle(Color.paper).lineLimit(1).minimumScaleFactor(0.65)
            } else {
                let layout = stacked ? AnyLayout(VStackLayout(spacing:2)) : AnyLayout(HStackLayout(spacing:wide ? 10 : 4))
                layout {
                    MailStack(letters:values ? queue : [],stamp:stamp,urgent:urgent)
                        .frame(width:picture,height:picture*0.77)
                        .rotationEffect(.degrees(c.isHovered && !reduce ? 8 : 0))
                        .animation(reduce ? nil : .easeOut(duration:0.22),value:c.isHovered)
                        .overlay(alignment:.bottomTrailing) {
                            if values && out>3 {
                                Text("+\(out-3)").font(type(10)).foregroundStyle(Color.paper).padding(2).background(Color.ink,in:Capsule())
                            }
                        }
                    VStack(alignment:stacked || side ? .center : .leading,spacing:large ? 2 : h<40 ? -1 : 0) {
                        if wide || stacked {
                            Text("Submissions").font(serif(wide ? min(24,h*0.24) : 10.5))
                        }
                        if values {
                            if out >= 10 {
                                let fontSize: CGFloat = wide ? min(35,h*0.35) : stacked ? 16 : 13
                                let count = Text("\(out)").font(.system(size:fontSize,weight:.heavy))
                                let unit = Text(" out").font(.system(size:max(10,fontSize*0.63),weight:.bold))
                                let due = Text(urgent && (stacked || wide) ? "  \(late) late" : "")
                                    .font(.system(size:max(10,fontSize*0.65),weight:.bold)).foregroundColor(.coral)
                                Text("\(count)\(unit)\(due)").fontWidth(out >= 100 ? .compressed : .condensed)
                                    .minimumScaleFactor(0.48)
                            } else {
                                HStack(alignment:.firstTextBaseline,spacing:large ? 6 : 2) {
                                    Text("\(out)").font(serif(wide ? h*0.39 : stacked ? 17 : max(13,min(w*0.23,h*0.42))))
                                    Text("out").font(.system(size:wide ? h*0.23 : 10,weight:.bold))
                                    if (wide || stacked) && urgent { lateTag(late,large ? 16 : wide ? 12 : 10) }
                                }
                            }
                            if !wide && !stacked && urgent {
                                if h < 40 {
                                    Text("\(late) late").font(.system(size:10,weight:.bold)).foregroundStyle(Color.coral)
                                } else { lateTag(late,10) }
                            }
                            if large { Text(urgent ? "Ready to query" : "On time").font(type(12)) }
                        } else {
                            Text(label).font(.system(size:wide ? 15 : stacked ? 13 : 11,weight:.bold))
                        }
                    }.lineLimit(1).minimumScaleFactor(0.68)
                }.foregroundStyle(Color.paper).padding(.horizontal,side ? 3 : 6)
            }
        }
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.95 : 1)
        .tileValue(values ? "\(out) out, \(late) overdue" : label)
        .task { if !c.isPreview { await model.load() } }
    }
    func lateTag(_ late: Int,_ size: CGFloat) -> some View {
        Text("\(late) late").font(.system(size:size,weight:.heavy))
            .foregroundStyle(Color.ink).padding(.horizontal,3).padding(.vertical,1)
            .background(Color.coral,in:RoundedRectangle(cornerRadius:3))
    }
}
