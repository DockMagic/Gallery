import SwiftUI

struct WeightTrace: View {
    var log: Journal
    var body: some View {
        Canvas { ctx, size in
            guard let first = log.entries.first, let last = log.latest else { return }
            let values = log.entries.map(\.weight)
            let low = min(log.target?.low ?? first.weight, values.min() ?? first.weight)
            let high = max(log.target?.high ?? first.weight, values.max() ?? first.weight)
            let left:CGFloat = 58, right = size.width-10
            let top:CGFloat = 12, bottom = size.height-26
            let origin = first.day.date.timeIntervalSinceReferenceDate
            let span = last.day.date.timeIntervalSinceReferenceDate-origin
            func x(_ item: Reading) -> CGFloat {
                guard span > 0 else { return (left+right)/2 }
                let elapsed = item.day.date.timeIntervalSinceReferenceDate-origin
                return left+(right-left)*elapsed/span
            }
            func y(_ n:Int) -> CGFloat {
                guard high > low else { return (top+bottom)/2 }
                return bottom-(bottom-top)*CGFloat(n-low)/CGFloat(high-low)
            }
            func label(_ value:String,_ a:CGFloat,_ b:CGFloat,_ anchor:UnitPoint) {
                let text = Text(value).font(.system(size:11,weight:.medium,design:.rounded)).foregroundColor(.muted)
                ctx.draw(text,at:.init(x:a,y:b),anchor:anchor)
            }
            if let target = log.target {
                let a = y(target.high), b = y(target.low)
                ctx.fill(Path(CGRect(x:left,y:a,width:right-left,height:max(1,b-a))),with:.color(.mint.opacity(0.21)))
                for edge in [a,b] {
                    ctx.fill(Path(CGRect(x:left,y:edge,width:right-left,height:1)),with:.color(.mint.opacity(0.68)))
                }
            }
            for n in [low,high] {
                label(Mass.kg(n),left-9,y(n),.trailing)
                if high == low { break }
            }
            for i in 0...4 {
                let h = top + CGFloat(i)*(bottom-top)/4
                var grid = Path()
                grid.move(to:.init(x:left,y:h))
                grid.addLine(to:.init(x:right,y:h))
                ctx.stroke(grid,with:.color(.muted.opacity(0.21)),style:StrokeStyle(lineWidth:1,dash:[3,4]))
            }
            var trace = Path()
            for (index,item) in log.entries.enumerated() {
                let p = CGPoint(x:x(item),y:y(item.weight))
                if index == 0 { trace.move(to:p) } else { trace.addLine(to:p) }
            }
            ctx.stroke(trace,with:.color(.honey),style:StrokeStyle(lineWidth:2.6,lineCap:.round,lineJoin:.round))
            for item in log.entries {
                let radius:CGFloat = item.id == last.id ? 5.5 : 3.8
                let dot = Path(ellipseIn:CGRect(x:x(item)-radius,y:y(item.weight)-radius,width:radius*2,height:radius*2))
                ctx.fill(dot,with:.color(item.id == last.id ? .milk : .honey))
                ctx.stroke(dot,with:.color(.deep),lineWidth:1.4)
            }
            if span == 0 { label(last.day.label,x(last),size.height-7,.center) }
            else {
                label(first.day.label,left,size.height-7,.leading)
                label(last.day.label,right,size.height-7,.trailing)
            }
        }
        .accessibilityLabel("Weight history, \(log.entries.count) weighings. Target \(log.target?.label ?? "not set").")
    }
}
