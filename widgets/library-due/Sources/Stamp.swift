import SwiftUI

struct Impression: View {
    let words:String
    let tint:Color
    let size:CGFloat
    var body:some View {
        Text(words).font(.system(size:size,weight:.heavy,design:.monospaced))
            .foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.64)
            .padding(.horizontal,size*0.32).padding(.vertical,size*0.18)
            .overlay(RoundedRectangle(cornerRadius:2).stroke(tint,lineWidth:max(1,size*0.095)))
            .overlay {
                Canvas { context, bounds in
                    for i in 0..<95 {
                        let x = CGFloat((i*163 + i*i*7) % 997)/997 * bounds.width
                        let y = CGFloat((i*113 + i*i*3) % 389)/389 * bounds.height
                        context.fill(Path(ellipseIn:CGRect(x:x,y:y,width:CGFloat(i%4+1)*0.37,height:0.8)),with:.color(paper.opacity(0.48)))
                    }
                }
            }
            .mask(LinearGradient(colors:[.black,.black.opacity(0.79),.black,.black.opacity(0.88)], startPoint:.topLeading,endPoint:.bottomTrailing))
            .rotationEffect(.degrees(-3))
    }
}

struct RubberStamp:View {
    let height:CGFloat
    let shake:CGFloat
    let pressed:Bool
    let tint:Color
    var body:some View {
        let wood = LinearGradient(colors:[brown,Color(red:0.76,green:0.39,blue:0.17),gold,brown],startPoint:.leading,endPoint:.trailing)
        VStack(spacing:0) {
            ZStack(alignment:.top) {
                Capsule().fill(wood).frame(width:19,height:36)
                Ellipse().fill(wood).frame(width:39,height:24)
                    .overlay(Ellipse().stroke(brown,lineWidth:1))
                Capsule().fill(paper.opacity(0.55)).frame(width:13,height:3).offset(x:-4,y:4)
            }
            Capsule().fill(gold.gradient).frame(width:31,height:5)
            RoundedRectangle(cornerRadius:4).fill(wood).frame(width:104,height:15)
                .overlay(RoundedRectangle(cornerRadius:4).stroke(brown,lineWidth:1))
            Rectangle().fill(Color(white:0.16)).frame(width:98,height:6)
            Rectangle().fill(tint).frame(width:96,height:3)
        }
        .scaleEffect(x:pressed ? 1.04 : 1,y:pressed ? 0.86 : 1,anchor:.bottom)
        .shadow(color:.black.opacity(pressed ? 0.35 : 0.16),radius:pressed ? 2 : 5,y:3)
        .rotationEffect(.degrees(-3 + shake),anchor:.bottom)
        .offset(x:shake,y:height-22)
    }
}

struct StampPosition:PreferenceKey {
    static var defaultValue:[UUID:Anchor<CGRect>] { [:] }
    static func reduce(value:inout [UUID:Anchor<CGRect>],nextValue:()->[UUID:Anchor<CGRect>]) {
        value.merge(nextValue()){_,new in new}
    }
}
