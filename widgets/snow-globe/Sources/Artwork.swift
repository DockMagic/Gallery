import SwiftUI

extension Color {
    init(rgb:Int) { self.init(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255) }
}
struct Artwork:View {
    let scene:SceneKind
    let plate:String?
    var body:some View {
        Canvas { g,size in
            let s = min(size.width/300,size.height/330)
            g.translateBy(x:(size.width-300*s)/2,y:(size.height-330*s)/2)
            g.scaleBy(x:s,y:s)
            var pen = Painter(g:g,small:plate == nil)
            pen.draw(scene,plate)
        }
    }
}

struct Painter {
    var g:GraphicsContext
    let small:Bool
    let white = 0xffffff
    func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double)->Path {
        Path(ellipseIn:CGRect(x:x-w,y:y-h,width:2*w,height:2*h))
    }
    func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ r:Double=0)->Path {
        Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
    }
    func path(_ a:[Double])->Path {
        Path { p in
            p.move(to:CGPoint(x:a[0],y:a[1]))
            for j in stride(from:2,to:a.count,by:2) { p.addLine(to:CGPoint(x:a[j],y:a[j+1])) }
        }
    }
    func fill(_ p:Path,_ c:Int,_ alpha:Double=1) { g.fill(p,with:.color(Color(rgb:c).opacity(alpha))) }
    func line(_ p:Path,_ c:Int,_ w:Double,_ alpha:Double=1) {
        g.stroke(p,with:.color(Color(rgb:c).opacity(alpha)),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
    }
    func wash(_ p:Path,_ colors:[Int],_ horizontal:Bool=false) {
        let b = p.boundingRect
        g.fill(p,with:.linearGradient(Gradient(colors:colors.map { Color(rgb:$0) }),startPoint:b.origin,endPoint:CGPoint(x:horizontal ? b.maxX:b.minX,y:horizontal ? b.minY:b.maxY)))
    }
    func glow(_ x:Double,_ y:Double,_ r:Double,_ c:Int,_ alpha:Double) {
        g.fill(oval(x,y,r,r),with:.radialGradient(Gradient(colors:[Color(rgb:c).opacity(alpha),.clear]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:r))
    }
    func star(_ x:Double,_ y:Double,_ r:Double) {
        fill(path([x,y-r,x+r*0.2,y-r*0.2,x+r*0.8,y,x+r*0.2,y+r*0.2,x,y+r,x-r*0.2,y+r*0.2,x-r*0.8,y,x-r*0.2,y-r*0.2]),0xfff5cb)
    }
    mutating func draw(_ scene:SceneKind,_ plate:String?) {
        let glass = oval(150,140,135,135)
        let original = g
        g.clip(to:glass)
        wash(glass,scene == .whale ? [0x090e36,0x353083,0xcd85bb,0x214d86] : scene == .city ? [0x231849,0x885283,0xffb788,0x42346b] : [0x071844,0x205592,0x89d8f2,0xf6e4cf])
        let moonX:Double = scene == .city ? 186:191
        glow(moonX,69,49,0xffdc91,0.45)
        fill(oval(moonX,69,17,17),0xfff2c1)
        if scene == .whale { fill(oval(198,64,15,15),0x28225f) }
        for i in 0..<(small ? 12:82) {
            let x = 24+Flurry.seed(i,22)*250, y = 20+Flurry.seed(i,31)*157
            let r = small ? 3:0.5+Flurry.seed(i,10)*1.05
            if hypot(x-moonX,y-69)>22 { fill(oval(x,y,r,r),white,0.74) }
        }
        star(128,52,6); star(225,101,5); star(80,87,4)
        switch scene {
        case .cabin: cabin()
        case .city: city()
        case .whale: whale()
        }
        g.fill(glass,with:.radialGradient(Gradient(colors:[.clear,Color(rgb:0x154688).opacity(0.18),.white.opacity(0.44),.cyan.opacity(0.15)]),center:CGPoint(x:150,y:140),startRadius:102,endRadius:136))
        g = original
        line(glass,0xc5f5ff,small ? 6:2.5)
        line(oval(150,140,131,131),white,1,0.6)
        func arc(_ r:Double,_ a:Double,_ b:Double,_ w:Double,_ alpha:Double) {
            var p = Path()
            p.addArc(center:CGPoint(x:150,y:140),radius:r,startAngle:.degrees(a),endAngle:.degrees(b),clockwise:false)
            line(p,white,w,alpha)
        }
        arc(117,206,249,14,0.24); arc(118,218,240,7,0.86)
        arc(118,246,248,6,0.85); arc(125,301,344,3,0.56)
        arc(122,3,31,7,0.37); arc(127,147,172,2,0.85)
        let wood = [0x371425,0x844127,0xdf9252,0x9e4927,0x62261c,0x351325,0x904527]
        let brass = [0xa65e2d,0xffde91,0xfff8ce,0xd39247,0xffdd87,0x93481d]
        wash(path([48,252,252,252,270,308,30,308]),wood,true)
        for j in 0..<12 {
            let y = Double(j)*4+256
            var p = Path()
            p.move(to:CGPoint(x:49-(y-256)*0.3,y:y))
            p.addCurve(to:CGPoint(x:251+(y-256)*0.3,y:y),control1:CGPoint(x:90,y:y+sin(y)*6),control2:CGPoint(x:211,y:y+4))
            line(p,0x34111a,1.3,0.27)
        }
        for (x,y,w,h) in [(38.0,244.0,224.0,16.0),(23,303,254,20)] {
            wash(box(x,y,w,h,h/2),wood,true)
            wash(box(x+3,y+1,w-6,3,1.5),brass,true)
            fill(box(x+4,y+h-5,w-8,5,2.5),0x240f1a,0.64)
        }
        if let plate {
            let panel = box(62,264,176,35,7)
            line(panel,0x421c17,3)
            wash(panel,brass,true)
            for x in [71.0,229] { fill(oval(x,281,2.4,2.4),0x713618) }
            let title = plate.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? scene.rawValue : plate
            let text = g.resolve(Text(title).font(.system(size:16,weight:.bold,design:.serif)).foregroundColor(Color(rgb:0x45211b)))
            let factor = min(1,144/max(1,text.measure(in:CGSize(width:2000,height:60)).width))
            g.translateBy(x:150,y:281.5)
            g.scaleBy(x:factor,y:factor)
            g.draw(text,at:.zero)
        } else {
            wash(box(98,268,104,26,7),brass,true)
        }
    }
    func fir(_ x:Double,_ y:Double,_ h:Double) {
        for i in (0...3).reversed() {
            let top = y-h+Double(i)*h*0.19, w = h*(0.115+Double(i)*0.04)
            let b = top+h*0.43
            fill(path([x,top,x-w,b,x,b-4,x+w,b]),0x092e45)
            fill(path([x,top,x-w,b-5,x-w*0.24,b-11,x,b-9,x+w*0.4,b-10,x+w,b-5]),0xade6f8)
            fill(path([x,top,x-w,b-5,x,b-15]),white)
        }
    }
    func cabin() {
        for (x,y) in [(94.0,93.0),(213,109),(144,77)] {
            wash(path([x-95,200,x,y,x+98,200]),[0x89bcdc,0x244579])
            fill(path([x,y,x-36,y+43,x-9,y+24,x+1,y+32,x+7,y+21,x+33,y+41]),0xe3faff)
            fill(path([x,y,x+9,y+57,x+48,y+78]),0x264271,0.54)
        }
        fill(oval(145,245,172,66),0xc8edff)
        fir(78,207,100); fir(226,203,111); fir(252,211,71)
        fill(box(175,117,14,40),0x792f24)
        fill(box(172,114,20,7,3),white)
        wash(box(100,161,104,53),[0x542133,0xa44725])
        fill(path([97,168,129,128,161,168,161,215,97,215]),0xc46731)
        for i in 0..<6 { let y = 172+Double(i)*7; line(path([101,y,203,y]),0x512030,1.5,0.53) }
        fill(path([128,127,181,127,215,170,161,170]),0x301830)
        wash(path([128,121,181,121,215,162,161,162]),[white,0x91caee])
        line(path([92,165,128,123,163,165]),0x542537,12)
        line(path([91,160,128,119,163,160,213,160]),white,9)
        for x in [129.0,183] {
            glow(x,186,37,0xffb435,0.85)
            fill(box(x-13,171,26,31,2),0x602723)
            wash(box(x-10,174,20,25),[0xff9b25,0xfff8ac])
            line(path([x,174,x,199]),0x672422,2); line(path([x-10,185,x+10,185]),0x672422,2)
            fill(box(x-14,200,28,4,2),white)
        }
        fill(oval(98,244,114,36),white)
        fir(59,218,69); fir(218,225,63)
        fill(oval(211,262,119,44),0xe4f6ff)
        glow(129,214,29,0xffc449,0.49)
    }
    func city() {
        for i in 0..<11 {
            let x = Double(i)*26+10, y = 98+Flurry.seed(i,14)*50
            fill(box(x,y,25,116),0x453962)
            for j in 0..<6 { fill(box(x+6,y+Double(j)*13+5,5,6),0xffe594,0.7) }
        }
        fill(box(10,200,280,80),0xb2c4e6)
        fill(path([53,108,124,86,124,219,53,208]),0xab4843)
        fill(path([124,86,194,109,194,207,124,219]),0x692c46)
        line(path([49,107,124,83,198,108]),0x2d1d40,10)
        line(path([49,103,124,79,198,104]),white,6)
        for i in 0..<6 {
            let x = 62+Double(i)*22, y = 101+abs(x-117)*0.3
            for b in [y,178] {
                let h = b==178 ? 29.0:36
                fill(box(x-2,b-2,17,h+4,2),0x362141)
                wash(box(x,b,13,h),[0xff8b48,0xffed96])
                line(path([x,b+11,x+13,b+11]),0x612436,2)
            }
        }
        for i in 0..<14 {
            let x = 47+Double(i)*11
            fill(box(x,156,11,19,3),i%2==0 ? 0xf64d42:0xfff3cf)
        }
        line(path([47,156,201,156]),white,5)
        fill(oval(145,250,138,35),0xf7fbff)
        for x in [60.0,216] {
            line(path([x,164,x,223]),0x171833,5)
            fill(path([x-12,147,x+12,147,x+7,168,x-7,168]),0x201734)
            glow(x,156,39,0xffb53c,0.93)
            fill(box(x-6,149,12,15,3),0xfff5aa)
            fill(path([x-14,147,x,135,x+14,147]),0x191834)
            fill(box(x-7,216,14,9,2),0x191834)
        }
    }
    func whale() {
        for i in 0..<4 {
            let y = 192+Double(i)*16
            for j in 0..<8 { fill(oval(Double(j)*44+Double(i%2)*20,y,43,18),[0x7566b5,0x3557a4,0x197ab0,0x10387c][i]) }
        }
        var p = Path()
        p.move(to:CGPoint(x:210,y:152))
        func curve(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ c:Double,_ d:Double) {
            p.addCurve(to:CGPoint(x:x,y:y),control1:CGPoint(x:a,y:b),control2:CGPoint(x:c,y:d))
        }
        curve(65,160,161,165,94,73)
        curve(220,132,52,232,199,224)
        curve(251,99,238,130,250,119)
        curve(216,122,233,99,223,107)
        curve(184,103,208,106,198,101)
        curve(210,152,185,134,211,126)
        wash(p,[0x77f2ff,0x239ad2,0x123e8e])
        p = Path(); p.move(to:CGPoint(x:65,y:167))
        curve(192,179,70,220,158,216)
        curve(65,167,142,203,100,161)
        fill(p,0xbff8fa)
        fill(oval(99,155,6,6),0x091437); fill(oval(101,153,2,2),white)
        p = Path(); p.move(to:CGPoint(x:132,y:165))
        curve(169,201,127,187,150,202)
        curve(132,165,164,185,153,169)
        wash(p,[0x228dcb,0x0c347d])
        for i in 0..<3 {
            let x = 115+Double(i-1)*17
            var jet = Path()
            jet.move(to:CGPoint(x:115,y:111))
            jet.addQuadCurve(to:CGPoint(x:x,y:91),control:CGPoint(x:x,y:69))
            line(jet,0x9defff,3)
        }
        star(155,90,9); star(62,125,6); star(224,165,7)
    }
}
