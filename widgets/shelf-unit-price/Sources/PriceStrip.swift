import SwiftUI

struct BuyFlag: View {
    let size: CGFloat
    let preview: Bool
    var open = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var play = false
    var body: some View {
        Text("BEST BUY").font(.system(size:size,weight:.black)).fontWidth(.condensed)
            .foregroundStyle(.white).fixedSize()
            .padding(.horizontal,size*0.54).frame(height:size*1.5)
            .background(redInk,in:RoundedRectangle(cornerRadius:size*0.23))
            .keyframeAnimator(initialValue:CGFloat(1),trigger:play) { flag, phase in
                flag.scaleEffect(reduce ? 1 : phase)
                    .offset(y:reduce ? 0 : (phase-1)*size*0.82)
            } keyframes: { _ in
                MoveKeyframe(0.18)
                CubicKeyframe(1.18,duration:0.26)
                CubicKeyframe(0.94,duration:0.13)
                CubicKeyframe(1,duration:0.11)
            }
            .onAppear { if !reduce && !preview { play = true } }
            .onChange(of:open) { _, visible in if visible && !reduce && !preview { play.toggle() } }
    }
}

struct PriceStrip: View {
    let product: Product
    let preview: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var lastOrder: [UUID] = []

    var body: some View {
        let ids = product.ranked.map(\.id)
        let order = ids.isEmpty && Set(lastOrder) == Set(product.packs.map(\.id)) ? lastOrder : ids
        GeometryReader { geo in
            let step = geo.size.width / CGFloat(max(1,product.packs.count))
            ZStack(alignment:.topLeading) {
                ForEach(Array(product.packs.enumerated()),id:\.element.id) { index, pack in
                    let place = order.firstIndex(of:pack.id) ?? index
                    let best = ids.first == pack.id
                    VStack(spacing:0) {
                        Text(pack.title.isEmpty ? "Pack \(index+1)" : pack.title)
                            .bold().lineLimit(1).padding(.horizontal,5)
                        Text(pack.rate.map(money) ?? "—")
                            .font(.system(size:22,weight:.black)).minimumScaleFactor(0.5).lineLimit(1)
                            .padding(.horizontal,4)
                        Text("per " + pack.unit.label).font(.system(size:11,weight:.semibold))
                    }
                    .frame(width:step-6,height:64)
                    .background(best ? gold : paper,in:RoundedRectangle(cornerRadius:5))
                    .overlay(alignment:.top) {
                        if best {
                            BuyFlag(size:11,preview:preview).offset(y:-17)
                        }
                    }
                    .offset(x:step*CGFloat(place)+3,y:23)
                    .animation(reduce ? nil : .spring(response:0.43,dampingFraction:0.79),value:place)
                    .zIndex(best ? 1 : 0)
                }
            }
        }
        .frame(height:92)
        .background(ink.opacity(0.85))
        .overlay(alignment:.bottom){ Rail().frame(height:5) }
        .onChange(of:ids,initial:true) { _, next in if !next.isEmpty { lastOrder = next } }
    }
}
