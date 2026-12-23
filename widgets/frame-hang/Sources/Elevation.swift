import SwiftUI

struct Projection {
    let scale,left,right,mid,floor,base:Double
    let crowded:Bool
    init(_ l:Layout,_ centre:Double,_ size:CGSize) {
        let wall = l.marks.isEmpty ? 320:l.wall
        let top = l.marks.map { $0.h/2+$0.w*0.13 }.max() ?? 45
        let s = min((size.width-144)/max(wall,l.span),(size.height-47)/(centre+top))
        scale = s
        left = (size.width-wall*s)/2
        right = (size.width+wall*s)/2
        floor = size.height-36
        base = size.height-24
        mid = size.height-36-centre*s
        var tight = false
        var previous:Mark?
        for m in l.marks {
            if let a = previous {
                let digits = max(cm(a.x).count,cm(m.x).count,cm(a.y).count,cm(m.y).count)
                if (m.x-a.x)*s < max(38,Double(digits)*7+17) { tight = true }
            }
            if (m.y-m.h+m.drop)*s < 33 { tight = true }
            previous = m
        }
        crowded = tight
    }
    func x(_ m:Mark)->Double { left+m.x*scale }
    func y(_ m:Mark)->Double { floor-m.y*scale }
}
struct Elevation:View {
    let layout:Layout
    let centre:Double
    let pulse:Int
    let preview:Bool
    @State private var selection = 0
    var body:some View {
        GeometryReader { geo in
            let p = Projection(layout,centre,geo.size)
            let marks = layout.marks
            let selected = min(selection,max(0,marks.count-1))
            let empty = marks.isEmpty
            ZStack(alignment:.topLeading) {
                Canvas { g,s in
                    let l = p.left, r = p.right, f = p.floor
                    let start = (s.width-max(layout.span,layout.wall)*p.scale)/2
                    let end = s.width-start
                    func line(_ x:Double,_ y:Double,_ x2:Double,_ y2:Double,_ color:Color,_ dash:[CGFloat] = []) {
                        var path = Path()
                        path.move(to:CGPoint(x:x,y:y))
                        path.addLine(to:CGPoint(x:x2,y:y2))
                        g.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:1,dash:dash))
                    }
                    func tag(_ title:String,_ x:Double,_ y:Double,_ color:Color) {
                        let text = g.resolve(Text(title).font(.system(size:11,weight:.semibold).monospacedDigit()).foregroundColor(color))
                        let w = text.measure(in:s).width+9
                        let cx = max(w/2+2,min(s.width-w/2-2,x))
                        g.fill(Path(roundedRect:CGRect(x:cx-w/2,y:y-8,width:w,height:16),cornerRadius:4),with:.color(ink))
                        g.draw(text,at:CGPoint(x:cx,y:y))
                    }
                    let rect = CGRect(x:l,y:1,width:r-l,height:f-1)
                    g.fill(Path(rect),with:.linearGradient(Gradient(colors:[Color(0x508982),Color(0x285052)]),startPoint:CGPoint(x:l,y:0),endPoint:CGPoint(x:r,y:f)))
                    for i in stride(from:l+14,to:r,by:14) { line(i,2,i,f,cream.opacity(0.05)) }
                    g.stroke(Path(rect),with:.color(cream.opacity(0.4)),lineWidth:1)
                    g.fill(Path(CGRect(x:l,y:f-6,width:r-l,height:6)),with:.color(cream.opacity(0.38)))
                    line(l,f-6,r,f-6,cream)
                    for i in stride(from:l,through:r,by:25) { line(i,f,i+6,f+7,brass.opacity(0.25)) }
                    line(l-12,f,r+12,f,brass)
                    tag("Floor",empty ? l-38:start-38,f,cream)
                    if empty { return }
                    line(l-12,p.mid,r+12,p.mid,cream,[5,4])
                    let cy = min(f-26,max(20,p.mid))
                    tag("Centre",start-36,cy-8,cream)
                    tag(cm(centre)+" cm",start-36,cy+8,cream)
                    tag("From floor",end+36,f-22,brass)
                    tag("From left",end+36,p.base+8,brass)
                    line(l,p.base,l,p.base-7,brass)
                    for (i,m) in marks.enumerated() where !p.crowded || i == selected {
                        let x = p.x(m)
                        line(l,p.base,x,p.base,brass)
                        line(x,p.crowded ? min(f,p.y(m)+4):f-10,x,p.base+3,brass)
                        line(x-3,f-4,x,f,brass)
                        line(x+3,f-4,x,f,brass)
                        line(x-4,p.base-3,x,p.base,brass)
                        line(x-4,p.base+3,x,p.base,brass)
                        tag(cm(m.x),x,p.base+13,brass)
                        if !p.crowded { tag(cm(m.y),x,f-22,brass) }
                    }
                }
                if empty {
                    Vacancy().frame(width:72,height:92).position(x:geo.size.width/2,y:83)
                }
                ForEach(marks.indices,id:\.self) { i in
                    let m = marks[i]
                    Hanging(index:i,pivot:m.drop/m.h,pulse:pulse,preview:preview)
                        .frame(width:m.w*p.scale,height:m.h*p.scale)
                        .position(x:p.x(m),y:p.mid)
                }
                ForEach(marks.indices,id:\.self) { i in
                    let m = marks[i]
                    if !p.crowded {
                        Rectangle().fill(brass.opacity(0.65)).frame(width:1,height:max(0,p.floor-p.y(m)-31))
                            .position(x:p.x(m),y:(p.floor-31+p.y(m))/2)
                    }
                    Nail().frame(width:8,height:8).position(x:p.x(m),y:p.y(m))
                }
                if p.crowded && !empty {
                    VStack(spacing:4) {
                        Text("Nail \(selected+1)")
                        Text("From floor")
                        Text(cm(marks[selected].y)+" cm").foregroundStyle(brass)
                        if marks.count > 1 {
                            Button("Next") { selection = (selected+1)%marks.count }
                        }
                    }.font(.system(size:11,weight:.bold)).position(x:geo.size.width-36,y:46)
                }
            }
        }
    }
}
