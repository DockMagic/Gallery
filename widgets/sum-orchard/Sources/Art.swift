import SwiftUI

struct Grove: View {
    var body: some View {
        Canvas { ctx,_ in
            func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color) {
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
            }
            oval(161,15,74,74,Color.yellow)
            for x:CGFloat in [96,300] {
                let trunk = Path(roundedRect:CGRect(x:x-11,y:115,width:22,height:102),cornerRadius:8)
                ctx.fill(trunk,with:.color(Color.brown))
                ctx.stroke(trunk,with:.color(ink),lineWidth:4)
                for d:CGFloat in [4,0] {
                    let color = d > 0 ? ink : green
                    for (a,b,r) in [(-43,66,46),(0,54,47),(43,66,46),(-54,110,36),(54,110,36),(0,112,50)] {
                        let s = CGFloat(r)+d
                        oval(x+CGFloat(a)-s,CGFloat(b)-s,2*s,2*s,color)
                    }
                }
                for a:CGFloat in [-76,-20,20,76] {
                    oval(x+a-5,81,10,6,lime)
                    oval(x+a-1,74,5,5,lime)
                }
            }
            oval(-120,179,520,240,lime)
            oval(38,189,518,280,Color(red:0.49,green:0.78,blue:0.24))
            for (a,b) in [(29,231),(55,205),(349,213),(373,244),(47,267),(336,272)] {
                let x = CGFloat(a), y = CGFloat(b)
                for j in 0..<5 {
                    let t = CGFloat(j)*2*CGFloat.pi/5
                    oval(x+5*cos(t)-4,y+5*sin(t)-4,8,8,paper)
                }
                oval(x-3,y-3,6,6,orange)
            }
            oval(78,269,240,20,ink.opacity(0.22))
        }.background(Color(red:0.75,green:0.92,blue:0.89))
        .clipShape(RoundedRectangle(cornerRadius:18))
        .overlay(RoundedRectangle(cornerRadius:18).strokeBorder(ink,lineWidth:3))
    }
}

struct Citrus: View {
    let value: Int
    let size: CGFloat
    var body: some View {
        ZStack {
            Capsule().fill(lime).overlay(Capsule().stroke(ink,lineWidth:2.5))
                .frame(width:size*0.36,height:size*0.17)
                .rotationEffect(.degrees(-28)).offset(x:size*0.16,y:-size*0.49)
            Circle().fill(orange)
            Circle().strokeBorder(ink,lineWidth:size*0.07)
            Circle().trim(from:0.59,to:0.70).stroke(paper,style:StrokeStyle(lineWidth:2.5,lineCap:.round)).padding(size*0.136)
            if value > 0 { Text("\(value)").font(heavy(max(10,size*0.45))).fixedSize().offset(y:1) }
        }.frame(width:size,height:size)
    }
}

struct Crate: View {
    let total: Int
    let target: Int
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius:15).fill(orange)
                .overlay(RoundedRectangle(cornerRadius:15).stroke(ink,lineWidth:4))
                .frame(width:214,height:56)
            HStack(spacing:143) {
                ForEach(0..<2,id:\.self) { _ in
                    VStack(spacing:9) {
                        ForEach(0..<3,id:\.self) { _ in Capsule().fill(ink).frame(width:34,height:3) }
                    }
                }
            }.offset(y:4)
            Capsule().fill(Color.yellow).overlay(Capsule().stroke(ink,lineWidth:4))
                .frame(width:232,height:13).offset(y:-26)
            HStack(spacing:7) {
                Text("\(total)").font(heavy(27))
                Text("of").font(heavy(14))
                Text("\(target)").font(heavy(27))
            }.frame(width:128,height:40).background(paper,in:Capsule())
                .overlay(Capsule().stroke(ink,lineWidth:3)).offset(y:4)
        }.frame(width:236,height:68)
    }
}
