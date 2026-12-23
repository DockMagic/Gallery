import SwiftUI

extension Gear {
    var emblem: String {
        let s = name.lowercased()
        if s.contains("kit") || s.contains("shirt") || s == "pe" { return "tshirt.fill" }
        if s.contains("water") || s.contains("bottle") { return "drop.fill" }
        if s.contains("book") { return "book.fill" }
        if s.contains("lunch") || s.contains("snack") { return "fork.knife" }
        if s.contains("form") || s.contains("letter") { return "doc.text.fill" }
        return once == nil ? "star.fill" : "calendar"
    }
    var cloth: Color {
        switch emblem {
        case "tshirt.fill": return Color(red:1,green:0.68,blue:0.49)
        case "drop.fill": return Color(red:0.58,green:0.84,blue:0.98)
        case "book.fill": return Color(red:0.8,green:0.76,blue:1)
        case "fork.knife": return mango
        default: return once == nil ? mint : linen
        }
    }
}

struct Weave: View {
    var body: some View {
        Canvas { ctx,s in
            var warp = Path(), weft = Path()
            for x in stride(from:0.0,to:s.width,by:2) {
                warp.move(to:.init(x:x,y:0))
                warp.addLine(to:.init(x:x+1,y:s.height))
            }
            for y in stride(from:0.0,to:s.height,by:2) {
                weft.move(to:.init(x:0,y:y))
                weft.addLine(to:.init(x:s.width,y:y))
            }
            ctx.stroke(warp,with:.color(.black.opacity(0.15)),lineWidth:0.65)
            ctx.stroke(weft,with:.color(.white.opacity(0.35)),lineWidth:0.75)
        }.allowsHitTesting(false)
    }
}

struct Fabric: View {
    var color: Color
    var radius: CGFloat
    var seam: Color = pine.opacity(0.58)
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:radius)
        shape.fill(LinearGradient(colors:[color,color.opacity(0.85)],startPoint:.top,endPoint:.bottom))
            .background(color,in:shape)
            .overlay(Weave().clipShape(shape))
            .overlay(shape.inset(by:min(3,radius*0.5)).stroke(seam,style:StrokeStyle(lineWidth:0.9,lineCap:.round,dash:[2.2,2.3])))
            .shadow(color:.black.opacity(0.36),radius:1,y:1.6)
    }
}
struct Patch: View {
    let item: Gear
    let packed: Bool
    var body: some View {
        HStack(spacing:9) {
            Image(systemName:item.emblem).font(.system(size:14,weight:.bold)).foregroundStyle(item.cloth)
                .frame(width:26,height:26).background(pine,in:RoundedRectangle(cornerRadius:7)).rotationEffect(.degrees(-6))
            Text(item.name).multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
            if item.once != nil { Image(systemName:"calendar") }
            if packed { Image(systemName:"checkmark").font(.system(size:16,weight:.heavy)) }
        }.font(.system(size:14,weight:.bold,design:.rounded)).foregroundStyle(pine)
            .padding(.horizontal,11).padding(.vertical,6)
            .background(Fabric(color:packed ? mint : item.cloth,radius:6))
    }
}

