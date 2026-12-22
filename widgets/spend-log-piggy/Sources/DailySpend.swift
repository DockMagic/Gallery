import DockMagicKit
import SwiftUI

struct DailySpend: DockWidget {
    let id = "daily-spend"
    let name = "Daily Spend"
    let symbol = "dollarsign.circle"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Over"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:376,height:510)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { DailySpendTile(c:c) }
    func popup(_ c: PopupContext) -> some View { DailySpendPopup(c:c) }
}
let ink = Color(red:0.25,green:0.105,blue:0.21)
let berry = Color(red:0.69,green:0.11,blue:0.32)
let pink = Color(red:1,green:0.47,blue:0.61)
let blush = Color(red:1,green:0.83,blue:0.86)
let paper = Color(red:1,green:0.965,blue:0.93)
let gold = Color(red:1,green:0.68,blue:0.12)
func roundFont(_ s:CGFloat,_ w:Font.Weight = .bold)->Font { .system(size:s,weight:w,design:.rounded) }

struct Pig: View {
    let thin:Bool
    let pulse:Int
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { geo in
            let s = min(geo.size.width,geo.size.height)
            ZStack {
                Ellipse().fill(berry.opacity(0.22)).frame(width:s*0.76,height:s*0.12).offset(y:s*0.423)
                ForEach([-1.0,1.0],id:\.self) { d in
                    RoundedRectangle(cornerRadius:s*0.06).fill(LinearGradient(colors:[pink,berry],startPoint:.top,endPoint:.bottom))
                        .frame(width:s*0.17,height:s*0.19).offset(x:s*d*0.233,y:s*0.36)
                    RoundedRectangle(cornerRadius:s*0.09).fill(LinearGradient(colors:[.white,pink,berry],startPoint:.topLeading,endPoint:.bottomTrailing))
                        .frame(width:s*0.26,height:s*0.34).rotationEffect(.degrees(-d*20)).offset(x:s*d*0.30,y:-s*0.265)
                }
                Ellipse().fill(RadialGradient(colors:[.white,blush,pink,berry],center:UnitPoint(x:0.4,y:0.22),startRadius:0,endRadius:s*0.68))
                    .frame(width:s*0.96,height:s*0.79).offset(y:s*0.012)
                Capsule().fill(ink.opacity(0.76)).frame(width:s*0.29,height:s*0.045).offset(y:-s*0.30)
                Ellipse().fill(.white.opacity(0.85)).frame(width:s*0.14,height:s*0.062).rotationEffect(.degrees(-32)).offset(x:-s*0.255,y:-s*0.205)
                ForEach([-1.0,1.0],id:\.self) { d in
                    Ellipse().fill(ink).frame(width:s*0.079,height:s*0.115).offset(x:d*s*0.24,y:-s*0.015)
                    Ellipse().fill(berry.opacity(0.32)).frame(width:s*0.14,height:s*0.075).offset(x:d*s*0.312,y:s*0.096)
                }
                Ellipse().fill(LinearGradient(colors:[.white,pink,berry],startPoint:.top,endPoint:.bottom))
                    .frame(width:s*0.4,height:s*0.265).shadow(color:berry.opacity(0.45),radius:s*0.027,y:s*0.03).offset(y:s*0.123)
                ForEach([-1.0,1.0],id:\.self) { d in
                    Capsule().fill(ink).frame(width:s*0.054,height:s*0.095).offset(x:d*s*0.077,y:s*0.125)
                }
            }.frame(width:s,height:s)
            .scaleEffect(x:thin ? 0.66 : 1,y:1)
            .keyframeAnimator(initialValue:CGFloat(1),trigger:reduce ? 0 : pulse) { v,k in
                v.scaleEffect(x:2-k,y:k,anchor:.bottom)
            } keyframes: { _ in
                LinearKeyframe(1,duration:0.23)
                CubicKeyframe(0.84,duration:0.13)
                CubicKeyframe(1.04,duration:0.18)
                CubicKeyframe(1,duration:0.22)
            }
        }
    }
}

struct DailySpendTile:View {
    let c:TileContext
    @ObservedObject var ledger = Ledger.shared
    var body:some View {
        let b = ledger.face(c.isPreview,c.previewState,c.previewExample)
        let w = c.size.width, h = c.size.height
        let tiny = h < 30
        let stacked = h >= 56 && w < h*1.56
        let showPig = w >= h*1.56 && w >= 60
        let s = min(h*0.81,w*0.37)
        let setup = b.allowance == 0
        let loading = c.previewState == .loading || (!c.isPreview && !ledger.ready)
        let value = loading ? (tiny ? "Wait" : "Please") : setup ? "Set" : short(b.left,limit:w > 98 ? 6 : (w >= 47 ? 5 : 3))
        let label = loading ? "Wait" : setup ? "Limit" : b.word
        HStack(spacing:0) {
            if showPig { Pig(thin:b.left < 0,pulse:ledger.pulse).frame(width:s,height:s) }
            VStack(spacing:-1) {
                if stacked { Pig(thin:b.left < 0,pulse:ledger.pulse).frame(width:h*0.41,height:h*0.41) }
                Text(value).font(roundFont(stacked ? h*0.29 : max(11,min(h*0.39,w*0.31)),.heavy)).monospacedDigit().minimumScaleFactor(0.62)
                if !tiny { Text(label).font(roundFont(max(10,h*(stacked ? 0.16 : 0.20)))).foregroundStyle(berry).minimumScaleFactor(0.9) }
            }.frame(maxWidth:.infinity)
        }.lineLimit(1).foregroundStyle(ink).padding(.horizontal,3)
        .frame(width:w-2,height:h-3)
        .background(LinearGradient(colors:[.white,blush,c.isHovered ? pink : Color(red:1,green:0.72,blue:0.77)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:h*0.29))
        .overlay(RoundedRectangle(cornerRadius:h*0.29).strokeBorder(c.isPopupOpen ? berry : .white.opacity(0.8),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .tileValue(setup ? "Set daily allowance" : money(b.left) + " left today")
        .onAppear { if !c.isPreview { ledger.sync() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in if !c.isPreview { ledger.sync() } }
    }
}
