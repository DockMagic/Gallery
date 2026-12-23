import SwiftUI

func yearAngle(_ date:Date)->Double {
    let day = cal.ordinality(of:.day,in:.year,for:date) ?? 1
    let length = cal.range(of:.day,in:.year,for:date)?.count ?? 365
    return Double(day-1)*2*Double.pi/Double(length)
}
struct Wheel:View {
    let items:[Peak]
    let selected:Peak
    let now:Date
    let note:(Peak)->Note
    let pick:(Peak)->Void
    @State private var hover:String?
    func point(_ angle:Double,_ k:Double=1)->CGPoint {
        CGPoint(x:253+158*k*sin(angle),y:148-96*k*cos(angle))
    }
    func anchor(_ p:Peak)->CGPoint {
        switch p.name {
        case "Quadrantids": return CGPoint(x:314,y:20)
        case "Lyrids": return CGPoint(x:454,y:224)
        case "Eta Aquariids": return CGPoint(x:359,y:267)
        case "S. Delta Aquariids": return CGPoint(x:203,y:276)
        case "Perseids": return CGPoint(x:73,y:238)
        case "Orionids": return CGPoint(x:54,y:152)
        case "Leonids": return CGPoint(x:58,y:87)
        case "Geminids": return CGPoint(x:100,y:40)
        default: return CGPoint(x:193,y:16)
        }
    }
    var body:some View {
        ZStack {
            Canvas {g,_ in
                for i in 0..<120 {
                    let a=Double(i)*Double.pi/60
                    crayon(&g,point(a,1+sin(a*21)*0.009),point(a+0.052,1+sin((a+0.052)*21)*0.009),blue,2.4)
                }
                let year = yearOf(selected.evening)
                for month in 1...12 {
                    if let date=cal.date(from:DateComponents(year:year,month:month,day:1)) {
                        let angle=yearAngle(date)
                        crayon(&g,point(angle,0.95),point(angle,1.06),cream,2)
                        let m = point(angle+0.24,0.76)
                        let marker = point(yearAngle(now),0.76)
                        let near = yearOf(now)==year && hypot(m.x-marker.x,m.y-marker.y)<21
                        let shifted = angle+0.24+(yearAngle(now)>angle+0.24 ? -0.22 : 0.22)
                        g.draw(Text(cal.shortMonthSymbols[month-1]).font(chalk(12)).foregroundColor(blue),at:near ? point(shifted,0.72) : m)
                    }
                }
                for p in items {
                    crayon(&g,point(yearAngle(p.evening)),anchor(p),p.id==selected.id ? butter : blue.opacity(0.6),1.5)
                }
                if yearOf(now)==year {
                    let a=yearAngle(now)
                    crayon(&g,point(a,0.54),point(a,0.95),rose,2.6)
                    let q = point(a,1)
                    g.fill(Path(ellipseIn:CGRect(x:q.x-4,y:q.y-4,width:8,height:8)),with:.color(rose))
                    let v = point(a,0.46)
                    g.fill(Path(roundedRect:CGRect(x:v.x-22,y:v.y-10,width:44,height:20),cornerRadius:5),with:.color(paper))
                    g.draw(Text("Today").font(chalk(13)).foregroundColor(rose),at:v)
                }
            }
            VStack(spacing:0) {
                Text(String(yearOf(selected.evening))).font(chalk(24)).foregroundStyle(cream)
                if yearOf(now) != yearOf(selected.evening) {
                    Text("Today · "+cal.shortMonthSymbols[cal.component(.month,from:now)-1]+" "+String(cal.component(.day,from:now))+", "+String(yearOf(now))).font(chalk(12)).foregroundStyle(rose)
                }
            }
            ForEach(items){p in
                let active = selected.id==p.id
                let n=note(p)
                Button {pick(p)} label:{
                    HStack(spacing:3) {
                        Moon(peak:p).frame(width:21,height:21)
                        VStack(alignment:.leading,spacing:-2){
                            Text(p.name).font(chalk(14)).foregroundStyle(active ? butter : cream)
                            HStack(spacing:3){
                                Text(p.label).font(.system(size:11,weight:.bold,design:.rounded)).foregroundStyle(blue)
                                if n.count != nil {Image(systemName:"pencil").foregroundStyle(mint)}
                                if let t=n.alarm,t>now {Image(systemName:"bell.fill").foregroundStyle(butter)}
                            }.font(.system(size:10))
                        }
                    }.padding(.horizontal,2).background(paper).contentShape(Rectangle())
                }.buttonStyle(.plain).position(anchor(p)).onHover{hover=$0 ? p.id:nil}
                Button {pick(p)} label:{
                    Canvas {g,_ in
                        let r=p.radius
                        if active || hover==p.id {
                            let d=r+3
                            g.stroke(Path(ellipseIn:CGRect(x:19-d,y:19-d,width:d*2,height:d*2)),with:.color(cream),style:StrokeStyle(lineWidth:1.5,dash:[4,2]))
                        }
                        star(&g,19,19,r,butter)
                    }.frame(width:38,height:38).contentShape(Circle().inset(by:max(0,17-p.radius)))
                }.buttonStyle(.plain).accessibilityLabel(p.name).position(point(yearAngle(p.evening)))
            }
        }.frame(width:506,height:296)
    }
}
