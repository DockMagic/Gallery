import SwiftUI
import DockMagicKit

struct KeyCards:DockWidget {
    let id = "key-cards"
    let name = "Key Cards"
    let symbol = "keyboard"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var popupSizing:PopupSizing {
        let size = CGSize(width:486,height:466)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Practise","New card","Long shortcut"] }
    func tile(_ c:TileContext)->some View { Daily(c:c) }
    func popup(_ c:PopupContext)->some View { Board(c:c) }
}
let ink = Color(red:0.24,green:0.20,blue:0.25)
let cream = Color(red:1,green:0.966,blue:0.89)
let grape = Color(red:0.37,green:0.28,blue:0.55)
let sweets = [Color(red:0.78,green:0.73,blue:1),Color(red:0.66,green:0.89,blue:0.81),Color(red:1,green:0.75,blue:0.65),Color(red:1,green:0.88,blue:0.57),Color(red:0.99,green:0.72,blue:0.83)]
func rounded(_ size:CGFloat,_ weight:Font.Weight = .bold)->Font { .system(size:size,weight:weight,design:.rounded) }

struct Cap:View {
    let key:String
    var tone = 0
    var h:CGFloat = 36
    var down = false
    var body:some View {
        let depth = h*0.19
        let shape = RoundedRectangle(cornerRadius:h*0.22)
        let color = sweets[tone % sweets.count]
        ZStack(alignment:.top) {
            shape.fill(color).overlay(shape.fill(ink.opacity(0.26)))
                .padding(.top,down ? depth*0.85 : 0)
            shape.fill(color).overlay(shape.fill(LinearGradient(colors:[Color.white.opacity(0.39),color],startPoint:.top,endPoint:.bottom)))
                .overlay(shape.strokeBorder(.white.opacity(0.65),lineWidth:1))
                .overlay(Text(key).font(rounded(key.count>1 ? h*0.43 : h*0.54)).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.72))
                .padding(.horizontal,h*0.045).frame(height:h-depth)
                .offset(y:down ? depth*0.85 : 0)
        }
        .frame(width:h*(key.count>1 ? CGFloat(key.count)*0.26+0.55 : 1.03),height:h)
        .shadow(color:ink.opacity(0.22),radius:down ? 0:1,y:down ? 0:1.5)
    }
}
struct Daily:View {
    let c:TileContext
    @ObservedObject var lib = Library.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let loading = c.isPreview ? c.previewState == .loading : !lib.ready && !lib.error
            let failed = c.isPreview ? c.previewState == .failed : lib.error
            let item = c.isPreview ? (c.previewState == .empty || loading || failed ? nil : c.previewExample == "Long shortcut" ? Card(app:"Studio",action:"Show tools",combo:"⌃ ⌥ ⇧ ⌘ Space") : Card.sample.first) : lib.deck.daily(tick.date)
            let w = c.size.width, h = c.size.height
            let keys = item?.chord?.keys ?? []
            let title = failed ? "Retry" : loading ? "Loading" : "Add"
            let roomy = w >= 76 && h >= 49
            let capSize = min(h*(roomy ? 0.53:0.68),(w-10)/max(1,keys.reduce(CGFloat.zero){$0+($1.count>1 ? CGFloat($1.count)*0.26+0.73:1.21)}))
            ZStack {
                RoundedRectangle(cornerRadius:min(13,h*0.23)).fill(c.isPressed ? sweets[1] : c.isPopupOpen ? sweets[0] : c.isHovered ? sweets[3] : cream)
                VStack(spacing:3) {
                    if let item,let chord = item.chord {
                        if capSize >= 19 && (keys.last?.count == 1 || capSize >= 24) {
                            HStack(spacing:capSize*0.16) {
                                ForEach(keys.indices,id:\.self){i in Cap(key:keys[i],tone:i,h:capSize,down:c.isPressed)}
                            }
                        } else if w < 60 && CGFloat(chord.small.count)*10 > w-8 {
                            let split = min(3,(chord.small.count+1)/2)
                            VStack(spacing:0) {
                                Text(String(chord.small.prefix(split))).foregroundStyle(grape)
                                Text(String(chord.small.dropFirst(split)))
                            }.font(rounded(w < 43 ? 10:12)).lineSpacing(0).minimumScaleFactor(0.85)
                        } else {
                            Text(chord.small).font(rounded(min(22,h*0.51))).minimumScaleFactor(min(1,10/min(22,h*0.51)))
                                .padding(.horizontal,2).background(sweets[0],in:RoundedRectangle(cornerRadius:5))
                        }
                        if roomy { Text(item.action).font(rounded(capSize < 24 ? 10:12)).lineLimit(1) }
                    } else if w < 48 {
                        Image(systemName:failed ? "exclamationmark.triangle" : loading ? "hourglass":"keyboard").font(rounded(min(w,h)*0.52))
                    } else {
                        HStack(spacing:5) {
                            if w >= 81 && (!loading || w >= 105) { Cap(key:"⌘",tone:0,h:min(32,h*0.65),down:c.isPressed) }
                            Text(!failed && !loading && w >= 113 ? "Add card":title).font(rounded(min(18,h*0.41))).minimumScaleFactor(0.74)
                        }
                    }
                }.padding(.horizontal,4).lineLimit(1)
            }.foregroundStyle(ink).scaleEffect(c.isPressed ? 0.93 : c.isHovered ? 1:0.96)
            .animation(reduce ? nil:.easeOut(duration:0.14),value:c.isPressed)
            .tileValue(item.map{"\($0.app), \($0.action), \($0.combo)"} ?? title)
        }
    }
}
