import SwiftUI

let gold = Color(red:1,green:0.79,blue:0.43)
let silk = Color(red:1,green:0.93,blue:0.79)
let wine = Color(red:0.38,green:0.06,blue:0.16)
let sky = LinearGradient(colors:[Color(red:0.15,green:0.065,blue:0.18),Color(red:0.32,green:0.115,blue:0.25)],startPoint:.top,endPoint:.bottom)
let marks = ["moon.fill","leaf.fill","star.fill","fish.fill","sun.max.fill","heart.fill","bird.fill","cloud.fill"]
let names = ["Moon","Leaf","Star","Fish","Sun","Heart","Bird","Cloud"]

struct Lantern: View {
    var lit: Bool
    var mark: Int? = nil
    var accent = false
    var breezeGold = false
    var body: some View {
        Canvas { ctx, size in
            let scale = size.width/100
            ctx.scaleBy(x:scale,y:scale)
            func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ color:Color) {
                ctx.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(color))
            }
            let coral = Color(red:1,green:0.39,blue:0.32)
            let rim = lit || breezeGold ? gold : coral
            let center = CGPoint(x:50,y:40)
            box(49,0,2,95,0,gold)
            box(46,81,8,15,2,rim)
            box(45,77,10,6,3,gold)
            let body = Path(roundedRect:CGRect(x:9,y:10,width:82,height:60),cornerSize:CGSize(width:34,height:27))
            ctx.fill(body,with:.radialGradient(Gradient(colors:lit || breezeGold ? [silk,gold,coral,wine] : [coral,Color(red:0.89,green:0.16,blue:0.245),wine]),center:center,startRadius:9,endRadius:47))
            ctx.stroke(body,with:.color(accent ? silk : rim),lineWidth:accent ? 3 : 1.4)
            for w:CGFloat in [31,55,71] {
                let rib = Path(ellipseIn:CGRect(x:50-w/2,y:10,width:w,height:60))
                ctx.stroke(rib,with:.color(wine.opacity(0.32)),lineWidth:1.6)
            }
            for y:CGFloat in [6,65] {
                box(32,y,36,9,3,wine)
                box(34,y+1,32,3,1,gold)
                box(36,y+6,28,1,0,gold)
            }
            if let mark {
                box(28,18,44,44,22,silk)
                ctx.draw(Text(Image(systemName:marks[mark])).font(.system(size:23,weight:.bold)).foregroundColor(wine),at:center)
            } else if size.width > 28 {
                box(36,26,28,28,14,wine)
                ctx.stroke(Path(ellipseIn:CGRect(x:36,y:26,width:28,height:28)),with:.color(gold),lineWidth:1.5)
                var star = Path()
                for i in 0..<8 {
                    let angle = Double(i)*Double.pi/4
                    let radius = i%2 == 0 ? 10.0 : 4.0
                    let p = CGPoint(x:50+radius*cos(angle),y:40+radius*sin(angle))
                    if i == 0 { star.move(to:p) } else { star.addLine(to:p) }
                }
                ctx.fill(star,with:.color(gold))
            }
        }
        .shadow(color:lit || accent ? gold.opacity(0.65) : .clear,radius:6)
    }
}

struct Slide: AnimatableModifier {
    var slot: CGFloat
    let pitch: CGFloat
    let lane: CGFloat
    var animatableData: CGFloat {
        get { slot }
        set { slot = newValue }
    }
    func body(content: Content) -> some View {
        let u = (slot+0.5)/4
        let arc = sin(.pi * (slot - floor(slot)))
        return content.offset(x:pitch*(slot+0.5),y:32*u*(1-u)+lane*arc)
    }
}
