import SwiftUI
import CoreText
extension Passage {
    static let long = Passage(quote:"“When the last train had gone, the station grew quiet enough for us to hear the river beyond the orchard. We sat on the wooden bench with our books unopened watching the lamps come on in the windows across the valley. One by one the swallows vanished under the eaves. I remember thinking that if we missed every train from then until morning, we would still have arrived somewhere worth staying for.”",book:"River Journal",thought:"An unexpected stop along the way.")
}

struct Typeset {
    let size: CGFloat
    let cap: CTLine
    let mark: CTLine
    let capX: CGFloat
    let inset: CGFloat
    let pitch: CGFloat
    let baseline: CGFloat
    var lines = [CTLine]()
    var tail = ""
    var height:CGFloat { CGFloat(max(2,lines.count))*pitch }
    static func line(_ text:String,_ font:NSFont,_ color:Color) -> CTLine {
        CTLineCreateWithAttributedString(NSAttributedString(string:text,attributes:[.font:font,.foregroundColor:NSColor(color)]))
    }
    init(_ text:String,_ pt:CGFloat) {
        size = pt
        let font = NSFont(name:"Georgia",size:pt) ?? .systemFont(ofSize:pt)
        pitch = pt == 14 ? 16 : ceil(pt*1.18)
        baseline = font.capHeight+pt*0.13
        let hanging = text.first.map { "“‘\"'«".contains($0) } == true && text.count > 1
        let rest = text.dropFirst(hanging ? 1 : 0)
        mark = Self.line(hanging ? String(text.prefix(1)) : "",font,wine)
        let bold = NSFont(name:"Georgia-Bold",size:pt) ?? .boldSystemFont(ofSize:pt)
        let capFont = NSFontManager.shared.convert(bold,toSize:pt*(pitch+font.capHeight)/bold.capHeight)
        cap = Self.line(String(rest.prefix(1)),capFont,wine)
        let bounds = CTLineGetBoundsWithOptions(cap,.useGlyphPathBounds)
        let hang:CGFloat = hanging ? ceil(CTLineGetTypographicBounds(mark,nil,nil,nil)) : 0
        capX = hang-bounds.minX
        inset = min(125,hang+bounds.width+5)
        let body = String(rest.dropFirst())
        let sample = String(body.prefix(2500))
        let attr = NSAttributedString(string:sample,attributes:[.font:font,.foregroundColor:NSColor(ink)])
        let setter = CTTypesetterCreateWithAttributedString(attr)
        var start = 0
        while start < attr.length && lines.count < 60 {
            let n = CTTypesetterSuggestLineBreak(setter,start,lines.count < 2 ? 258-inset : 258)
            guard n > 0 else { break }
            lines.append(CTTypesetterCreateLine(setter,CFRange(location:start,length:n)))
            start += n
        }
        if start < body.utf16.count { tail = String(body[String.Index(utf16Offset:start,in:body)...]) }
    }
    static func fit(_ text:String,_ source:String) -> Typeset {
        let font = NSFont(name:"Georgia-Italic",size:16) ?? .systemFont(ofSize:16)
        let credit = source.isEmpty ? 0 : 12 + ("— " + source.prefix(500) as NSString).boundingRect(with:.init(width:260,height:500),options:.usesLineFragmentOrigin,attributes:[.font:font]).height
        if text.prefix(600).count < 600 {
            for pt in stride(from:23,through:15,by:-1) {
                let result = Typeset(text,CGFloat(pt))
                if result.height+credit <= 220 && result.tail.isEmpty { return result }
            }
        }
        return Typeset(text,14)
    }
}
struct Initial:View {
    let text:String
    let source:String
    var body: some View {
        let layout = Typeset.fit(text,source)
        VStack(alignment:.leading,spacing:0) {
            Canvas { graphics,size in
                graphics.withCGContext { g in
                    g.textMatrix = .identity
                    g.scaleBy(x:1,y:-1)
                    func draw(_ line:CTLine,_ x:CGFloat,_ row:Int) {
                        g.textPosition = CGPoint(x:x,y:-layout.baseline-CGFloat(row)*layout.pitch)
                        CTLineDraw(line,g)
                    }
                    draw(layout.mark,0,0)
                    draw(layout.cap,layout.capX,1)
                    for (i,line) in layout.lines.enumerated() { draw(line,i < 2 ? layout.inset : 0,i) }
                }
            }.frame(width:260,height:layout.height)
            if !layout.tail.isEmpty { Text(layout.tail).font(.custom("Georgia",size:layout.size)).fixedSize(horizontal:false,vertical:true) }
        }.accessibilityElement(children:.ignore).accessibilityLabel(text)
    }
}
