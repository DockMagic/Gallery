import SwiftUI

private let chrome = LinearGradient(colors:[.gray,.white,Color(white:0.72),Color(white:0.34),.white],startPoint:.leading,endPoint:.trailing)

struct TargetBell: View {
    let size: CGFloat
    let pulse: Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        Image(systemName:"bell.fill")
            .resizable().scaledToFit()
            .foregroundStyle(chrome)
            .shadow(color:.black,radius:0.45,y:0.5)
            .frame(width:size,height:size)
            .keyframeAnimator(initialValue:0.0,trigger:pulse) { bell, angle in
                bell.brightness(abs(angle)/38)
                    .shadow(color:.yellow.opacity(min(0.95,abs(angle)/25)),radius:size*0.14)
                    .rotationEffect(.degrees(reduce ? 0 : angle),anchor:UnitPoint(x:0.5,y:0.35))
            } keyframes: { _ in
                CubicKeyframe(24.0,duration:0.08)
                CubicKeyframe(-21.0,duration:0.13)
                CubicKeyframe(12.0,duration:0.12)
                CubicKeyframe(-6.0,duration:0.10)
                CubicKeyframe(0.0,duration:0.10)
            }
            .accessibilityHidden(true)
    }
}

struct Housing: Shape {
    func path(in rect:CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.move(to:CGPoint(x:w*0.17,y:0))
        p.addLine(to:CGPoint(x:w*0.83,y:0))
        p.addQuadCurve(to:CGPoint(x:w*0.93,y:h*0.21),control:CGPoint(x:w*0.9,y:0))
        p.addLine(to:CGPoint(x:w*0.99,y:h*0.69))
        p.addQuadCurve(to:CGPoint(x:w*0.92,y:h),control:CGPoint(x:w*1.03,y:h))
        p.addLine(to:CGPoint(x:w*0.08,y:h))
        p.addQuadCurve(to:CGPoint(x:w*0.01,y:h*0.69),control:CGPoint(x:-w*0.03,y:h))
        p.addLine(to:CGPoint(x:w*0.07,y:h*0.21))
        p.addQuadCurve(to:CGPoint(x:w*0.17,y:0),control:CGPoint(x:w*0.10,y:0))
        return p
    }
}

struct Carriage: View {
    let width: CGFloat, height: CGFloat, bell: CGFloat
    let pulse: Int
    var body: some View {
        let knob = min(width*0.10,height*1.1)
        ZStack {
            Capsule().fill(LinearGradient(colors:[.black,.gray,ink,.black],startPoint:.top,endPoint:.bottom))
                .frame(width:width-knob,height:height*0.88)
            ForEach([-1,1],id:\.self) { side in
                RoundedRectangle(cornerRadius:knob*0.25).fill(ink.gradient)
                    .overlay { RoundedRectangle(cornerRadius:knob*0.25).strokeBorder(chrome,lineWidth:max(0.6,knob*0.10)) }
                    .frame(width:knob,height:height*1.35)
                    .offset(x:CGFloat(side)*(width-knob)/2)
                RoundedRectangle(cornerRadius:height*0.12).fill(chrome)
                    .frame(width:height*0.54,height:height)
                    .offset(x:CGFloat(side)*width*0.28)
            }
            Path { p in
                p.move(to:CGPoint(x:height >= 15 ? 20 : width*0.12,y:height*0.65))
                p.addLine(to:CGPoint(x:height >= 15 ? 16 : width*0.09,y:-bell*0.34))
                p.addLine(to:CGPoint(x:max(2,width*0.008),y:-bell*0.52))
            }.stroke(Color(white:0.88),style:StrokeStyle(lineWidth:max(1.2,height*0.26),lineCap:.round,lineJoin:.round))
                .shadow(color:.black,radius:0.5,y:0.5)
            TargetBell(size:bell,pulse:pulse)
                .offset(x:width/2-bell*0.66,y:-(height*0.58+bell*0.5))
        }.frame(width:width,height:height)
    }
}
