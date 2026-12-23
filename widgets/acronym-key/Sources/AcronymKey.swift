import DockMagicKit
import SwiftUI

struct AcronymKey: DockWidget {
    let id = "acronym-key"
    let name = "Acronym Key"
    let symbol = "tray.full"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Find out","Quiz","New card"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:470,height:520)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { KeyTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Drawer(c:c) }
}

let ink = Color(red:0.19,green:0.115,blue:0.08)
let rust = Color(red:0.57,green:0.17,blue:0.10)
let cream = Color(red:1,green:0.947,blue:0.79)
let pine = Color(red:0.095,green:0.30,blue:0.27)
let metal = LinearGradient(colors:[cream,.yellow.opacity(0.56),Color.brown,cream,Color.brown],startPoint:.top,endPoint:.bottom)
struct Wood: View {
    var body: some View {
        LinearGradient(colors:[Color(red:0.69,green:0.36,blue:0.16),Color(red:0.41,green:0.18,blue:0.075),Color(red:0.55,green:0.26,blue:0.115),ink],startPoint:.top,endPoint:.bottom)
        .overlay {
            Canvas { ctx,s in
                for i in 0..<Int(s.height/2) {
                    let y = CGFloat(i)*2
                    var p = Path()
                    p.move(to:.init(x:0,y:y))
                    p.addCurve(to:.init(x:s.width,y:y+sin(y)*3),control1:.init(x:s.width*0.33,y:y+cos(y*0.1)*7),control2:.init(x:s.width*0.64,y:y+sin(y*0.25)*6))
                    ctx.stroke(p,with:.color(i%3 == 0 ? cream.opacity(0.13) : ink.opacity(0.26)),lineWidth:i%4 == 0 ? 1.6 : 0.7)
                }
            }.clipped()
        }
        .overlay(Rectangle().strokeBorder(cream.opacity(0.38),lineWidth:1))
    }
}
struct Pull: View {
    var body: some View {
        ZStack {
            Capsule().fill(ink)
            Capsule().fill(metal).padding(1)
            HStack {
                Circle().fill(ink).frame(width:3)
                Spacer()
                Circle().fill(ink).frame(width:3)
            }.padding(.horizontal,4)
            Capsule().fill(ink).padding(.horizontal,9).padding(.top,3)
            Capsule().fill(metal).padding(.horizontal,8).padding(.bottom,3)
        }.shadow(color:.black.opacity(0.5),radius:1,y:2)
    }
}
struct Paper: View {
    var body: some View {
        RoundedRectangle(cornerRadius:4).fill(LinearGradient(colors:[Color(red:1,green:0.98,blue:0.89),cream,Color(red:0.91,green:0.80,blue:0.62)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(.white.opacity(0.6)))
            .shadow(color:ink,radius:1,y:2)
    }
}
struct KeyTile: View {
    let c: TileContext
    @ObservedObject var model = Cabinet.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var ready = false
    var body: some View {
        let b = model.display(c.isPreview,c.previewState)
        let card = c.isPreview ? b.known.first : b.today(model.date)
        let h = c.size.height, w = c.size.width
        let wide = w > h*2
        let full = h >= 54 || (!wide && h >= 50 && w >= 69)
        let small = h < 36
        let termSize: CGFloat = wide && h < 76 ? min(26, h * 0.43) : (full ? h * 0.32 : max(10,h * 0.38))
        let up = c.isHovered || c.isPopupOpen || c.isPressed
        let loading = c.isPreview ? c.previewState == .loading : model.loading
        let error = c.isPreview ? c.previewState == .failed : model.failed
        let label = error ? "Error" : loading ? "Loading" : card?.term ?? (b.waiting > 0 ? "Find out" : "Empty")
        let count = "\(b.waiting)" + (w < 46 ? " open" : " to find")
        let front = max(11,h * (small ? 0.39 : 0.40))
        let lift = h * 0.31
        let showCount = !b.cards.isEmpty 
        ZStack(alignment:.bottom) {
            Wood()
            Color.black.opacity(0.63).padding(.horizontal,2).padding(.vertical,2)
            ForEach(0..<min(3,max(0,b.cards.count-1)),id:\.self) { i in
                Paper().padding(.horizontal,4+CGFloat(i)*2).padding(.top,3+CGFloat(i)*2)
            }
            Paper().overlay(alignment:.top) {
                VStack(spacing:0) {
                    if full && h >= (wide ? 76 : 60) {
                        Text(wide ? "ACRONYM KEY" : "Acronym").tracking(wide ? 1.5 : 0.5).font(.system(size:10,weight:.bold,design:.serif)).foregroundStyle(rust)
                        Rectangle().fill(rust.opacity(0.65)).frame(height:1).padding(.horizontal,3)
                    }
                    Text(label).font(.system(size:card == nil ? min(16,h*0.39) : termSize,weight:.bold,design:.monospaced))
                        .minimumScaleFactor(0.7).lineLimit(1)
                }.foregroundStyle(ink).padding(.horizontal,full && wide ? h*0.16+8 : 1).frame(height:h-front-(full ? 7 : (w < 46 ? 1 : 4)))
            }
            .overlay(alignment:.leading) {
                if wide && full {
                    Circle().fill(ink).padding(2).background(metal,in:Circle()).frame(width:h*0.16,height:h*0.16).padding(.leading,6).offset(y:-front/3)
                }
            }
            .padding(.horizontal,full ? 8 : 3)
            .padding(.top,full ? 6 : (w < 46 ? 1 : 3))
            .offset(y:ready || reduce || c.isPreview ? (up ? (full ? -3 : 0) : 0) : lift)
            .task(id:label + (up ? " hover" : "")) {
                guard !c.isPreview && !reduce else { return }
                if ready && up {
                    withAnimation(.easeIn(duration:0.15)) { ready = false }
                    try? await Task.sleep(for:.milliseconds(150))
                } else {
                    try? await Task.sleep(for:.milliseconds(30))
                }
                if !Task.isCancelled { withAnimation(.easeOut(duration:0.3)) { ready = true } }
            }
            .onChange(of:label) { _,_ in
                if !up && !reduce { ready = false }
            }
            HStack(spacing:small ? 2 : 4) {
                if wide || !showCount {
                    Pull().frame(width:min(w*0.45,front*2.4),height:min(w*0.15,front*0.57))
                }
                if showCount {
                    Text(count).layoutPriority(1).font(.system(size:full && wide && h > 64 ? 12 : 10,weight:.bold,design:.serif)).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(ink).padding(.horizontal,small ? 0 : 2).background(cream).padding(small ? 0 : 1).background(metal)
                } else if wide && full {
                    Text(error || loading ? "Card file" : "File one").font(.system(size:12,design:.serif)).foregroundStyle(cream)
                }
            }.padding(.horizontal,3).frame(maxWidth:.infinity).frame(height:front).background(Wood())
        }.clipShape(RoundedRectangle(cornerRadius:5))
        .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(c.isPopupOpen ? cream : up ? .yellow : ink,lineWidth:up ? 2 : 1))
        .brightness(c.isPressed ? -0.18 : 0)
        .tileValue("Acronym Key, " + label + (b.cards.isEmpty ? "" : ", " + count))
    }
}
