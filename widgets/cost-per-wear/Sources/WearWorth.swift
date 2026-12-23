import SwiftUI
import DockMagicKit
import Combine

struct WearWorth: DockWidget {
    let id="wear-worth", name="Wear Worth", symbol="hanger"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing:PopupSizing {
        let size=CGSize(width:540,height:496)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Add item","Calendar"]}
    func tile(_ c:TileContext)->some View {WorthTile(c:c)}
    func popup(_ c:PopupContext)->some View {Rail(c:c)}
}
func sampleBook(_ state:PreviewState?, _ edit:Bool=false)->Book {
    if state == .empty || state == .failed || state == .loading {return Book()}
    let old=Day(Date(timeIntervalSince1970:1650000000))
    return Book(items:[
        Piece(name:"Wool coat",kind:0,bought:old,price:24000,repair:2000,resale:8000,goal:100,uses:75,last:Day()),
        Piece(name:"Running shoes",kind:1,bought:old,price:9000,repair:0,resale:0,goal:100,uses:120,last:Day()),
        Piece(name:"Striped knit",kind:2,bought:old,price:4800,repair:0,resale:0,goal:100,uses:12,last:old)
    ],draft:edit ? Draft():nil)
}
struct Falling:View {
    let value:String
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Text(value).monospacedDigit().lineLimit(1)
            .contentTransition(reduce ? .identity:.numericText(countsDown:true))
            .animation(reduce ? nil:.easeOut(duration:0.42),value:value)
    }
}
struct WorthTile:View {
    let c:TileContext
    @ObservedObject var store=Closet.shared
    var body:some View {
        let p=(c.isPreview ? sampleBook(c.previewState):store.book).items.first
        let failed=c.isPreview ? c.previewState == .failed:store.failed || store.warning
        let loading=c.isPreview ? c.previewState == .loading:store.loading
        let title=failed ? "Retry":loading ? "Wait":p?.value ?? "Add"
        let h=c.size.height,w=c.size.width
        let side=w<h*1.8
        let full=c.tier == .full
        let glyph=c.tier == .glyph
        let active=p != nil && !failed && !loading
        let fontSize:CGFloat=full ? min(32,h*0.315):glyph ? 11:14
        ZStack {
            Wood()
            if side {
                VStack(spacing:0){
                    HStack(spacing:1){
                        HangingPiece(kind:p?.kind ?? -1,pulse:c.isPreview ? nil:store.tilePulse)
                        if active && full {
                            VStack(spacing:1) {
                                tileName(p).foregroundStyle(ivory)
                                use.frame(width:36,height:20)
                            }.frame(width:w*0.56)
                        } else if active && !glyph {
                            use.frame(width:22,height:min(22,h*0.44))
                        }
                    }.frame(height:h*(glyph ? 0.44:full ? 0.49:0.54))
                    VStack(spacing:-1){
                        amount(title,fontSize,active && p?.uses != 0)
                        if full {Text(active ? "per use":"Wear Worth").font(.system(size:10,weight:.medium).width(.condensed))}
                    }.frame(maxWidth:.infinity,maxHeight:.infinity).background(ivory.gradient)
                }
            } else {
                HStack(spacing:3){
                    HangingPiece(kind:p?.kind ?? -1,pulse:c.isPreview ? nil:store.tilePulse).frame(width:h*0.80)
                    VStack(spacing:0){
                        if full {Text(active ? p?.name ?? "":"Wear Worth").font(.system(size:11,weight:.semibold))}
                        amount(title,fontSize,active && p?.uses != 0)
                        if active && !full && !glyph {tileName(p)} else if !glyph {Text(active ? "per use":failed ? "Open":loading ? "Loading":"item").font(.system(size:10,weight:.medium).width(.condensed))}
                    }.frame(maxWidth:.infinity,maxHeight:.infinity).background {if h>70 {Tag()} else {Rectangle().fill(ivory.gradient)}}
                    if active && !glyph {use.frame(width:full ? 35:21,height:full ? 32:23)}
                }.padding(2)
            }
        }.foregroundStyle(ink).lineLimit(1)
        .frame(width:w,height:h).clipShape(RoundedRectangle(cornerRadius:7))
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(c.isPopupOpen ? gold:c.isHovered ? ivory:.clear,lineWidth:2))
        .opacity(c.isPressed ? 0.64:1)
        .tileValue((p?.name ?? "Wear Worth")+" "+title+(active ? " per use":""))
    }
    func tileName(_ piece: Piece?) -> some View {
        let words = (piece?.name ?? "").split(whereSeparator: { $0.isWhitespace })
        return ViewThatFits(in: .horizontal) {
            Text(words.joined(separator: " ")).fixedSize()
            Text(String(words.last ?? "Item")).truncationMode(.tail)
        }.font(.system(size:10,weight:.semibold).width(.condensed))
    }
    func amount(_ title:String,_ size:CGFloat,_ number:Bool)->some View {
        ViewThatFits(in:.horizontal){
            Falling(value:title).font(.system(size:number ? size:min(size,14),weight:.bold,design:.serif)).fixedSize()
            Falling(value:title).font(.system(size:10,weight:.bold).width(.condensed)).fixedSize()
            Text(short(title)).font(.system(size:11,weight:.bold).width(.condensed)).fixedSize()
            Text(number ? (title.hasPrefix("−") ? "Gain":"High"):"New").font(.system(size:10,weight:.bold).width(.condensed))
        }
    }
    func short(_ title:String)->String {
        guard let value=Double(title.replacingOccurrences(of:"−",with:"-")) else{return title=="Unworn" ? "New":title}
        for (scale,suffix) in [(1e12,"T"),(1e9,"B"),(1e6,"M"),(1e3,"K"),(1.0,"")] where abs(value)>=scale {
            return String(Int((value/scale).rounded()))+suffix
        }
        return title
    }
    var use:some View {
        Text(c.tier == .full ? "Use":"+").font(.system(size:c.tier == .full ? 12:15,weight:.bold)).frame(maxWidth:.infinity,maxHeight:.infinity).background(gold,in:RoundedRectangle(cornerRadius:6)).tileAction("wear",label:"Log one use")
    }
}
