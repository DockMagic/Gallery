import SwiftUI

struct Frosted: View {
    var radius: CGFloat = 14
    var base = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:radius)
        ZStack {
            if base { glass.opacity(0.94) }
            LinearGradient(colors:[.white.opacity(0.24),frost.opacity(0.10),.white.opacity(0.04),.cyan.opacity(0.13)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { g,s in
                var grain = Path()
                for i in 0..<min(4800,Int(s.width*s.height/6)) {
                    let x = Double(i*3571 % 9973)/9973*s.width
                    let y = Double(i*i*17 % 10007)/10007*s.height
                    grain.addEllipse(in:CGRect(x:x,y:y,width:0.8,height:0.8))
                }
                g.fill(grain,with:.color(.white.opacity(0.09)))
            }
        }.clipShape(shape)
        .overlay(shape.strokeBorder(LinearGradient(colors:[.white.opacity(0.86),frost.opacity(0.26),.white.opacity(0.11),frost.opacity(0.36)],startPoint:.top,endPoint:.bottom),lineWidth:1))
        .allowsHitTesting(false)
    }
}

struct MeltFrame {
    let fill: Double
    let pulse: Double
    var scale: Double {
        let t = min(1,fill/0.98)
        return (0.14*min(1,fill*10)+0.86*t*t*(3-2*t))*(1+0.11*pulse)
    }
    var tileScale: Double { (0.56*min(1,fill*10)+0.44*fill)*(1+0.11*pulse) }
    var pool: Double { 54+40*(1-fill)+min(5,12*fill)*sin(.pi*p) }
    let p: Double
    init(from:Double,to:Double,progress p:Double) {
        self.p = p
        let t = p*p*(3-2*p)
        fill = from*(1-t)+to*t
        pulse = p < 1 ? pow(1-p,2)*min(1,p*9) : 0
    }
}

struct Pool: View {
    var body: some View {
        ZStack {
            Ellipse().fill(LinearGradient(colors:[frost,.cyan,.blue],startPoint:.top,endPoint:.bottom))
                .overlay(Ellipse().strokeBorder(frost,lineWidth:2))
                .shadow(color:.cyan.opacity(0.38),radius:10)
            ForEach(1...3,id:\.self) { i in
                Ellipse().stroke(.white.opacity(0.7/Double(i)),lineWidth:1.5)
                    .scaleEffect(CGFloat(i)*0.27)
            }
            Image(systemName:"drop.fill").foregroundStyle(.white).offset(y:-13)
        }.padding(.horizontal,28).padding(.vertical,6)
    }
}
