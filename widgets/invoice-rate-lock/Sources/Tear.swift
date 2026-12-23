import SwiftUI

struct TornEdge:Shape {
    let stub:Bool
    var ripped:CGFloat
    var animatableData:CGFloat {
        get { ripped }
        set { ripped = newValue }
    }
    func path(in rect:CGRect) -> Path {
        let outer = stub ? rect.maxX : rect.minX
        var path = Path()
        path.move(to:CGPoint(x:outer,y:0))
        for i in 0...134 {
            let y = CGFloat(i)*2
            let open = min(1,max(0,(ripped*276-y)/8))
            let tooth = CGFloat(i%2 == 0 ? 1 : -1)
            let x = 377.5 + open * ((stub ? 3 : -3) + tooth*2)
            path.addLine(to:CGPoint(x:x,y:y))
        }
        path.addLine(to:CGPoint(x:outer,y:rect.maxY))
        path.closeSubpath()
        return path
    }
}
struct TornDraft:View {
    let row:Invoice
    let model:Ledger
    let done:()->Void
    @State private var rip:CGFloat = 0
    @State private var apart:CGFloat = 0
    var body:some View {
        ZStack {
            HideCover()
            ForEach([false,true],id:\.self) { stub in
                Draft(row:row,model:model,preview:true)
                    .mask(TornEdge(stub:stub,ripped:rip))
                    .shadow(color:.black.opacity(0.4),radius:2,y:2)
                    .offset(x:(stub ? 70 : -70)*apart)
            }
        }.frame(height:268).clipShape(RoundedRectangle(cornerRadius:7))
        .task {
            try? await Task.sleep(for:.milliseconds(20))
            withAnimation(.linear(duration:0.3)) { rip = 1 }
            try? await Task.sleep(for:.milliseconds(300))
            withAnimation(.easeIn(duration:0.3)) { apart = 1 }
            try? await Task.sleep(for:.milliseconds(300))
            done()
        }
    }
}
