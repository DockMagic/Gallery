import SwiftUI

// Times are seconds from the press of Seal & start.
struct Sealing {
    static let duration = 2.55
    let time: Double

    func ease(_ start: Double, _ finish: Double) -> Double {
        let u = min(1, max(0, (time - start) / (finish - start)))
        return u * u * (3 - 2 * u)
    }

    var lift: Double { ease(0, 0.32) }
    var fold: Double { ease(0.38, 0.96) }
    var slide: Double { ease(1.02, 1.52) }
    var flap: Double { ease(1.58, 2.00) }
    var raise: Double { ease(1.58, 2.06) }
    var reveal: Double { ease(2.06, 2.15) }
    var drop: Double { ease(2.10, 2.32) }
    var press: Double { ease(2.32, 2.39) - ease(2.39, Self.duration) }
    var scaleX: Double { 1.5 - 0.5 * drop + 0.055 * press }
    var scaleY: Double { 1.5 - 0.5 * drop - 0.075 * press }
}

struct FoldingSheet: View {
    let note: String
    let motion: Sealing

    // Clip the same page twice so the crease runs through the written text.
    func half(top: Bool) -> some View {
        Text(note)
            .font(.custom("Baskerville-Italic", size:16))
            .lineLimit(5)
            .frame(width:136 + 178*(1-motion.lift),height:84,alignment:.topLeading)
            .frame(width:156 + 178*(1-motion.lift),height:104)
            .background(cream)
            .frame(height:52,alignment:top ? .top : .bottom)
            .clipped()
    }

    var body: some View {
        VStack(spacing:0) {
            ZStack {
                if motion.fold < 0.5 {
                    half(top:true)
                } else {
                    LinearGradient(colors:[cream,wheat.opacity(0.85)], startPoint:.top,endPoint:.bottom)
                        .frame(width:156,height:52)
                        .overlay(Rectangle().stroke(gold.opacity(0.65)).padding(4))
                }
            }
            .scaleEffect(x:1 + 0.065 * sin(.pi * motion.fold),
                         y:cos(.pi * motion.fold),anchor:.bottom)
            .zIndex(1)
            half(top:false)
        }
        .shadow(color:ink.opacity(0.27),radius:2,y:1)
        .offset(y: -109 + 88 * motion.slide)
    }
}
