import SwiftUI

struct Stamp:View {
    let grade:Grade
    let event:Date?
    var index=0
    var raised=false
    var down=false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var phase=3
    @State private var ripple=false

    var body:some View {
        GeometryReader { geo in
            let size=min(geo.size.width,geo.size.height)
            let stage=reduce || event == nil ? 3 : phase
            let lifted=stage == 1
            let impact=stage == 2 || stage == 4
            ZStack {
                if stage >= 2 && (phase == 2 || ripple) && !reduce && event != nil {
                    Circle().strokeBorder(grade == .whole ? pigment(0x147763):wine,lineWidth:max(1.2,size*0.055))
                        .scaleEffect(ripple ? 1.35:0.8).opacity(ripple ? 0:0.85)
                }
                Press(grade:grade,raised:raised,down:down)
                    .shadow(color:ink.opacity(lifted ? 0.46:0),radius:lifted ? size*0.09:0,y:lifted ? size*0.18:0)
                    .scaleEffect(x:lifted ? 1.7:impact ? 1.13:1,y:lifted ? 1.7:impact ? 0.80:1)
                    .offset(y:lifted ? -size*0.09:0)
                    .opacity(stage == 0 ? 0:1)
            }.frame(width:size,height:size)
        }
        .task(id:event) {
            phase=3; ripple=false
            guard let event,!reduce,grade != .unknown,Date().timeIntervalSince(event)<0.2 else {return}
            do {
                phase=0
                if index>0 {try await Task.sleep(for:.milliseconds(250*index))}
                phase=1
                try await Task.sleep(for:.milliseconds(50))
                withAnimation(.easeIn(duration:0.15)){phase=4}
                try await Task.sleep(for:.milliseconds(150))
                phase=2
                try await Task.sleep(for:.milliseconds(30))
                withAnimation(.easeOut(duration:0.19)){ripple=true}
                withAnimation(.spring(duration:0.21,bounce:0.24)){phase=3}
            } catch {return}
        }
    }
}
