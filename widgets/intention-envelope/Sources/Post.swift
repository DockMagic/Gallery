import SwiftUI

let ink = Color(red: 0.10, green: 0.19, blue: 0.26)
let gold = Color(red: 0.66, green: 0.45, blue: 0.21)
let ruby = Color(red: 0.61, green: 0.095, blue: 0.12)
let cream = Color(red: 1, green: 0.977, blue: 0.9)
let wheat = Color(red: 0.89, green: 0.72, blue: 0.48)

struct Wax: View {
    func outline(_ d: CGFloat) -> Path {
        Path { p in
            for i in 0...100 {
                let a: CGFloat = CGFloat(i) * CGFloat.pi / 50
                let ripple: CGFloat = 0.015 * cos(7*a) + 0.009 * sin(11*a)
                let r = d * (0.475 + ripple)
                let point = CGPoint(x:d/2+r*cos(a), y:d/2+r*sin(a))
                if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
            }
            p.closeSubpath()
        }
    }
    var body: some View {
        GeometryReader { g in
            let d = g.size.width
            ZStack {
                outline(d).fill(LinearGradient(colors:[.orange,ruby,.red,ruby,.black], startPoint:.topLeading,endPoint:.bottomTrailing))
                Circle().fill(LinearGradient(colors:[ruby,Color.red.opacity(0.55)],startPoint:.top,endPoint:.bottom))
                    .overlay(Circle().stroke(Color.black.opacity(0.25),lineWidth:d*0.035))
                    .overlay(Circle().stroke(wheat.opacity(0.7),lineWidth:d*0.022).padding(d*0.045))
                    .padding(d*0.105)
                if d > 14 {
                    Image(systemName:"leaf.fill").font(.system(size:d*0.42)).foregroundStyle(cream)
                }
            }
            .shadow(color:.black.opacity(0.24),radius:d*0.035,y:d*0.04)
        }.aspectRatio(1,contentMode:.fit)
    }
}

struct Post: View, Animatable {
    var open: Bool
    var note = ""
    var time = Sealing.duration
    var animatableData: Double {
        get { time }
        set { time = newValue }
    }
    var motion: Sealing { Sealing(time: time) }
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let t = open ? h*0.39 : 0
            let r = w*0.054
            ZStack {
                if open {
                    Path { p in
                        p.move(to:CGPoint(x:0,y:t+r))
                        p.addQuadCurve(to:CGPoint(x:w,y:t+r),control:CGPoint(x:w/2,y: -t-r))
                        p.closeSubpath()
                    }.fill(wheat.gradient)
                }
                RoundedRectangle(cornerRadius:r).fill(gold.gradient).padding(.top,t)
                if !open && motion.flap < 0.5 {
                    Path { p in
                        p.move(to:.zero)
                        p.addLine(to:CGPoint(x:w/2,y: -h*0.6*cos(.pi * motion.flap)))
                        p.addLine(to:CGPoint(x:w,y:0))
                    }.fill(wheat.gradient)
                }
                if !open && time < 2 {
                    FoldingSheet(note:note,motion:motion).frame(width:w,height:h)
                }
                if open {
                    RoundedRectangle(cornerRadius:r/2).fill(cream)
                        .overlay {
                            VStack(spacing:h*0.06) {
                                Image(systemName:"pencil.line").font(.system(size:w*0.27)).foregroundStyle(ink)
                                Rectangle().fill(gold).frame(width:w*0.43,height:h*0.022)
                            }.offset(y: -h*0.11)
                        }
                        .frame(width:w*0.74,height:h*0.68).offset(y: -h*0.055)
                        .shadow(color:.black.opacity(0.2),radius:w*0.02)
                }
                ZStack {
                    Path { p in
                        p.move(to:.zero)
                        p.addLine(to:CGPoint(x:w/2,y:(h-t)*0.59))
                        p.addLine(to:CGPoint(x:w,y:0))
                        p.addLine(to:CGPoint(x:w,y:h-t))
                        p.addLine(to:CGPoint(x:0,y:h-t))
                        p.closeSubpath()
                    }.fill(LinearGradient(colors:[cream,wheat],startPoint:.leading,endPoint:.trailing))
                    Path { p in
                        p.move(to:CGPoint(x:0,y:h-t))
                        p.addLine(to:CGPoint(x:w/2,y:(h-t)*0.43))
                        p.addLine(to:CGPoint(x:w,y:h-t))
                    }.fill(LinearGradient(colors:[wheat,cream],startPoint:.top,endPoint:.bottom))
                    .shadow(color:gold,radius:w*0.009,y: -w*0.005)
                    if !open && motion.flap >= 0.5 {
                        Path { p in
                            p.move(to:.zero)
                            p.addLine(to:CGPoint(x:w/2,y: -h*0.6*cos(.pi * motion.flap)))
                            p.addLine(to:CGPoint(x:w,y:0))
                        }.fill(LinearGradient(colors:[cream,Color(red:1,green:0.88,blue:0.68)],startPoint:.top,endPoint:.bottom))
                        .shadow(color:gold,radius:w*0.014,y:w*0.012)
                    }
                }.frame(width:w,height:h-t).clipShape(RoundedRectangle(cornerRadius:r)).offset(y:t/2)
                if !open && motion.reveal > 0 {
                    Wax().frame(width:w*0.31,height:w*0.31)
                        .scaleEffect(x:motion.scaleX,y:motion.scaleY)
                        .offset(y:h*0.05 - 19*(1-motion.drop))
                        .opacity(motion.reveal)
                }
            }.frame(width:w,height:h)
            .offset(y:112 * (1-motion.raise))
        }.aspectRatio(open ? 1.04 : 1.56,contentMode:.fit)
        .shadow(color:.black.opacity(0.24),radius:1,y:1)
    }
}
