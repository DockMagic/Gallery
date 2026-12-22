import SwiftUI
import DockMagicKit

struct Worktop: View {
    var body: some View {
        Canvas { g,s in
            let tile = s.width / 14
            for x in 0..<14 {
                for y in 0..<5 where (x+y)%2 == 0 {
                    g.fill(Path(CGRect(x:CGFloat(x)*tile,y:CGFloat(y)*tile,width:tile,height:tile)),with:.color(ink(0xffe7bb).opacity(0.46)))
                }
            }
            for n in 0..<18 {
                let x = CGFloat(n)*26
                let panel = Path(roundedRect:CGRect(x:x,y:-18,width:26,height:35),cornerRadius:10)
                var shadow = g
                shadow.translateBy(x:0,y:3)
                shadow.fill(panel,with:.color(plum.opacity(0.14)))
                let colors = n%2 == 0 ? [0xff8664,0xff4853,0xe93947] : [0xfffdf1,0xfff6dc,0xffe1c3]
                g.fill(panel,with:.linearGradient(Gradient(colors:colors.map(ink)),startPoint:.zero,endPoint:CGPoint(x:0,y:17)))
            }
        }.background(ink(0xffc59b))
    }
}

struct Slip: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to:.zero)
        p.addLine(to:CGPoint(x:0,y:rect.height-5))
        for i in 1...32 {
            p.addLine(to:CGPoint(x:rect.width*CGFloat(i)/32,y:rect.height-(i%2 == 0 ? 5:0)))
        }
        p.addLine(to:CGPoint(x:rect.width,y:0))
        p.closeSubpath()
        return p
    }
}

struct Ticket: View {
    let game: Round
    var body: some View {
        VStack(spacing:3) {
            HStack {
                Text("ORDER " + String(format:"#%02d",game.served + (game.feedback == .correct ? 0:1)))
                    .font(roundFont(14,.heavy)).tracking(0.8)
                Spacer()
                Text("+100").font(roundFont(13,.heavy)).foregroundStyle(ink(0xb62140))
            }
            .padding(.horizontal,14)
            Rectangle().fill(ink(0xeac7b0)).frame(height:1).padding(.horizontal,12)
            HStack(spacing:5) {
                ForEach(game.ticket,id:\.self) { item in
                    let matched = game.plate.contains(item)
                    Toy(item:item).frame(width:49,height:49)
                        .overlay(alignment:.bottomTrailing) {
                            if matched {
                                Image(systemName:"checkmark.circle.fill").font(.system(size:18,weight:.bold))
                                    .foregroundStyle(.white,ink(0x00795c))
                            }
                        }
                }
            }
        }
        .padding(.top,4).frame(width:190,height:101)
        .background(Slip().fill(ink(0xfff9e9)).shadow(color:plum.opacity(0.22),radius:2,y:4))
        .overlay(alignment:.top) {
            Capsule().fill(LinearGradient(colors:[ink(0xb18480),plum],startPoint:.top,endPoint:.bottom))
                .frame(width:52,height:10).offset(y:-5)
        }
        .rotationEffect(.degrees(-3))
    }
}

struct Bounce {
    var width = 1.0
    var height = 1.0
    var lift = 0.0
}

struct Serving: View {
    let game: Round
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        ZStack {
            Dish().frame(width:160,height:106)
            ForEach(Array(game.plate.enumerated()),id:\.offset) { i, piece in
                Toy(item:piece).frame(width:55,height:55)
                    .shadow(color:plum.opacity(0.18),radius:1,y:2)
                    .offset(x:[-32.0,32.0,0.0][i],y:[-16.0,-16.0,10.0][i])
                    .transition(.offset(y:reduced ? 0 : -38).combined(with:.opacity))
            }
        }
        .animation(reduced ? nil:.spring(duration:0.25,bounce:0.36),value:game.plate.count)
        .keyframeAnimator(initialValue:Bounce(),trigger: reduced ? 0 : game.served) { view,v in
            view.scaleEffect(x:v.width,y:v.height,anchor:.bottom).offset(y:v.lift)
        } keyframes: { _ in
            KeyframeTrack(\.width) {
                LinearKeyframe(1,duration:0.14)
                CubicKeyframe(1.12,duration:0.10)
                CubicKeyframe(0.96,duration:0.16)
                SpringKeyframe(1,duration:0.28,spring:.bouncy)
            }
            KeyframeTrack(\.height) {
                LinearKeyframe(1,duration:0.14)
                CubicKeyframe(0.78,duration:0.10)
                CubicKeyframe(1.06,duration:0.16)
                SpringKeyframe(1,duration:0.28,spring:.bouncy)
            }
            KeyframeTrack(\.lift) {
                LinearKeyframe(0,duration:0.24)
                CubicKeyframe(-10,duration:0.14)
                CubicKeyframe(0,duration:0.14)
                CubicKeyframe(-3,duration:0.07)
                CubicKeyframe(0,duration:0.08)
            }
        }
    }
}

