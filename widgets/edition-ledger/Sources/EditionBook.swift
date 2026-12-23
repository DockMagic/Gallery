import DockMagicKit
import SwiftUI

struct EditionBook: DockWidget {
    let id = "edition-book"
    let name = "Edition Book"
    let symbol = "book.closed"
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:614,height:574)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.failed,.loading] }
    var previewExamples: [String] { ["Proofs","Large run","All editions","Sold out","Consignments","Pencilling"] }
    func tile(_ c: TileContext) -> some View { EditionBookTile(c:c) }
    func popup(_ c: PopupContext) -> some View { EditionBookPopup(c:c) }
}

extension Ledger {
    static func example(_ example: String) -> Self {
        let day = Day(year:2026,month:5,day:16)
        var e = Edition(title:"Low Tide",technique:"Woodcut",paper:"Cotton rag",size:30,proofs:3,currency:"USD")
        for n in 1...11 {
            let gallery = n == 3 || n == 6
            let place: Place = gallery ? .gallery : (n == 5 ? .gifted : n == 9 ? .spoiled : .sold)
            e.entries.append(Entry(slot:Slot(number:n),place:place,who:gallery ? "Harbour Gallery" : "",cents:gallery || place == .sold ? 18500 : nil,date:day))
        }
        e.entries.insert(Entry(slot:Slot(number:1,proof:true),place:.gallery,who:"Studio West",cents:21000,date:day),at:2)
        e.entries.insert(e.entries.remove(at:7),at:0)
        if example == "Proofs" {
            e.entries.insert(Entry(slot:Slot(number:2,proof:true),place:.sold,who:"",cents:20500,date:day),at:0)
            e.size = 11
        }
        if example == "Sold out" {
            e.entries = [2,1].map { Entry(slot:Slot(number:$0),place:.sold,who:"",cents:18500,date:day) }
            e.size = 2
            e.proofs = 0
        }
        if example == "Large run" {
            e.title = "Evening over the North Shore"
            e.size = 999_999_999
            e.proofs = 12345
            e.entries.insert(Entry(slot:Slot(number:123456789),place:.sold,who:"",cents:99999999999999,date:day),at:0)
        }
        var l = Ledger(editions:[e],chosen:e.id)
        if example == "All editions" {
            l.editions.append(Edition(title:"Dawn",technique:"Etching",paper:"Wove",size:45,proofs:1,currency:"USD"))
        }
        if example == "New edition" { l.draft = Draft() }
        if ["Record move","Calendar"].contains(example) { l.draft = .movement(e,Slot(number:3)) }
        return l
    }
}

struct ProofArt: View {
    let edition: Edition?
    var event = 0
    var strip: CGFloat
    var midway = false
    var markWidth: CGFloat?
    var body: some View {
        let name = edition?.title ?? ""
        let seed = name.utf8.reduce(12) { ($0 &* 31) &+ Int($1) }
        let label = edition?.inscription(compact:strip < 25 || markWidth != nil) ?? ""
        let ratio = CGFloat(edition?.left() ?? 1)/CGFloat(max(1,edition?.size ?? 1))
        Woodcut(fraction:ratio,seed:seed)
            .padding(.bottom,edition == nil ? 0 : strip)
            .overlay(alignment:.bottomLeading) {
                if strip > 0, let edition {
                    Group {
                        if midway {
                            Graphite(label:label,strip:strip,progress:0.6)
                        } else {
                            Inscription(label:label,strip:strip,event:event).id(event)
                        }
                    }
                    .opacity(edition.entries.isEmpty ? 0.56 : 1)
                    .frame(width:markWidth)
                }
            }
            .frame(maxWidth:.infinity,alignment:.leading)
    }
}

