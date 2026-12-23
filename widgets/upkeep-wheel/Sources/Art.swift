import SwiftUI

extension Color {
    init(_ hex:Int){ self.init(red:Double(hex>>16)/255,green:Double(hex>>8&255)/255,blue:Double(hex&255)/255) }
}
let ink=Color(0x163e40), paper=Color(0xfff1cf), rust=Color(0xa73321), gold=Color(0xfec367)
let palette=[0x366486,0x417e9a,0x327873,0x447952,0x638039,0xa86b22,0xb74f29,0xc0642b,0x9c4528,0x823b32,0x694655,0x405575]

struct Scene:View {
    let month:Int
    var small=false
    var body:some View {
        Canvas { g,size in
            let scale=size.width/200
            g.scaleBy(x:scale,y:scale)
            let winter=month==12 || month<3, spring=(3...5).contains(month), fall=(9...11).contains(month)
            let sky=Color(winter ? 0x80b5ce : fall ? 0xf8ae6b : 0x72c8cd)
            let leaf=Color(fall ? 0xc75924 : spring ? 0xee9483 : winter ? 0x275864 : 0x367051)
            let field=Color(winter ? 0xdcecf0 : fall ? 0xe3a441 : 0x9bb657)
            func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color){
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
            }
            func paint(_ pts:[CGFloat],_ color:Color){
                var p=Path()
                for i in stride(from:0,to:pts.count,by:2) {
                    let pt=CGPoint(x:pts[i],y:pts[i+1])
                    if i==0 {p.move(to:pt)} else {p.addLine(to:pt)}
                }
                p.closeSubpath();g.fill(p,with:.color(color))
            }
            g.fill(Path(CGRect(x:0,y:0,width:200,height:200)),with:.linearGradient(Gradient(colors:[sky,paper]),startPoint:.zero,endPoint:CGPoint(x:0,y:160)))
            oval(44,28,36,36,Color(0xffda77))
            oval(46,28,32,32,Color(0xffed9c))
            oval(82,26,72,5,paper.opacity(0.65))
            oval(101,21,28,9,paper.opacity(0.6))
            oval(-60,98,255,143,Color(0x669793))
            oval(55,110,200,98,Color(0x45695a))
            oval(-30,132,260,100,field)
            for (x,y,k):(CGFloat,CGFloat,CGFloat) in [(27,78,1),(173,62,1.1),(155,92,0.72)] {
                paint([x-4,144,x,y,x+4,144],Color(0x56382a))
                for i in 0..<3 {
                    let a=y+CGFloat(2-i)*15
                    if winter {
                        paint([x-25*k,a+35,x,a-15,x+26*k,a+35,x+6,a+30,x,a+36],leaf)
                        paint([x-17*k,a+19,x,a-15,x+15*k,a+14,x,a+5],.white)
                    } else {
                        oval(x-22*k,a-13,46*k,43,leaf)
                        oval(x-22*k,a-16,29*k,26,gold.opacity(0.48))
                    }
                }
            }
            if small { g.translateBy(x:-25,y:-24);g.scaleBy(x:1.25,y:1.25) }
            oval(34,141,132,17,ink.opacity(0.3))
            paint([85,145,101,145,132,177,152,205,74,205,99,175],Color(0xd19a68))
            paint([119,81,119,45,132,45,132,81],Color(0x72372a))
            paint([116,48,116,41,135,41,135,48],ink)
            paint([48,148,48,95,85,55,149,96,148,146],Color(0xcd803e))
            paint([48,148,48,95,84,55,119,95,118,148],Color(0xffdb8a))
            paint([48,116,48,95,84,55,149,96,148,111,115,109,83,76],Color(0x833826).opacity(0.37))
            paint([33,103,82,44,126,52,161,105,116,105,83,66,41,108],ink)
            paint([35,98,82,43,128,49,158,99,117,97,83,57],Color(0xb23c22))
            paint([42,90,82,43,128,49,153,89,120,84,84,52],Color(0xe46532))
            for i in 0..<5 {
                let y=CGFloat(i)*9
                paint([90+y*0.8,52+y,126+y*0.66,55+y,129+y*0.66,58+y],Color(0x992e20).opacity(0.6))
            }
            if winter {
                paint([33,98,78,40,128,45,156,87,136,78,131,83,118,68,110,70,84,51],.white)
                oval(114,38,23,7,.white)
            }
            paint([72,148,72,111,94,110,95,148],ink)
            oval(72,101,22,22,ink)
            oval(88,128,4,4,gold)
            for x:CGFloat in [53,99,129] {
                paint([x,111,x+14,110,x+14,132,x,132],ink)
                if !small {
                    for i:CGFloat in [2,8] { for j:CGFloat in [113,122] {oval(x+i,j,4.5,8,Color(0xffcf58))} }
                }
            }
            oval(77,78,12,12,ink)
            oval(80,81,6,6,gold)
            if !small || size.width>29 {
                for i in 0..<34 {
                    let x=CGFloat(i*73%198),y=CGFloat(i*13%37+151)
                    oval(x,y,9,2,ink.opacity(0.17))
                    if x<68 || x>140 {oval(x,y-4,4,5,winter ? .white : spring ? Color.pink : gold)}
                }
                if winter {for i in 0..<30 {oval(CGFloat(i*57%198),CGFloat(i*31%99),3,3,.white)}}
                for i in 0..<(small ? 370 : 1300) {oval(CGFloat(i*179%201),CGFloat((i*i*41+i*13)%199),CGFloat(i%5+1),1.2,(i%2==0 ? Color.white : ink).opacity(0.09))}
            }
        }.clipShape(Circle())
    }
}
let leafGreen=Color(0x23823b)
struct Wheel:View {
    var entries:[Entry]
    var today:Day
    var turns:Int
    var large=false
    var selected:Int?=nil
    var finishedMonth:Int?
    // A 30° turn peaks near 34° before the rim catches.
    var click:Animation? {reduced ? nil : .spring(response:0.39,dampingFraction:0.54,blendDuration:0)}
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        GeometryReader { geo in
            let w=geo.size.width
            let center=w*(large ? 0.62 : w<35 ? 0.73 : 0.62)
            ZStack {
                Circle().fill(ink).padding(w*0.011).offset(y:w*0.009)
                Circle().fill(gold).padding(w*0.018)
                Canvas { g,s in
                    let r=s.width/2
                    g.translateBy(x:r,y:r)
                    g.scaleBy(x:r/160,y:r/160)
                    for i in 0..<12 {
                        let m=i+1
                        let jobs=entries.filter{$0.due.month==m}
                        let late=jobs.contains{$0.due<today}
                        let color=m==finishedMonth ? leafGreen : Color(palette[i])
                        func arc(_ radius:CGFloat,_ width:CGFloat,_ a:Double,_ b:Double,_ tint:Color){
                            var p=Path()
                            p.addArc(center:.zero,radius:radius,startAngle:.degrees(a-90),endAngle:.degrees(b-90),clockwise:false)
                            g.stroke(p,with:.color(tint),lineWidth:width)
                        }
                        arc(118,66,-14.5,14.5,color)
                        arc(148,6,-14.5,14.5,.black.opacity(0.22))
                        arc(144,2,-14,14,.white.opacity(0.44))
                        if large || s.width>45 {
                            for n in 0..<55 {
                                let a=Double((n*17+i)%23)-14
                                arc(CGFloat(102+(n*19+i)%49),CGFloat(n%3+1),a,a+Double(n%7+1),(n%2==0 ? Color.white : ink).opacity(0.082))
                            }
                            for a in [-12.0,12.0] {arc(134,4,a,a+1.5,paper.opacity(0.67))}
                        }
                        if !jobs.isEmpty {
                            if !large || jobs.count<=3 {
                                let n=large ? jobs.count : 1
                                let d:CGFloat=large ? 9 : min(46,40+CGFloat(jobs.count)*2)
                                for j in 0..<n {
                                    let x=(CGFloat(j)-CGFloat(n-1)/2)*13
                                    let y:CGFloat=large ? -110 : -126
                                    let rect=CGRect(x:x-d/2,y:y-d/2,width:d,height:d)
                                    g.fill(Path(ellipseIn:rect.offsetBy(dx:0,dy:2)),with:.color(ink))
                                    g.fill(Path(ellipseIn:rect),with:.color(paper))
                                    g.fill(Path(ellipseIn:rect.insetBy(dx:d*0.13,dy:d*0.13)),with:.color((large ? jobs[j].due<today : late) ? Color(0xf03a23) : gold))
                                }
                            }
                        }
                        g.rotate(by:.degrees(30))
                    }
                    arcRing(&g,100)
                }
                .rotationEffect(.degrees(Double(turns)*30))
                .animation(click,value:turns)
                Scene(month:today.month,small:!large).frame(width:center,height:center)
                // Keep the confirmation in the stationary hub, independent of rim angle.
                if !large && finishedMonth != nil {
                    let diameter = max(center, min(12, w * 0.85))
                    Circle()
                        .fill(LinearGradient(colors:[Color(0x37ad48),leafGreen],startPoint:.top,endPoint:.bottom))
                        .overlay(Circle().strokeBorder(paper,lineWidth:max(0.8,diameter*0.045)))
                        .overlay {
                            Path { tick in
                                tick.move(to:CGPoint(x:diameter*0.23,y:diameter*0.51))
                                tick.addLine(to:CGPoint(x:diameter*0.42,y:diameter*0.70))
                                tick.addLine(to:CGPoint(x:diameter*0.77,y:diameter*0.30))
                            }.stroke(.white,style:StrokeStyle(lineWidth:diameter*0.125,lineCap:.round,lineJoin:.round))
                        }
                        .frame(width:diameter,height:diameter)
                        .accessibilityLabel("Job completed")
                }
                if large {
                    ForEach(0..<12,id:\.self){ i in
                        let m=i+1
                        let group=entries.filter{$0.due.month==m}
                        let count=group.count
                        let angle=Double(turns+i)*30
                        Text((finishedMonth==m ? "✓" : "")+months[i]).font(.system(size:finishedMonth==m ? 12 : 14,weight:.bold,design:.serif))
                            .foregroundStyle(selected==m ? ink : Color.white)
                            .frame(width:35,height:19).background(selected==m ? paper : .clear,in:Capsule())
                            .rotationEffect(.degrees(-angle)).offset(y:-w*0.425).rotationEffect(.degrees(angle))
                        if count>3 {
                            Text("+\(count)").font(.system(size:10,weight:.bold)).foregroundStyle(.white).padding(.horizontal,3).background(group.contains{$0.due<today} ? rust : ink,in:Capsule())
                                .rotationEffect(.degrees(-angle)).offset(y:-w*0.345).rotationEffect(.degrees(angle))
                        }
                    }.animation(click,value:turns)
                }
            }
        }.aspectRatio(1,contentMode:.fit)
    }
    func arcRing(_ g:inout GraphicsContext,_ r:CGFloat){
        g.stroke(Path(ellipseIn:CGRect(x:-r,y:-r,width:r*2,height:r*2)),with:.color(gold),lineWidth:5)
    }
}