struct Countertop: View {
    let game: Round
    var body: some View {
        ZStack {
            Worktop()
            Ticket(game:game).position(x:122,y:86)
            Image(systemName:"arrow.right").font(.system(size:22,weight:.black))
                .foregroundStyle(ink(0xb55c45)).position(x:240,y:84)
            Serving(game:game).position(x:347,y:86)
            HStack(spacing:4) {
                ForEach(0..<2) { _ in
                    VStack(spacing:0) {
                        Capsule().fill(ink(0xb9223c)).frame(width:5,height:34)
                            .overlay(Rectangle().fill(ink(0xffc643)).frame(height:4))
                        Capsule().fill(ink(0x763346)).frame(width:4,height:64)
                    }
                }
            }.rotationEffect(.degrees(10)).position(x:445,y:87)
        }.frame(width:468,height:152)
    }
}

struct Track: View {
    var body: some View {
        ZStack {
            LinearGradient(colors:[ink(0x31192e),ink(0x59344a),ink(0x422339)],startPoint:.top,endPoint:.bottom)
            Canvas { g,s in
                for i in 0..<18 {
                    let x = CGFloat(i)*26
                    g.fill(Path(roundedRect:CGRect(x:x+1,y:5,width:24,height:s.height-10),cornerRadius:4),with:.color(.white.opacity(0.045)))
                }
                for y:CGFloat in [0,s.height-6] {
                    g.fill(Path(CGRect(x:0,y:y,width:s.width,height:6)),with:.linearGradient(
                        Gradient(colors:[ink(0xffce75),ink(0xed8e49),ink(0x994343)]),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:y+6)))
                }
            }
        }
    }
}

struct Carrier: View, Equatable {
    let item: Sushi
    let key: Int
    var body: some View {
        VStack(spacing:4) {
            ZStack(alignment:.bottom) {
                Dish().frame(width:77,height:26)
                Toy(item:item).frame(width:66,height:66)
                    .shadow(color:plum.opacity(0.2),radius:1,y:1)
                    .offset(y:2)
            }.frame(height:64)
            Text(String(key)).font(roundFont(15,.heavy))
                .frame(width:26,height:21)
                .background(RoundedRectangle(cornerRadius:6).fill(vanilla).shadow(color:ink(0xe4b7a4),radius:0,y:2))
        }
        .frame(width:86,height:100).contentShape(Rectangle())
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("\(item.name), key \(key)")
    }
}

struct Conveyor: View {
    let game: Round
    let time: Double
    let reduced: Bool
    let pick: (Int) -> Void
    var body: some View {
        ZStack {
            ForEach(game.carriers(at:time,reduced:reduced),id:\.self) { id in
                let pos = Round.position(id,at:time,reduced:reduced)
                let fraction = min(1, min(pos,5-pos)/0.47)
                Group {
                    if let item = game.food(id) {
                        Button { pick(id) } label: {
                            Carrier(item:item,key:Round.key(id)).equatable()
                        }.buttonStyle(.plain).focusable(false)
                    } else {
                        Dish().frame(width:77,height:26).offset(y:7)
                            .opacity(0.55).accessibilityHidden(true)
                    }
                }
                .scaleEffect(x:fraction,y:0.7+0.3*fraction)
                .position(x:pos*93.6,y:54)
            }
        }.frame(width:468,height:112)
    }
}
