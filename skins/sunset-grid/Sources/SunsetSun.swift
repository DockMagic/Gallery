import SwiftUI

struct SolarView: View {
    let blocked: [CGRect]
    let side: Bool
    let pink = Color(red:1,green:0.07,blue:0.68)
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            Canvas { g,s in
                let time = Calendar.current.dateComponents([.hour,.minute],from:tick.date)
                let hour = Double(time.hour ?? 0) + Double(time.minute ?? 0)/60
                if let space = Sunset.slot(s,blocked,side) {
                    sun(&g,space,Sunset.height(hour))
                }
            }
        }
    }
    func sun(_ g:inout GraphicsContext,_ space:CGRect,_ high:Double) {
        let radius = space.width/2
        let base = space.maxY - high*(space.height-radius)
        let center = CGPoint(x:space.midX,y:base)
        var p = g
        for r in blocked {
            p.clip(to:Path(r),style:FillStyle(),options:.inverse)
        }
        p.fill(Path(space.insetBy(dx:-radius,dy:-radius)),with:.radialGradient(Gradient(colors:[Color(red:0.10,green:0.01,blue:0.19),.clear]),center:center,startRadius:radius,endRadius:radius*1.8))
        p.fill(Path(space.insetBy(dx:-radius,dy:-radius)),with:.radialGradient(Gradient(colors:[pink.opacity(0.4),pink.opacity(0)]),center:center,startRadius:0,endRadius:radius*1.5))
        p.clip(to:Path(ellipseIn:CGRect(x:space.minX,y:base-radius,width:2*radius,height:2*radius)))
        p.fill(Path(CGRect(x:space.minX,y:base-radius,width:space.width,height:radius)),with:.color(Color(red:0.27,green:0.02,blue:0.31)))
        var slices = Path()
        let bands: [(CGFloat,CGFloat)] = radius < 14 ? [(0,0.33),(0.48,0.67),(0.81,1)] : [(0,0.35),(0.41,0.58),(0.66,0.8),(0.89,1)]
        for (a,b) in bands {
            slices.addRect(CGRect(x:space.minX,y:base-radius+a*radius,width:2*radius,height:(b-a)*radius))
        }
        p.fill(slices,with:.linearGradient(Gradient(colors:[Color(red:1,green:1,blue:0.48),.orange,Color(red:1,green:0.12,blue:0.38)]),startPoint:CGPoint(x:center.x,y:base-radius),endPoint:center))
    }
}
