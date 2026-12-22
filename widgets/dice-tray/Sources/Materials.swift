import SwiftUI

struct Grain: View {
    var body: some View {
        Canvas { c,s in
            var seed: UInt64 = 7901
            func fraction() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1
                return CGFloat(seed >> 40)/16777216
            }
            for i in 0..<2 {
                var dust = Path()
                for _ in 0..<Int(s.width*s.height/10) {
                    let x = fraction()*s.width, y = fraction()*s.height
                    dust.move(to:CGPoint(x:x,y:y))
                    dust.addLine(to:CGPoint(x:x+fraction()*1.9-0.7,y:y+fraction()*1.2))
                }
                c.stroke(dust,with:.color(i == 0 ? .white.opacity(0.13) : .black.opacity(0.25)),lineWidth:0.66)
            }
        }.allowsHitTesting(false)
    }
}

struct Leather: View {
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(ink:0x752b3b),Color(ink:0x420d1e),Color(ink:0x591429),Color(ink:0x300d18)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Grain()
            RoundedRectangle(cornerRadius:15).strokeBorder(Color(ink:0xffb78f,alpha:0.31),lineWidth:1.5)
            RoundedRectangle(cornerRadius:11).strokeBorder(.black.opacity(0.45),lineWidth:2).padding(6)
            RoundedRectangle(cornerRadius:11).strokeBorder(Color(ink:0xf0b68a,alpha:0.64),style:StrokeStyle(lineWidth:1,lineCap:.round,dash:[4,4])).padding(6.5)
        }
    }
}

struct Felt: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius:18)
                .fill(RadialGradient(colors:[Color(ink:0x247051),Color(ink:0x10523e),Color(ink:0x072d26)],center:UnitPoint(x:0.46,y:0.33),startRadius:6,endRadius:303))
            Grain().clipShape(RoundedRectangle(cornerRadius:18))
            RoundedRectangle(cornerRadius:18).fill(.clear.shadow(.inner(color:.black.opacity(0.8),radius:9,x:0,y:5)))
            RoundedRectangle(cornerRadius:18).strokeBorder(.black.opacity(0.75),lineWidth:3)
            RoundedRectangle(cornerRadius:19).inset(by:-0.8).stroke(LinearGradient(colors:[.black.opacity(0.7),Color(ink:0xd6815a,alpha:0.83)],startPoint:.top,endPoint:.bottom),lineWidth:1.6)
            Canvas { c,s in
                for x:CGFloat in [-1,1] {
                    for y:CGFloat in [-1,1] {
                        var g = c
                        g.translateBy(x:x<0 ? s.width : 0,y:y<0 ? s.height : 0)
                        g.scaleBy(x:x,y:y)
                        var arc = Path()
                        arc.move(to:CGPoint(x:14,y:54))
                        arc.addLine(to:CGPoint(x:14,y:27))
                        arc.addQuadCurve(to:CGPoint(x:27,y:14),control:CGPoint(x:27,y:27))
                        arc.addLine(to:CGPoint(x:54,y:14))
                        g.stroke(arc,with:.color(.brass.opacity(0.64)),lineWidth:1)
                        g.fill(polygon([CGPoint(x:16,y:12),CGPoint(x:20,y:16),CGPoint(x:16,y:20),CGPoint(x:12,y:16)]),with:.color(.brass.opacity(0.72)))
                    }
                }
            }
        }
    }
}

struct TrayButton: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius:9)
        configuration.label
            .font(.system(size:primary ? 15 : 13,weight:.semibold))
            .foregroundStyle(primary ? Color.wine : .cream)
            .padding(.horizontal,primary ? 17 : 11)
            .frame(height:primary ? 42 : 32)
            .background {
                if primary {
                    shape.fill(LinearGradient(colors:[Color(ink:0xffe4a3),Color(ink:0xe7a451)],startPoint:.top,endPoint:.bottom))
                } else { shape.fill(.black.opacity(0.22)) }
            }
            .overlay(shape.strokeBorder(Color.brass.opacity(primary ? 0.9 : 0.32)))
            .shadow(color:.black.opacity(0.28),radius:2,y:2)
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.48)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}
