import SwiftUI

struct TornHalf: Shape {
    let right: Bool
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let edge = right ? rect.maxX : rect.minX
        p.move(to:CGPoint(x:edge,y:0))
        for i in 0...26 {
            let x = rect.midX + CGFloat((i*17)%9 - 4)
            p.addLine(to:CGPoint(x:x,y:rect.height*CGFloat(i)/26))
        }
        p.addLine(to:CGPoint(x:edge,y:rect.maxY))
        p.closeSubpath()
        return p
    }
}

struct TornCard: View {
    let item: Contact
    let split: Bool
    var body: some View {
        ZStack {
            Color.ink.opacity(0.45)
            ForEach([-1,1],id:\.self) { side in
                Postcard(entry:item,index:0,pinned:false)
                    .padding(20)
                    .mask(TornHalf(right:side>0))
                    .shadow(color:.black.opacity(0.3),radius:4,y:5)
                    .rotationEffect(.degrees(split ? Double(side)*16:0))
                    .offset(x:split ? CGFloat(side)*33:0,y:split ? 48:0)
            }
        }
    }
}