struct EditionBookTile: View {
    let c: TileContext
    @ObservedObject var model = Studio.shared
    static func display(_ number: Int, width: CGFloat, side: Bool) -> String {
        let digits = String(number)
        let capacity = side ? (width < 43 ? 2 : width < 68 ? 4 : 6) : (width < 130 ? 4 : 9)
        if digits.count <= capacity || number < 1000 { return digits }
        let divisor = number >= 1_000_000 ? 1_000_000 : 1000
        let tenths = (number % divisor)/(divisor/10)
        let part = number/divisor
        let decimal = part < 10 && tenths != 0 && width >= 48 ? ".\(tenths)" : ""
        return String(part) + decimal + (divisor == 1000 ? "K" : "M")
    }
    var body: some View {
        let state = c.isPreview ? (c.previewState == .loading ? Studio.Phase.loading : c.previewState == .failed ? .failed : .ready) : model.phase
        let e = c.isPreview ? (c.previewState == .empty ? nil : Ledger.example(c.previewExample ?? "").selected) : model.book.selected
        let current = state == .ready ? e : nil
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let tiny = h < 37
        let stack = side && h >= 49
        let event = c.isPreview ? 0 : model.event
        let message = state == .loading ? "Reading" : state == .failed ? "Read error" : "Add print"
        let pad: CGFloat = tiny ? 3 : h < 50 ? 4 : 6
        let caption = current?.title ?? "Edition Book"
        let remaining = current?.left() ?? 0
        let count = Self.display(remaining, width:w, side:side)
        let wide = !side && h >= 50
        let longCount = wide && count.count > 6
        let pictureWidth = side ? w*0.39 : w*(longCount ? 0.34 : wide ? 0.43 : 0.39)
        let mark = current?.inscription(compact:true) ?? ""
        let extended = wide && mark.count > 7
        ZStack {
            CottonSheet(warm:c.isHovered || c.isPressed)
            if side && h < 49 {
                let mini = w < 43
                let artWidth = mini ? 10 : w*0.31
                let titleWidth = w-artWidth-4
                let short = SideTitle.fit(current == nil ? "Book" : caption,width:titleWidth,size:9,small:true)
                let value = current == nil ? (state == .failed ? "Error" : state == .loading ? "Loading" : "Empty") : count+" left"
                VStack(spacing:0) {
                    HStack(spacing:1) {
                        ProofArt(edition:current,strip:0).frame(width:artWidth)
                        Text(short).font(.custom("Georgia-Bold",size:10))
                            .minimumScaleFactor(0.88).frame(width:titleWidth)
                    }.frame(height:mini ? 10 : h*0.45)
                    Text(value).font(.system(size:mini ? 11 : 13,weight:.bold,design:.serif))
                        .foregroundStyle(cinnabar).minimumScaleFactor(0.57)
                        .frame(height:mini ? 10 : h*0.39)
                }.padding(.horizontal,1.5)
            } else if stack {
                VStack(spacing:1) {
                    if h >= 59 && mark.count > 6 {
                        ProofArt(edition:current,strip:12)
                    } else {
                        HStack(spacing:2) {
                            ProofArt(edition:current,strip:0)
                            if h >= 59, let current {
                                Graphite(label:mark,strip:13,progress:1)
                                    .opacity(current.entries.isEmpty ? 0.56 : 1)
                                    .frame(width:w*0.4,height:13)
                            }
                        }
                    }
                    let titleSize = max(10,h*0.15)
                    Text(SideTitle.fit(caption,width:w-11,size:titleSize,small:false))
                        .font(.custom("Georgia-Bold",size:titleSize))
                        .minimumScaleFactor(0.92)
                    Text(current == nil ? message : count+" left")
                        .font(.system(size:current == nil ? 11 : max(17,h*0.259),weight:.bold,design:.serif))
                        .foregroundStyle(cinnabar).minimumScaleFactor(0.62)
                }.padding(.horizontal,5).padding(.vertical,4)
            } else {
                HStack(spacing:tiny ? 2 : 4) {
                    ProofArt(edition:current,event:event,strip:wide ? h*0.25 : 0,midway:c.previewExample == "Pencilling",
                             markWidth:extended ? w*0.53 : nil)
                        .frame(width:pictureWidth-pad,alignment:.leading)
                    VStack(alignment:.leading,spacing:0) {
                        if current != nil || !tiny {
                            ViewThatFits(in:.horizontal) {
                                Text(caption).fixedSize()
                                Text(caption).font(.system(size:max(9.5,h*0.2),weight:.semibold,design:.serif)).fixedSize()
                                Text(SideTitle.fit(caption,width:w-pictureWidth-pad-7,size:max(10,h*0.225),small:false))
                                    .font(.custom("Georgia-Bold",size:max(10,h*0.225)))
                            }
                                .font(.system(size:max(10,h*0.225),weight:.semibold,design:.serif))
                                .minimumScaleFactor(0.88)
                        }
                        if current != nil {
                            Text(longCount ? count : count + " left")
                                .font(.system(size:max(12,h*(side ? 0.34 : 0.41)),weight:.bold,design:.serif))
                                .fontWidth(count.count > 5 ? .condensed : .standard)
                                .minimumScaleFactor(0.45).foregroundStyle(cinnabar)
                            if wide {
                                Text(longCount ? (extended ? "LEFT" : "PRINTS LEFT") : extended || w < 230 ? "PRINTS" : "NUMBERED PRINTS").tracking(0.45)
                                   .font(.system(size:max(10,h*0.135),weight:.semibold))
                                   .minimumScaleFactor(0.9)
                                   .frame(maxWidth:.infinity,alignment:extended ? .trailing : .leading)
                            }
                        } else {
                            Text(message).font(.system(size:max(10,h*0.22),weight:.bold))
                                .foregroundStyle(cinnabar).minimumScaleFactor(0.76)
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,pad+1).padding(.vertical,pad)
            }
            if !wide && event != 0 && !mark.isEmpty {
                ShortMark(text:mark,height:h).id(event)
            }
            if c.isHovered || c.isPopupOpen || c.isPressed {
                Rectangle().strokeBorder(c.isPressed ? midnightInk : c.isPopupOpen ? cinnabar : Color.orange,lineWidth:tiny ? 1 : c.isPopupOpen ? 2.5 : 1.5)
                    .padding(tiny ? 0 : 1.5)
            }
        }.frame(width:w,height:h).foregroundStyle(midnightInk).lineLimit(1)
            .scaleEffect(c.isPressed ? 0.94 : 1)
            .tileValue(current == nil ? message : caption + ", " + String(remaining) + " numbered prints left")
            .task { if !c.isPreview { await model.load() } }
    }
}

struct ShortMark: View {
    let text: String
    let height: CGFloat
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var progress: CGFloat = 0
    var body: some View {
        if progress < 1.1 && !reduce {
            ZStack {
                CottonSheet()
                Graphite(label:text,strip:height*0.64,progress:min(1,progress)).padding(3)
            }.task {
                await Task.yield()
                withAnimation(.linear(duration:0.8),completionCriteria:.logicallyComplete) {
                    progress = 1
                } completion: { progress = 2 }
            }
        }
    }
}
