import SwiftUI

struct Fan:View {
    let turn:PageTurn
    var previewPeak = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body:some View {
        if !reduce {
            ZStack {
                ForEach(0..<5,id:\.self) { i in
                    leaf(i)
                }
            }.drawingGroup().allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    private func leaf(_ i:Int) -> some View {
        let delay = Double(i) * 0.026
        let peak = 18 + Double(i)*14
        return Color.clear.keyframeAnimator(initialValue:previewPeak ? peak : 0.0,trigger:turn.id) { page,angle in
            page.overlay {
                TurningSheet(angle:angle,turn:turn)
                    .rotation3DEffect(.degrees(angle*0.36),axis:(x:0,y:1,z:0),
                                      anchor:UnitPoint(x:0,y:turn.height),perspective:0.32)
                    .opacity(min(1,max(0,angle/12)))
            }
        } keyframes: { _ in
            LinearKeyframe(0,duration:delay)
            CubicKeyframe(peak,duration:0.18)
            LinearKeyframe(peak,duration:0.15-delay*0.6)
            SpringKeyframe(0,duration:0.34,spring:.init(duration:0.34,bounce:0.17))
        }
    }
}

struct TurningSheet:View {
    let angle:Double
    let turn:PageTurn
    var body:some View {
        Canvas { context,size in
            // Project the receding edge toward the tapped tab, keeping the hinge fixed.
            let radians = max(0,angle)*0.86*Double.pi/180
            let perspective = 1/(1+0.45*sin(radians))
            let x = (size.width-2)*cos(radians)*perspective
            let height = (size.height-2)*perspective
            let top = 1 + (size.height-2-height)*turn.height
            let tab = top + height*turn.height
            var sheet = Path()
            sheet.move(to:CGPoint(x:1,y:1))
            sheet.addLine(to:CGPoint(x:x,y:top))
            sheet.addLine(to:CGPoint(x:x,y:top+height))
            sheet.addLine(to:CGPoint(x:1,y:size.height-1))
            sheet.closeSubpath()
            context.fill(sheet,with:.linearGradient(Gradient(colors:[gold,paper,.white,paper,gold.opacity(0.85)]),
                startPoint:.zero,endPoint:CGPoint(x:x,y:0)))
            context.stroke(sheet,with:.color(rust.opacity(0.64)),lineWidth:1)
            let width = max(2,size.width*0.032)
            let mark = CGRect(x:x-width,y:tab-height*0.05,width:width,height:height*0.10)
            context.fill(Path(roundedRect:mark,cornerRadius:width*0.25),with:.color(dye(turn.index)))
        }
    }
}
