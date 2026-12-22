import DockMagicKit
import SwiftUI

struct ShelfPeek: DockWidget {
    let id = "shelf-peek"
    let name = "Shelf Peek"
    let symbol = "books.vertical.fill"
    var handlesGlyphTier: Bool {true}
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Want to read","Empty shelf"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:460,height:368)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { ShelfPeekTile(c:c) }
    func popup(_ c: PopupContext) -> some View { ShelfPeekPopup(c:c) }
}

func ink(_ n:Int) -> Color {
    Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
}
let gold = ink(0xffd68e)
let cream = ink(0xfff0d4)

struct Binding: View {
    let color: Color
    var hero = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                color
                LinearGradient(colors:[.black.opacity(0.45),.white.opacity(0.2),.clear,.black.opacity(0.34)],startPoint:.leading,endPoint:.trailing)
                ForEach([0.13,0.87],id:\.self) { y in
                    Rectangle().fill(gold).frame(height:max(1,h*0.038)).position(x:w/2,y:h*y)
                    if h > 34 {
                        Rectangle().fill(gold.opacity(0.8)).frame(height:1).position(x:w/2,y:h*(y<0.5 ? 0.21 : 0.79))
                    }
                }
                if hero {
                    Image(systemName:"sparkle").resizable().scaledToFit().foregroundStyle(gold).frame(width:w*0.82,height:h*0.4)
                }
            }.clipShape(RoundedRectangle(cornerRadius:w*0.17))
        }
    }
}

struct Plank: View {
    var body: some View {
        RoundedRectangle(cornerRadius:2).fill(LinearGradient(colors:[ink(0xf0b370),ink(0xa76036),ink(0x60301c),ink(0x874624)],startPoint:.top,endPoint:.bottom))
    }
}
struct ShelfPeekTile: View {
    let c: TileContext
    @ObservedObject var m = Library.shared
    var body: some View {
        GeometryReader { g in
            let u = min(g.size.width/1.08,g.size.height)*0.94
            let tint = c.isPreview ? 0x227968 : m.state.last?.tint ?? 0x227968
            VStack(spacing:0) {
                HStack(alignment:.bottom,spacing:0) {
                    Binding(color:ink(0xab4334)).frame(width:u*0.21,height:u*0.74)
                    Binding(color:ink(tint),hero:true).frame(width:u*0.39,height:u*0.89)
                    Binding(color:ink(0xc78235)).frame(width:u*0.19,height:u*0.68)
                        .rotationEffect(.degrees(-14),anchor:.bottomLeading).padding(.leading,u*0.17)
                }
                Plank().frame(width:u*1.08,height:u*0.11)
            }.position(x:g.size.width/2,y:g.size.height/2)
        }.tileValue(c.isPreview ? "Mystery" : m.state.last?.title ?? "Choose a subject")
        .task {if !c.isPreview {await m.restore()}}
    }
}
