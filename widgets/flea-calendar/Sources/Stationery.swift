import SwiftUI

struct Leaf:View {
    var spine:CGFloat
    var tint:Color = teal
    var body:some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.color(paper))
            g.fill(Path(CGRect(x:0,y:0,width:spine,height:h)),with:.color(tint))
            var stitches = Path()
            stitches.move(to:.init(x:spine*0.55,y:1))
            stitches.addLine(to:.init(x:spine*0.55,y:h))
            g.stroke(stitches,with:.color(paper.opacity(0.9)),style:StrokeStyle(lineWidth:min(1.5,spine/4),lineCap:.round,dash:[max(1.5,spine*0.48),max(2,spine*0.45)]))
            g.fill(Path(CGRect(x:spine+1,y:0,width:1,height:h)),with:.color(coral.opacity(0.45)))
            let step = min(24,h/5)
            for i in 1...max(1,Int(h/max(1,step))) {
                g.fill(Path(CGRect(x:spine,y:CGFloat(i)*step,width:w-spine,height:0.7)),with:.color(teal.opacity(h > 150 ? 0.11 : 0.23)))
            }
            guard w > 12 else { return }
            for i in 0..<3 {
                let d = min(15,h*0.14)
                let paw = Image(systemName:"pawprint.fill")
                var mark = g.resolve(paw)
                mark.shading = .color(tint.opacity(0.23))
                g.draw(mark,in:CGRect(x:w-d*(1.2+CGFloat(i)*1.15),y:(h > 150 ? 22 : h*0.08)+(i == 1 ? d*0.7 : 0),width:d,height:d))
            }
        }
    }
}
struct Art {
    let color:Color
    let icon:String
    init(_ kind:String) {
        switch kind {
        case "Flea drops": color = teal; icon = "drop.fill"
        case "Worming": color = Color(red:0.46,green:0.29,blue:0.65); icon = "pills.fill"
        case "Vaccine": color = coral; icon = "syringe.fill"
        default: color = Color(red:0.22,green:0.36,blue:0.63); icon = "pawprint.fill"
        }
    }
}
struct Ticket:ViewModifier {
    let color:Color
    func body(content:Content) -> some View {
        content.background(paper,in:RoundedRectangle(cornerRadius:5))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(color.opacity(0.8),style:StrokeStyle(lineWidth:1.2,lineCap:.round,dash:[0.6,3])))
    }
}
extension View {
    func ruled() -> some View {
        padding(.vertical,4).frame(maxWidth:.infinity,alignment:.leading)
            .overlay(alignment:.bottom){ Rectangle().fill(teal.opacity(0.3)).frame(height:1) }
    }
    func sheet(_ tint:Color = teal) -> some View {
        padding(12).padding(.leading,8).background(Color.white.opacity(0.94))
            .overlay(alignment:.leading){ Leaf(spine:6,tint:tint).frame(width:9).clipped() }
            .clipShape(RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(tint.opacity(0.35)))
            .shadow(color:ink.opacity(0.14),radius:1,y:2)
    }
}
struct Seat:View {
    let size:CGFloat
    var kind:String = ""
    var body:some View {
        let art = Art(kind)
        Circle().fill(paper).overlay(Circle().strokeBorder(art.color,style:StrokeStyle(lineWidth:1,dash:[2,1.5])))
            .overlay(Image(systemName:art.icon).font(.system(size:size*0.56,weight:.bold)).foregroundStyle(art.color))
            .frame(width:size,height:size)
    }
}
struct PressSeal:View {
    let kind:String
    let size:CGFloat
    let animate:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var flat = false
    var body:some View {
        let art = Art(kind)
        let lifted = animate && !reduce && !flat
        ZStack {
            Circle().fill(art.color.gradient)
            Circle().strokeBorder(paper,lineWidth:1.5).padding(size*0.08)
            Image(systemName:art.icon).font(.system(size:size*0.48,weight:.bold)).foregroundStyle(paper)
            Rectangle().fill(LinearGradient(colors:[.white,mint],startPoint:.top,endPoint:.bottom))
                .frame(width:size*1.5,height:size)
                .shadow(color:ink.opacity(0.5),radius:2,y:2)
                .offset(y:lifted ? -size*0.52 : -size*1.1).rotationEffect(.degrees(45))
        }.frame(width:size,height:size).clipShape(Circle())
        .rotationEffect(.degrees(kind == "Worming" ? 12 : -10))
        .shadow(color:ink.opacity(0.28),radius:lifted ? 4 : 1,y:lifted ? 5 : 1)
        .rotation3DEffect(.degrees(lifted ? 58 : 0),axis:(1,1,0),anchor:.bottomLeading)
        .scaleEffect(lifted ? 1.16 : 1)
        .onAppear { if lifted { withAnimation(.easeOut(duration:0.48)){flat = true} } }
    }
}
struct GivenBox:View {
    let day:String
    let kind:String
    var compact = false
    var animate = false
    var body:some View {
        let art = Art(kind)
        VStack(spacing:3) {
            if !compact { Text("GIVEN").tracking(1.5).font(.system(size:10,weight:.bold)) }
            PressSeal(kind:kind,size:compact ? 32 : 44,animate:animate).id(day)
            Text(day).font(.system(size:12,weight:.bold,design:.rounded)).monospacedDigit()
        }.foregroundStyle(art.color).frame(width:96).padding(.vertical,6).modifier(Ticket(color:art.color))
    }
}
