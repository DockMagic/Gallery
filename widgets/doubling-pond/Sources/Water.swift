import SwiftUI
import DockMagicKit

struct Water: View {
    @Environment(\.dmTheme) var t
    var body: some View {
        ZStack {
            LinearGradient(colors: [t.surface, Color(red:0.025,green:0.18,blue:0.22),
                                    Color(red:0.025,green:0.32,blue:0.34), t.surface],
                           startPoint:.top,endPoint:.bottom)
            Canvas { g,s in
                let w = s.width, h = s.height
                let glint = t.hue(.teal,.text)
                for i in 0..<45 {
                    let x = w*CGFloat((i*73)%101)/100
                    let y = h*(0.57+CGFloat((i*47)%97)/440)
                    let r = CGFloat(4+(i*19)%35)
                    var line = Path()
                    line.move(to:CGPoint(x:x-r,y:y))
                    line.addQuadCurve(to:CGPoint(x:x+r,y:y),control:CGPoint(x:x,y:y+3))
                    g.stroke(line,with:.color(glint.opacity(0.09)),lineWidth:1.4)
                }
                for edge in [false,true] {
                    var bank = g
                    bank.translateBy(x:edge ? w : 0,y:h)
                    bank.scaleBy(x:edge ? -0.82 : 0.82,y:0.54)
                    for i in 0..<12 {
                        let base = CGFloat(i*7)
                        let height = CGFloat(48+(i*37)%82)*(1-base/94)
                        let tip = CGPoint(x:base+CGFloat((i*23)%49)-14,y:-height)
                        var reed = Path()
                        reed.move(to:CGPoint(x:base,y:0))
                        reed.addQuadCurve(to:tip,control:CGPoint(x:base-8,y:-height*0.72))
                        reed.addQuadCurve(to:CGPoint(x:base+7,y:0),control:CGPoint(x:base+3,y:-height*0.62))
                        bank.fill(reed,with:.linearGradient(Gradient(colors:[t.hue(.teal,.mark).opacity(0.58), t.surface]),startPoint:tip,endPoint:CGPoint(x:base,y:0)))
                    }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct WavePads: View {
    let step: Int
    let column: Int
    let instant: Bool
    @State private var open = false
    var body: some View {
        Lilies(step:step,bloom:instant || open ? 1 : 0)
            .onAppear {
                guard !instant else { open = true; return }
                withAnimation(.easeOut(duration:0.32).delay(Double(column)*0.12)) {
                    open = true
                }
            }
    }
}
