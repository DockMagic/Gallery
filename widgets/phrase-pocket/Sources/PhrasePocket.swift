import DockMagicKit
import SwiftUI
import AppKit

struct PhrasePocket: DockWidget {
    let id = "phrase-pocket"
    let name = "Phrase Pocket"
    let symbol = "book.closed.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["New phrase","Show large","No voice","Pinned tab","Page turn"] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:548,height:464)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { PocketTile(c:c) }
    func popup(_ c:PopupContext) -> some View { PocketPopup(c:c) }
}

let ink = Color(red:0.16,green:0.16,blue:0.13)
let cloth = Color(red:0.035,green:0.32,blue:0.32)
let rust = Color(red:0.63,green:0.21,blue:0.13)
let paper = Color(red:1,green:0.96,blue:0.83)
let gold = Color(red:0.87,green:0.66,blue:0.31)
let dyes = [Color(red:0.94,green:0.49,blue:0.35),gold,Color(red:0.46,green:0.75,blue:0.66),Color(red:0.58,green:0.72,blue:0.84)]
func dye(_ index:Int)->Color {
    if dyes.indices.contains(index) { return dyes[index] }
    return Color(hue:(Double(index)*0.618+0.25).truncatingRemainder(dividingBy:1),saturation:0.4,brightness:0.94)
}
func serif(_ size:CGFloat)->Font { .system(size:size,weight:.bold,design:.serif) }

