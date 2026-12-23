import SwiftUI

func pigment(_ rgb:Int)->Color {
    Color(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
}
struct Grain {
    var seed:UInt32 = 17
    mutating func next()->CGFloat {
        seed = seed &* 1664525 &+ 1013904223
        return CGFloat(seed)/4294967296
    }
}
struct Wall:View {
    var body:some View {
        Canvas { c,s in
            let rect = CGRect(origin:.zero,size:s)
            c.fill(Path(rect),with:.radialGradient(Gradient(colors:[pigment(0x38585a),pigment(0x203d42),pigment(0x10242a)]),center:CGPoint(x:s.width*0.34,y:s.height*0.28),startRadius:0,endRadius:s.width*0.91))
            var grain = Grain()
            for _ in 0..<Int(min(6400,s.width*s.height*0.031)) {
                let x = grain.next()*s.width, y = grain.next()*s.height
                let fleck = CGRect(x:x,y:y,width:0.5+grain.next()*3,height:grain.next()*2)
                c.fill(Path(ellipseIn:fleck),with:.color((grain.next()>0.5 ? chalk:.black).opacity(0.045)))
            }
            let pitch = min(88,s.width*0.22)
            for x in stride(from:pitch*0.45,to:s.width,by:max(1,pitch)) {
                c.fill(Path(CGRect(x:x,y:0,width:1,height:s.height)),with:.color(.black.opacity(0.12)))
                c.fill(Path(CGRect(x:x+1,y:0,width:1,height:s.height)),with:.color(chalk.opacity(0.04)))
            }
        }.drawingGroup()
    }
}
struct Plank:View {
    var thickness:CGFloat = 28
    var body:some View {
        Canvas { c,s in
            let w = s.width
            c.scaleBy(x:1,y:s.height/28)
            func band(_ y:CGFloat,_ h:CGFloat,_ colors:[Int]){
                c.fill(Path(CGRect(x:0,y:y,width:w,height:h)),with:.linearGradient(Gradient(colors:colors.map(pigment)),startPoint:.init(x:0,y:y),endPoint:.init(x:0,y:y+h)))
            }
            band(0,11,[0x614534,0xb38760,0xd8ac78])
            band(11,14,[0xf4ce97,0x9d6b48,0x825235,0x583222])
            band(25,3,[0x45291f,0x251d1a])
            var grain = Grain()
            for _ in 0..<64 {
                let x = grain.next()*w-45, y = grain.next()*23+1
                var p = Path()
                p.move(to:.init(x:x,y:y))
                p.addQuadCurve(to:.init(x:x+grain.next()*130,y:y),control:.init(x:x+28,y:y+grain.next()*4-2))
                c.stroke(p,with:.color((grain.next()>0.5 ? chalk:.black).opacity(0.18)),lineWidth:grain.next()+0.3)
            }
            for x in [10,w-13] {
                c.fill(Path(ellipseIn:CGRect(x:x,y:17,width:3,height:3)),with:.color(.black.opacity(0.55)))
            }
        }.frame(height:thickness).shadow(color:.black.opacity(0.65),radius:thickness*0.25,y:thickness*0.32)
    }
}
struct StillLife:View {
    var body:some View {
        Canvas { c,_ in
            func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ color:Color) {
                c.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(color))
            }
            for i in 0..<3 {
                let x = CGFloat(160+i*7), y = CGFloat(47-i*13)
                rect(x,y,132,15,7,pigment(0x786d5d))
                rect(x,y,132,12,6,pigment(i == 1 ? 0xaec0ae:0xe7d8b9))
                for t:CGFloat in [15,19,106,110] {rect(x+t,y,2,12,1,pigment(0xa45237))}
                rect(x+4,y+7,123,2,1,.black.opacity(0.14))
            }
            var stalk = c
            stalk.translateBy(x:127,y:42)
            stalk.rotate(by:.degrees(-16))
            stalk.fill(Path(roundedRect:CGRect(x:0,y:0,width:112,height:2),cornerRadius:1),with:.color(mint))
            for i in 0..<11 {
                var leaf = stalk
                leaf.translateBy(x:CGFloat(i*8+12),y:1)
                leaf.rotate(by:.degrees(i%2 == 0 ? -39:35))
                leaf.fill(Path(ellipseIn:CGRect(x:0,y:-5,width:25,height:10)),with:.color(pigment(i%2 == 0 ? 0x97bb83:0x547e60)))
            }
            var bowl = Path()
            bowl.move(to:.init(x:44,y:31))
            bowl.addCurve(to:.init(x:139,y:31),control1:.init(x:53,y:74),control2:.init(x:130,y:74))
            bowl.closeSubpath()
            c.fill(bowl,with:.linearGradient(Gradient(colors:[0x633625,0xd59151,0x8d4726,0x492419].map(pigment)),startPoint:.init(x:44,y:0),endPoint:.init(x:139,y:0)))
            rect(44,25,95,12,6,honey)
            rect(48,27,87,8,4,pigment(0x573225))
            c.fill(Path(ellipseIn:CGRect(x:56,y:20,width:70,height:15)),with:.color(chalk))
            var grain = Grain()
            for _ in 0..<100 {rect(66+grain.next()*49,19+grain.next()*12,2,2,1,grain.next()>0.5 ? .white:.brown.opacity(0.18))}
        }.frame(width:340,height:62).shadow(color:.black.opacity(0.35),radius:3,y:2)
    }
}
