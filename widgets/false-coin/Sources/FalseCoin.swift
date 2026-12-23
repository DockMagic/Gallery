import DockMagicKit
import SwiftUI

let gilt = Color(red:1,green:0.83,blue:0.49)
let ink = Color(red:0.21,green:0.092,blue:0.046)
let cream = Color(red:1,green:0.94,blue:0.8)
let brass = LinearGradient(colors:[cream,gilt,.orange,Color.brown,gilt], startPoint:.topLeading,endPoint:.bottomTrailing)
struct Hide: View {
    var body: some View {
        Canvas { ctx,s in
            var seed:UInt64 = 47
            func rand()->CGFloat {
                seed = seed &* 6364136223846793005 &+ 1
                return CGFloat(seed >> 48)/65536
            }
            for i in 0..<Int(s.width*s.height/10) {
                let x = rand()*s.width, y = rand()*s.height
                var p = Path()
                p.move(to:.init(x:x,y:y))
                p.addLine(to:.init(x:x+rand()*(i%37 == 0 ? 24:4),y:y-rand()*3))
                ctx.stroke(p,with:.color((i%2 == 0 ? gilt:Color.black).opacity(rand()*0.16)),lineWidth:rand()*1.4)
            }
        }.background(RadialGradient(colors:[Color(red:0.39,green:0.19,blue:0.12),Color(red:0.14,green:0.055,blue:0.045)],center:.topLeading,startRadius:0,endRadius:530))
        .drawingGroup()
    }
}
struct Sovereign:View {
    var number:String
    var d:CGFloat
    var body: some View {
        ZStack {
            Circle().fill(brass).shadow(color:.black.opacity(0.6),radius:2,y:2)
            Circle().stroke(ink.opacity(0.7),lineWidth:d*0.024).padding(d*0.061)
            Circle().fill(LinearGradient(colors:[gilt,.yellow.opacity(0.23),gilt],startPoint:.top,endPoint:.bottom)).padding(d*0.09)
            Circle().stroke(ink.opacity(0.56),style:StrokeStyle(lineWidth:d*0.037,dash:[d*0.028,d*0.05])).padding(d*0.123)
            if number.isEmpty { Image(systemName:"crown.fill").font(.system(size:d*0.44)) }
            else { Text(number).font(.system(size:d*0.48,weight:.bold,design:.serif)).minimumScaleFactor(0.55).frame(width:d*0.69) }
        }.foregroundStyle(ink).frame(width:d,height:d)
    }
}
struct FalseCoin: DockWidget {
    let id = "false-coin"
    let name = "False Coin"
    let symbol = "crown.fill"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var tileWidth:TileWidth { .wide }
    var popupSizing: PopupSizing {
        let size = CGSize(width:552,height:610)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Eight","Nine","Solved"] }
    func tile(_ c:TileContext)->some View { MintTile(c:c) }
    func popup(_ c:PopupContext)->some View { Desk(c:c) }
}
struct MintTile:View {
    let c:TileContext
    @ObservedObject var mint = Mint.shared
    var body: some View {
        let h = c.size.height, w = c.size.width
        let error = c.isPreview ? c.previewState == .failed : mint.failed
        let loading = c.isPreview ? c.previewState == .loading : !mint.ready
        let n = c.isPreview ? (c.previewState == .empty ? 0 : c.previewExample == "Solved" ? 5 : 4) : mint.game.streak
        let value = n > 999 ? "999+" : String(n)
        let small = w < 47 || h < 29
        Group {
            if error || loading {
                Image(systemName:error ? "exclamationmark.triangle.fill":"hourglass")
                    .font(.system(size:h*0.49)).foregroundStyle(gilt)
            } else if (n >= 100 && (w < 85 || h < 44)) || (small && n >= 10) {
                Text(n > 99 ? "99+" : value).font(.system(size:min(w*0.34,h*0.6),weight:.bold,design:.serif))
                    .fontWidth(.condensed).lineLimit(1).minimumScaleFactor(0.84)
                    .foregroundStyle(ink).frame(width:w-6,height:h-5).background(brass,in:Capsule())
            } else if small {
                Sovereign(number:value,d:min(w,h)*0.96)
            } else if w < 60 || h < 36 {
                VStack(spacing:0) {
                    Text(value).font(.system(size:h*0.49,weight:.bold,design:.serif)).foregroundStyle(ink)
                        .frame(width:h*0.84,height:h*0.56).background(brass,in:Capsule())
                    Text("Streak").font(.system(size:10,weight:.bold)).foregroundStyle(cream)
                }
            } else {
                HStack(spacing:2) {
                    Sovereign(number:"",d:min(w*0.4,h*0.75))
                    VStack(spacing:0) {
                        Text(value).font(.system(size:n >= 100 ? min(w*0.19,h*0.43):h*0.45,weight:.bold,design:.serif)).minimumScaleFactor(0.56)
                        Text("Streak").font(.system(size:max(10,min(h*0.22,w*0.16)),weight:.medium)).fontWidth(.condensed)
                    }.foregroundStyle(cream)
                }.padding(.horizontal,4)
            }
        }.frame(width:w,height:h).background(Hide())
        .brightness(c.isPressed ? -0.14:c.isHovered ? 0.1:0)
        .clipShape(RoundedRectangle(cornerRadius:h*0.21))
        .overlay(RoundedRectangle(cornerRadius:h*0.21).strokeBorder(gilt.opacity(c.isPopupOpen ? 1:0.46),lineWidth:c.isPopupOpen ? 2:1))
        .tileValue(error ? "Storage error":loading ? "Loading":"Streak \(n)")
        .task { if !c.isPreview { await mint.load() } }
    }
}