struct BindingCover:View {
    var big = false
    var body:some View {
        let r:CGFloat = big ? 16 : 5
        let cover = RoundedRectangle(cornerRadius:r)
        cover.fill(LinearGradient(colors:[cloth,cloth.opacity(0.9),Color(red:0.025,green:0.2,blue:0.22)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .background(ink,in:cover)
            .overlay {
                Canvas { ctx,size in
                    for i in stride(from:0.0,to:size.width,by:2) {
                        ctx.fill(Path(CGRect(x:i,y:0,width:0.7,height:size.height)),with:.color(.white.opacity(0.12)))
                    }
                    for i in stride(from:0.0,to:size.height,by:2.5) {
                        ctx.fill(Path(CGRect(x:0,y:i,width:size.width,height:0.8)),with:.color(.black.opacity(0.19)))
                    }
                    for i in 0..<Int(size.height * 1.8) {
                        let x = CGFloat(i*137%997)/997 * size.width
                        let y = CGFloat(i*73%991)/991 * size.height
                        ctx.fill(Path(CGRect(x:x,y:y,width:3,height:1)),with:.color(paper.opacity(0.22)))
                    }
                }.clipShape(cover)
            }
            .overlay(cover.inset(by:big ? 5 : 1.5).stroke(gold.opacity(0.85),style:StrokeStyle(lineWidth:big ? 1:0.6,dash:big ? [4,3]:[2,1.5])))
    }
}

struct Leaves:View {
    var big = false
    var body:some View {
        let d:CGFloat = big ? 2 : 0.75
        let shape = RoundedRectangle(cornerRadius:big ? 8:3)
        ZStack {
            ForEach(1...3,id:\.self) { i in
                shape.fill(paper).overlay(shape.strokeBorder(gold.opacity(0.85),lineWidth:d*0.6))
                    .padding(.trailing,CGFloat(i-1)*d).padding(.bottom,CGFloat(i-1)*d)
            }
            shape.fill(LinearGradient(stops:[.init(color:gold.opacity(0.58),location:0),.init(color:paper,location:0.062),.init(color:.white.opacity(0.55),location:0.5),.init(color:gold.opacity(0.19),location:1)],startPoint:.leading,endPoint:.trailing))
                .padding([.bottom,.trailing],3*d)
        }
    }
}

func face(_ preview:Bool,_ state:PreviewState?,_ live:Stage)->Stage {
    if !preview { return live }
    if state == .failed { return .failed }
    if state == .loading { return .loading }
    return .ready
}

func snippet(_ value:String,width:CGFloat,size:CGFloat)->String {
    lines(value,width:width,minimum:size,stack:false)
}

func lines(_ value:String,width:CGFloat,minimum:CGFloat,stack:Bool)->String {
    let font = NSFont.boldSystemFont(ofSize:minimum)
    func fits(_ part:String) -> Bool {
        (part as NSString).size(withAttributes:[.font:font]).width <= width
    }
    var text = value.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ")
    var result = [String]()
    for line in 0..<(stack ? 2:1) {
        if text.count <= 160 && fits(text) { result.append(text); break }
        let suffix = stack && line == 0 ? "" : "…"
        var part = ""
        for ch in text.prefix(160) {
            guard fits(part + String(ch) + suffix) else { break }
            part.append(ch)
        }
        if part.isEmpty { part = String(text.prefix(1)) }
        if text.dropFirst(part.count).first != " ", let split = part.lastIndex(of:" ") {
            part = String(part[..<split])
        }
        result.append(part + suffix)
        text = String(text.dropFirst(part.count)).clean
    }
    return result.joined(separator:"\n")
}

struct PocketTile:View {
    let c:TileContext
    @ObservedObject var lib = Library.shared
    var body:some View {
        let stage = face(c.isPreview,c.previewState,lib.stage)
        let preview = c.previewExample == "Pinned tab" ? Book.cyclingExample : c.previewExample == "No voice" ? Book.longExample : Book.example
        let book = c.isPreview ? (c.previewState == .empty ? Book() : preview) : lib.book
        let p = stage == .ready ? book.featured : nil
        let selected = p.map { book.tabIndex($0.situation) } ?? 0
        let tabCount = max(3,book.tabs.count)
        let full = c.tier == .full
        let wide = c.edge == .bottom
        let w = c.size.width
        let h = c.size.height
        let spine:CGFloat = full ? (wide ? 14:8) : 4
        let right:CGFloat = full ? 9 : 4
        let next = full && book.cycle.count > 1
        let extra:CGFloat = next ? 20:0
        let room = w-spine-right-4-extra-(full ? 4:0)
        let tiny = !wide && c.tier == .glyph
        let label = stage == .failed ? (tiny ? "Fix" : "Retry") : stage != .ready ? (tiny ? "Wait" : "Opening") : p?.text ?? (wide || full ? "Add phrase" : "Add")
        let size:CGFloat = full && p != nil ? min(26,h*0.32) : c.tier == .compact ? 13 : full ? 13 : 11
        ZStack {
            BindingCover().padding(.trailing,right*0.4)
            if full {
                VStack(spacing:2) {
                    Capsule().fill(gold).frame(height:1)
                    Capsule().fill(gold).frame(height:1)
                    Spacer()
                    Capsule().fill(gold).frame(height:1)
                    Capsule().fill(gold).frame(height:1)
                }.frame(width:spine-3).padding(.vertical,9).frame(maxWidth:.infinity,alignment:.leading).padding(.leading,1)
            }
            HStack(spacing:0) {
                Spacer()
                VStack(spacing:full ? 3:1) {
                    ForEach(0..<3,id:\.self) { i in
                        RoundedRectangle(cornerRadius:2).fill(dye((selected+i) % tabCount))
                            .frame(width:right+(i == 0 ? 5:3),height:h*0.21)
                    }
                }
            }
            Leaves().padding(.leading,spine).padding(.trailing,right).padding(.vertical,full ? 4 : 2)
            if full && wide {
                Path { path in
                    let x = spine + 7
                    let y = min(h*0.30,30)
                    path.move(to:CGPoint(x:x,y:2))
                    path.addLine(to:CGPoint(x:x+10,y:2))
                    path.addLine(to:CGPoint(x:x+10,y:y))
                    path.addLine(to:CGPoint(x:x+5,y:y-4))
                    path.addLine(to:CGPoint(x:x,y:y))
                    path.closeSubpath()
                }.fill(rust)
            }
            VStack(spacing:1) {
                if full {
                    Text(snippet(p?.situation ?? "Phrases",width:room-(wide ? 32:0),size:11)).font(.system(size:11,weight:.bold)).foregroundStyle(rust)
                        .lineLimit(1).minimumScaleFactor(0.92)
                }
                let minimum:CGFloat = full && p != nil ? max(11,min(18,(h-26)/2.5)) : 10
                let shown = lines(label,width:room * (tiny ? 1.24 : 1.08),minimum:minimum,stack:full)
                Text(shown)
                    .font(.system(size:shown.contains("\n") ? minimum:size,weight:.bold,design:.default).width(.condensed))
                    .lineLimit(full ? 2:1).multilineTextAlignment(.center).minimumScaleFactor(shown.contains("\n") ? 1:minimum/size)
                if full && wide,let p, h >= 79 {
                    Text(snippet(p.meaning,width:room,size:11)).font(.system(size:11,weight:.medium)).lineLimit(1)
                }
            }.foregroundStyle(ink).frame(width:max(1,room)).padding(.leading,spine).padding(.trailing,right+2+extra).padding(.bottom,2)
            if next {
                HStack {
                    Spacer()
                    Image(systemName:"chevron.right.circle.fill").font(.system(size:16,weight:.bold))
                        .foregroundStyle(cloth).frame(width:20,height:26)
                        .tileAction("next",label:"Next phrase")
                }.padding(.trailing,right-2)
            }
            Fan(turn:c.previewExample == "Page turn" ? PageTurn(height:0.22) : lib.turn,previewPeak:c.previewExample == "Page turn").padding(.leading,spine).padding(.trailing,right+2).padding(.vertical,4)
        }
        .padding(1)
        .brightness(c.isPressed ? -0.13 : c.isHovered ? 0.07 : 0)
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(c.isPopupOpen ? gold : .clear,lineWidth:1.5))
        .scaleEffect(c.isPressed ? 0.95:1)
        .tileValue([p?.situation,label].compactMap{$0}.joined(separator:", "))
        .task { if !c.isPreview { await lib.load() } }
    }
}
