import DockMagicKit
import SwiftUI

let wax = Color(red:1, green:0.83, blue:0.24)
let black = Color(white:0.075)
let paper = Color(red:0.96,green:0.93,blue:0.84)
let muted = Color(white:0.72)
let redInk = Color(red:0.98,green:0.34,blue:0.18)
func mono(_ size: CGFloat = 12) -> Font { .system(size:size,weight:.semibold,design:.monospaced) }

struct RollNotes: DockWidget {
    let id = "roll-notes"
    let name = "Roll Notes"
    let symbol = "film"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let s = CGSize(width:520,height:598)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Shelf","Finished"] }
    func tile(_ c: TileContext) -> some View { Counter(c:c) }
    func popup(_ c: PopupContext) -> some View { Desk(c:c) }
}

extension Book {
    static let sample: Book = {
        var b = Book()
        for (i,stock) in ["Color 200","Silver 100","Daylight 400"].enumerated() {
            b.setup = Setup(stock:stock,camera:i == 1 ? "Rangefinder" : "Studio SLR",iso:["200","100","400"][i],count:"36",shift:i == 2 ? "+1" : "0")
            b.load()
            b.rolls[0].loaded = Date(timeIntervalSince1970:1767000000 + Double(i)*86400*15)
            for j in 0..<(i == 2 ? 14 : 36) {
                b.rolls[0].draft = Shot(aperture:["2.8","4","8","5.6"][j%4], shutter:"1/250",lens:"50 mm",note:"Coastal path")
                b.rolls[0].log()
            }
            b.rolls[0].status = ["Scanned","At lab",nil][i]
        }
        return b
    }()
}
struct Can: View {
    var label: String
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            func band(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ colors:[Color]) {
                let rect = CGRect(x:w*x,y:h*y,width:w*width,height:h*height)
                g.fill(Path(roundedRect:rect,cornerRadius:min(w*0.045,rect.height/3)),with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:rect.minX,y:0),endPoint:CGPoint(x:rect.maxX,y:0)))
            }
            let metal = [Color.black,Color(white:0.32),black,.black,Color(white:0.22),.black]
            band(0.3,0,0.4,0.15,metal)
            band(0.04,0.1,0.92,0.86,metal)
            band(0,0.09,1,0.07,metal)
            band(0,0.93,1,0.07,metal)
            band(0.05,0.21,0.9,0.66,[.orange,wax,.yellow,wax,.orange,.brown])
            band(0.05,0.62,0.9,0.09,[.red,redInk,.red,.brown])
            for i in [0,2,3,5,8,9,11,13,14,16] {
                band(0.15+CGFloat(i)*0.04,0.735,0.024,0.11,[black,black])
            }
            if w >= 29 {
                g.draw(Text(label).font(.system(size:min(w*0.34,w*1.15/CGFloat(max(1,label.count))),weight:.black,design:.rounded)).foregroundColor(black),at:CGPoint(x:w/2,y:h*0.42))
            }
        }.aspectRatio(0.72,contentMode:.fit)
    }
}
struct Holes: View, Animatable {
    var position: CGFloat = 0
    var travelFraction: CGFloat { position - floor(position) }
    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }
    var body: some View {
        Canvas { g,s in
            let n = max(2,Int(s.width / (s.height*2.3)))
            let step = s.width/CGFloat(n)
            // One full strip width per exposure. Wrap at the edges without a reset redraw.
            let travel = travelFraction * s.width
            for i in 0..<(2*n) {
                g.fill(Path(roundedRect:CGRect(x:(CGFloat(i)+0.23)*step-travel,y:0,width:step*0.54,height:s.height),cornerRadius:s.height*0.23),with:.color(paper.opacity(0.77)))
            }
        }.clipped()
    }
}
struct Counter: View {
    @Environment(\.accessibilityReduceMotion) var reduced
    let c: TileContext
    @ObservedObject var journal = Journal.shared
    var body: some View {
        let r = c.isPreview ? (c.previewState == .empty ? nil : Book.sample.active) : journal.book.active
        let fail = c.isPreview ? c.previewState == .failed : journal.failed || journal.unsaved
        let wait = c.isPreview ? c.previewState == .loading : !journal.ready
        let h = c.size.height, w = c.size.width
        let full = c.tier == .full
        let side = c.edge != .bottom
        let word = fail ? (full ? "Check" : "Help") : wait ? (full ? "Reading" : "Wait") : r == nil ? "Load" : String(r?.frames.count ?? 0)
        let number = !fail && !wait && r != nil
        let count = r?.frames.count ?? 0
        let motion: Animation? = reduced || !c.dockVisible || c.isPreview ? nil : .easeInOut(duration:0.42)
        let can = Can(label:"ISO").frame(width:h*0.56,height:h*0.8)
        let value = Text(word).font(.system(size:number ? min(h*(full ? 0.43 : 0.56),w*(word.count > 2 ? 0.36 : 0.42)) : min(full ? 13 : 12,w*0.29),weight:.black,design:.rounded)).foregroundStyle(wax)
        HStack(spacing:0) {
            if !side && full { can }
            VStack(spacing:1) {
                Holes(position:CGFloat(count)).frame(height:h*0.075)
                Spacer(minLength:0)
                if full && side {
                    HStack(spacing:3) { Can(label:"").frame(width:h*0.19,height:h*0.27); Text(number ? "Frame" : "Film").font(mono(11)) }
                }
                value
                    .contentTransition(reduced ? .identity : .numericText(value:Double(count)))
                    .clipped()
                if full && !side { Text(number ? "of \(r?.setup.limit ?? 0)" : "Film").font(mono(11)) }
                Spacer(minLength:0)
                Holes(position:CGFloat(count)).frame(height:h*0.075)
            }.padding(.vertical,h*0.06)
            .animation(motion,value:count)
            .id(r?.id)
        }.padding(.horizontal,4).frame(width:w,height:h)
        .foregroundStyle(paper).background(c.isPopupOpen ? Color(white:0.24) : black,in:RoundedRectangle(cornerRadius:6))
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(c.isHovered || c.isPopupOpen ? wax : .clear))
        .brightness(c.isPressed ? -0.22 : c.isHovered ? 0.09 : 0)
        .tileValue(number ? "\(word) frames logged" : word)
    }
}
