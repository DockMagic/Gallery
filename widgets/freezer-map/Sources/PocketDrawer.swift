import SwiftUI

struct PocketDrawer: View {
    let open: Bool
    let filled: Bool
    @Environment(\.accessibilityReduceMotion) var still
    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            ZStack(alignment:.top) {
                RoundedRectangle(cornerRadius:4).fill(Color.slate)
                if filled {
                    RoundedRectangle(cornerRadius:2).fill(LinearGradient(colors:[.white,Color(ice:0xffaf75)],startPoint:.top,endPoint:.bottom))
                        .padding(.horizontal,2).padding(.top,2)
                }
                RoundedRectangle(cornerRadius:3)
                    .fill(LinearGradient(colors:[.white,.pale,Color(ice:0x66b5dd)],startPoint:.top,endPoint:.bottom))
                    .overlay(alignment:.top) {
                        Capsule().fill(Color.slate).frame(height:2).padding(.horizontal,2).padding(.top,1)
                    }
                    .overlay {
                        Snow().frame(width:min(12,g.size.width-1),height:10).padding(.top,3)
                    }
                    .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(.white))
                    .padding(.top,h*(open ? 0.48:0.15))
                    .animation(still ? nil:.easeInOut(duration:0.4),value:open)
                ColdBreath(open:open,mini:true)
            }
        }.padding(.vertical,1)
    }
}