struct Satchel: View {
    var shut: Bool
    var size: CGFloat
    var tiny = false
    var contents: [Gear] = []
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        ZStack {
            if tiny {
                RoundedRectangle(cornerRadius:10).stroke(linen,lineWidth:8)
                    .frame(width:40,height:25).offset(y:-29)
                RoundedRectangle(cornerRadius:13).fill(mango).frame(width:96,height:66).offset(y:11)
                RoundedRectangle(cornerRadius:10).fill(leather).frame(width:96,height:39).offset(y:-5)
                RoundedRectangle(cornerRadius:9).fill(Color(red:0.96,green:0.48,blue:0.14))
                    .frame(width:96,height:34).offset(y:-8)
                ForEach([-1,1],id: \.self) { i in
                    ZStack {
                        Capsule().fill(Color(red:0.33,green:0.13,blue:0.07)).frame(width:15,height:59)
                        RoundedRectangle(cornerRadius:3).stroke(linen,lineWidth:5).frame(width:21,height:16).offset(y:8)
                    }.offset(x:CGFloat(i)*27,y:6)
                }
                if shut { Image(systemName:"checkmark").font(.system(size:27,weight:.black)).foregroundStyle(pine) }
            } else {
                Capsule().stroke(leather,lineWidth:5).frame(width:40,height:19).offset(y:shut ? -32 : -34)
                if !shut {
                    Fabric(color:Color(red:0.82,green:0.39,blue:0.16),radius:11,seam:linen)
                        .frame(width:80,height:32).offset(y:-27)
                    ForEach([-1,1],id:\.self) { i in
                        Capsule().fill(leather).frame(width:10,height:24)
                            .overlay(Circle().fill(mango).frame(width:4).offset(y:-6)).offset(x:CGFloat(i)*24,y:-31)
                    }
                }
                Canvas { ctx,_ in
                    func outline(_ points:[CGPoint]) -> Path {
                        var path = Path()
                        path.addLines(points)
                        path.closeSubpath()
                        return path
                    }
                    func ring(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat) -> Path {
                        Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
                    }
                    let dark = Color(red:0.19,green:0.08,blue:0.06)
                    let shell = ring(2,18,96,72,19)
                    ctx.fill(shell,with:.linearGradient(Gradient(colors:[leather,mango,leather]),startPoint:.init(x:0,y:45),endPoint:.init(x:100,y:45)))
                    let mouth = ring(5,20,90,54,16)
                    ctx.fill(mouth,with:.linearGradient(Gradient(colors:[.black,dark,leather]),startPoint:.init(x:50,y:19),endPoint:.init(x:50,y:80)))
                    for x:CGFloat in [6,94] {
                        let dir:CGFloat = x < 50 ? 1 : -1
                        let fold = outline([.init(x:x+dir*8,y:25),.init(x:x+dir*16,y:42),.init(x:x+dir*11,y:67),.init(x:x,y:57),.init(x:x,y:34)])
                        ctx.fill(fold,with:.color(leather))
                        ctx.stroke(fold,with:.color(dark),lineWidth:1)
                    }
                    ctx.stroke(mouth,with:.color(mango),lineWidth:3)
                    ctx.stroke(ring(8,23,84,48,14),with:.color(linen.opacity(0.6)),style:StrokeStyle(lineWidth:1,dash:[2,2]))
                }.frame(width:100,height:92)
                let visible = Array(contents.suffix(3))
                ForEach(visible.indices,id:\.self) { i in
                    let item = visible[i]
                    let x = CGFloat(i) - CGFloat(visible.count-1)/2
                    Image(systemName:item.emblem).font(.system(size:14,weight:.bold)).foregroundStyle(pine)
                        .frame(width:25,height:24).background(Fabric(color:item.cloth,radius:5))
                        .rotationEffect(.degrees(Double(x)*14-7)).offset(x:x*21,y:i%2 == 0 ? 1 : -5)
                }
                Fabric(color:mango,radius:9).frame(width:84,height:23).offset(y:30)
                Fabric(color:Color(red:0.94,green:0.48,blue:0.18),radius:12,seam:linen)
                    .frame(width:91,height:54).rotation3DEffect(.degrees(shut ? 0 : 99),axis:(x:1,y:0,z:0),anchor:.top,perspective:0.3)
                    .opacity(shut ? 1 : 0).offset(y:1)
                ForEach([-1,1],id:\.self) { i in
                    ZStack {
                        Capsule().fill(leather).frame(width:11,height:shut ? 60 : 22)
                        RoundedRectangle(cornerRadius:3).stroke(linen,lineWidth:2.4).frame(width:14,height:10).offset(y:shut ? 17 : -3)
                    }.offset(x:CGFloat(i)*24,y:shut ? 6 : 31)
                }
                if shut { Image(systemName:"checkmark.seal.fill").font(.system(size:29)).foregroundStyle(pine,linen) }
            }
        }.frame(width:100,height:92).scaleEffect(size/100).frame(width:size,height:size*0.92)
        .animation(reduce ? nil : .easeInOut(duration:0.23).delay(shut ? 0.29 : 0),value:shut)
    }
}
