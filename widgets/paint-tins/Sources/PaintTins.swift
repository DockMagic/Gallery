import SwiftUI
import DockMagicKit

struct PaintTins: DockWidget {
    let id = "paint-tins"
    let name = "Paint Tins"
    let symbol = "paintroller.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 660,height: 654)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Painting", "Small room", "New room"] }
    func tile(_ c: TileContext) -> some View { PaintTile(c:c) }
    func popup(_ c: PopupContext) -> some View { PaintPopup(c:c) }
}

enum CompactHeading {
    static func showsPicture(height: CGFloat) -> Bool { height >= 30 }

    // Measure the entire heading as drawn. Never clip the name to add a count.
    static func text(name: String, count: String?, width: CGFloat, measure: (String) -> CGFloat) -> String {
        if let count {
            let full = name + " · " + count
            if measure(full) * 0.78 <= width { return full }
        }
        if measure(name) * 0.76 <= width || name.count <= 6 { return name }
        var keep = min(24, name.count - 1)
        while keep >= 2 {
            let short = String(name.prefix((keep+1)/2)) + "…" + String(name.suffix(keep/2))
            if measure(short) * 0.76 <= width || keep == 2 { return short }
            keep -= 1
        }
        return name
    }
}

struct PaintTile: View {
    let c: TileContext
    @ObservedObject private var store = PaintStore.shared
    var data: Display { c.isPreview ? .preview(c.previewState,c.previewExample) : store.value }
    var body: some View {
        let d = data
        let w = c.size.width
        let h = c.size.height
        let wide = w > 1.6*h
        let q = d.quote
        let title = d.savingIssue == nil ? d.room.map { d.book.label($0) } ?? "Paint Tins" : "Unsaved"
        let status = d.status(tiny:w < 48)
        let line = q.map { $0.mix.map(\.title).joined(separator:" + ") } ?? status
        let pic = RoomScene(display:d,previewStroke:c.previewExample == "Painting")
        let border = c.isPressed ? Color.linen : c.isPopupOpen ? .mint : c.isHovered ? .white.opacity(0.65) : .white.opacity(0.15)
        let shape = RoundedRectangle(cornerRadius:min(16,h*0.2),style:.continuous)
        ZStack {
            shape.fill(LinearGradient(colors:[c.isPressed ? Color(0x466B6C) : c.isHovered ? Color(0x31565D) : Color(0x203E47),.well],startPoint:.topLeading,endPoint:.bottomTrailing))
            shape.strokeBorder(border,lineWidth:c.isPopupOpen ? 2 : 1)
            if wide {
                let compact = h < 43 && q != nil
                HStack(spacing:compact ? 1 : 2) {
                    pic.frame(width:compact ? h*0.72 : min(w*0.39,h*1.1),height:h-4)
                    VStack(alignment:.leading,spacing:h>64 ? 2 : 0) {
                        if h < 43, let q {
                            heading(title, count:q.countLabel, leading:true)
                        } else {
                            label(title,min(16,max(10,h*0.19)),.mist)
                        }
                        amount(q,status,size:q == nil ? min(15,max(10,h*0.24)) : min(36,max(12,h*0.36)))
                        if h >= 43, let q {
                            if d.savingIssue != nil { label(q.countLabel,11,.linen) }
                            else {
                                ViewThatFits(in:.horizontal) {
                                    Text(line).font(.system(size:min(14,max(10,h*0.18)),weight:.medium)).fixedSize()
                                    label(q.countLabel,11,.linen)
                                }.foregroundStyle(Color.linen)
                            }
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.leading,compact ? 2 : 3).padding(.trailing,compact ? 4 : 5)
            } else if h >= 56 {
                VStack(spacing:0) {
                    label(title,max(10,h*0.145),.mist)
                    HStack(spacing:2) {
                        pic.frame(maxWidth:.infinity,maxHeight:.infinity)
                        if let q {
                            VStack(spacing:-1) {
                                fitted(String(q.count),size:11,colour:.linen)
                                label(q.count == 1 ? "tin" : "tins",10,.linen)
                            }.frame(width:w*0.34)
                        }
                    }
                    amount(q,status,size:q == nil ? max(10,h*0.16) : max(17,h*0.23))
                }.padding(.horizontal,4).padding(.vertical,3)
            } else {
                let extraRow = h >= 46 && q != nil
                let rowHeight = extraRow ? h*0.34 : h*0.46
                VStack(spacing:0) {
                    HStack(spacing:0) {
                        if CompactHeading.showsPicture(height:h) {
                            pic.frame(width:rowHeight*1.06,height:rowHeight)
                        }
                        let name = d.room == nil ? "Paint" : title
                        heading(name, count:h < 30 || extraRow ? nil : q?.countLabel, leading:false)
                    }.frame(height:rowHeight)
                    amount(q,status,size:q == nil ? 10 : max(11,h*(extraRow ? 0.30 : 0.34)))
                    if extraRow, let q {
                        fitted(q.countLabel,size:10,colour:.linen)
                    }
                }.padding(.horizontal,h < 30 ? 3 : 4)
            }
        }
        .frame(width:w,height:h)
        .tileValue(title + ", " + (q?.litres ?? d.status()) + (q == nil ? "" : ", " + line))
        .task { if !c.isPreview { await store.load() } }
    }

    @ViewBuilder private func amount(_ q: Quote?, _ status: String, size: CGFloat) -> some View {
        if let q {
            fitted(q.litres,size:size,colour:.mint)
        } else {
            fitted(status,size:size,colour:.linen)
        }
    }

    private func heading(_ name: String, count: String?, leading: Bool) -> some View {
        Canvas { context,bounds in
            let limit = CGSize(width:10000,height:200)
            func resolve(_ value: String) -> GraphicsContext.ResolvedText {
                context.resolve(Text(value).font(.system(size:10,weight:.semibold,design:.rounded)).foregroundColor(.mist))
            }
            let title = CompactHeading.text(name:name,count:count,width:bounds.width) {
                resolve($0).measure(in:limit).width
            }
            let text = resolve(title)
            let scale = max(0.01,min(1,bounds.width/max(1,text.measure(in:limit).width)))
            context.scaleBy(x:scale,y:1)
            context.draw(text,at:CGPoint(x:leading ? 0 : bounds.width/(scale*2),y:bounds.height/2),anchor:leading ? .leading : .center)
        }.frame(height:11.5)
    }

    // Preserve every digit at the narrowest side width. Condense horizontally
    // only after reducing the font to the readable floor.
    private func fitted(_ value: String, size: CGFloat, colour: Color) -> some View {
        Canvas { context,bounds in
            func resolve(_ text: String, _ points: CGFloat) -> GraphicsContext.ResolvedText {
                context.resolve(Text(text).font(.system(size:points,weight:.bold,design:.rounded)).monospacedDigit().foregroundColor(colour))
            }
            let limit = CGSize(width:10000,height:200)
            var text = resolve(value,size)
            var width = text.measure(in:limit).width
            if width > bounds.width && size > 10 {
                text = resolve(value,max(10,size*bounds.width/width))
                width = text.measure(in:limit).width
            }
            let scale = max(0.01,min(1,bounds.width/max(1,width)))
            let leading = c.size.width > c.size.height*1.6
            context.scaleBy(x:scale,y:1)
            context.draw(text,at:CGPoint(x:leading ? 0 : bounds.width/(scale*2),y:bounds.height/2),anchor:leading ? .leading : .center)
        }.frame(height:size*1.15).accessibilityLabel(value)
    }

    private func label(_ text: String, _ size: CGFloat, _ colour: Color, _ important: Bool = false) -> some View {
        Text(text).font(.system(size:size,weight:important ? .bold : .semibold,design:.rounded))
            .monospacedDigit().foregroundStyle(colour).lineLimit(1)
            .minimumScaleFactor(important ? min(1,10/size) : 1)
            .truncationMode(.middle)
    }
}
