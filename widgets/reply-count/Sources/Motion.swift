import SwiftUI

struct CardMove:Equatable {
    let id:UUID
    let from:Int
    let to:Int
    let token = UUID()

    init?(_ old:[House], _ new:[House]) {
        guard let card = new.first, let previous = old.first(where:{$0.id == card.id}),
              previous.reply != card.reply else { return nil }
        id = card.id
        from = previous.reply.column
        to = card.reply.column
    }
}

struct Swing {
    var move:CardMove?
    var distance:CGFloat = 0
    var degrees:Double = 0
}

// Observe the persistent board, so creating or recycling a card never starts a swing.
struct ReplyChanges:ViewModifier {
    let houses:[House]
    @Binding var swing:Swing
    @Environment(\.accessibilityReduceMotion) var reduce
    func body(content:Content)->some View {
        content.onChange(of:houses) { old,new in
            guard !reduce, let move = CardMove(old,new) else { swing = Swing(); return }
            swing = Swing(move:move,distance:CGFloat(move.from-move.to))
        }
        .task(id:swing.move?.token) {
            guard let move = swing.move else { return }
            do {
                try await Task.sleep(for:.milliseconds(25))
                if move.from != move.to {
                    withAnimation(.easeInOut(duration:0.29)) { swing.distance = 0 }
                    try await Task.sleep(for:.milliseconds(290))
                }
                for (angle,ms) in [(18.0,110),(-11.0,155),(6.0,140),(-2.5,125),(0.0,115)] {
                    try Task.checkCancellation()
                    withAnimation(.easeInOut(duration:Double(ms)/1000)) {
                        swing.degrees = move.to == 0 || (move.to == 1 && move.from == 2) ? -angle : angle
                    }
                    try await Task.sleep(for:.milliseconds(ms))
                }
                swing = Swing()
            } catch { return }
        }
        .onChange(of:reduce) { _,on in if on { swing = Swing() } }
        .onDisappear { swing = Swing() }
    }
}
extension View {
    func swingCard(_ swing:Swing, active:Bool, pitch:CGFloat, anchor:UnitPoint = .top)->some View {
        rotationEffect(.degrees(active ? swing.degrees : 0),anchor:anchor)
            .offset(x:active ? pitch*swing.distance : 0)
            .zIndex(active ? 2 : 0)
    }
}
