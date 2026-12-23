import SwiftUI
import AppKit
import DockMagicKit

extension Color {
    init(rgb:Int) {self.init(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)}
}
let ink = Color(rgb:0x382015), paper = Color(rgb:0xffe8af), gold = Color(rgb:0xffbf58)
let paints = [Color(rgb:0x185d96),Color(rgb:0xb63441),Color(rgb:0x136949)]
let marks = ["star.fill","heart.fill","moon.fill"]

struct Tag: View {
    static func shortName(_ word:String, fits:(String)->Bool) -> String {
        guard !fits(word), word.count > 3 else {return word}
        let suffix = clues.prefix(7).map { String($0.dropFirst()) }.first {word.lowercased().hasSuffix($0)}
        let tail = word.suffix(suffix?.count ?? 3)
        var head = word.dropLast(tail.count)
        guard head.count > 1 else {return word}
        repeat {head = head.dropLast()} while head.count > 1 && !fits(String(head)+"…"+tail)
        return String(head)+"…"+tail
    }
    func narrow(_ width:CGFloat) -> some View {
        let font = NSFont.boldSystemFont(ofSize:10)
        func length(_ text:String) -> CGFloat {
            (text as NSString).size(withAttributes:[.font:font]).width
        }
        let label = Self.shortName(title, fits:{length($0) <= width*1.55})
        return Text(label).font(Font(font)).fixedSize()
            .scaleEffect(x:min(1,width/max(1,length(label))),y:1)
            .frame(width:width)
    }
    let title:String
    var body: some View {
        GeometryReader { p in
            let h = p.size.height
            let wide = h > 19 && p.size.width > 68
            ZStack {
                RoundedRectangle(cornerRadius:h*0.18).fill(LinearGradient(colors:[Color(rgb:0xfff6d7),paper,Color(rgb:0xf7cd86)],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:h*0.18).strokeBorder(gold,lineWidth:h>40 ? 2:1))
                    .shadow(color:ink,radius:0,y:min(3,h*0.07))
                if wide {
                    Circle().fill(ink).overlay(Circle().strokeBorder(gold,lineWidth:h*0.05))
                        .frame(width:h*0.2,height:h*0.2).frame(maxWidth:.infinity,alignment:.leading).padding(.leading,h*0.1)
                }
                let room = p.size.width - (wide ? h*0.68:3)
                let status = ["Read error","Loading","Add","Unsaved"].contains(title)
                let point = max(10,min(status ? 16:33,h*0.68))
                ViewThatFits(in:.horizontal) {
                    Text(title).font(.system(size:point,weight:.bold,design:.serif)).fixedSize()
                    Text(title).font(.system(size:max(10,point*0.76),weight:.bold,design:.serif)).fixedSize()
                    narrow(room)
                }.frame(width:room).foregroundStyle(ink)
            }
        }
    }
}

struct Crates: View, Animatable {
    let size:CGSize
    let tag:String
    let target:Int
    var flying:CGFloat
    var animatableData:CGFloat {
        get {flying}
        set {flying = newValue}
    }
    var popup = false
    var highlight = -1
    var landed = false
    var action: ((Int)->Void)?
    var w:CGFloat { size.width }
    var h:CGFloat { size.height }
    var cw:CGFloat { w/3 * 0.94 }
    var ch:CGFloat { popup ? 86 : min(h*0.43,(h-th)*0.79) }
    var th:CGFloat { popup ? 64 : max(12,h*0.43) }
    var tiny:Bool { cw < 30 || ch < 19 }
    var pose:Flight {Flight(flying,target:target,hit:target == highlight,small:!popup)}
    func compression(_ i:Int)->CGFloat { i == target ? 1-pose.give:1 }
    var movingTag:some View {
        let f = pose
        let tw = popup ? 310:w-2
        let start = th/2 + (popup ? 20:0)
        let distance = h-ch*0.91-start
        let angle = f.tilt * (popup ? 1:0.78)
        let radians = angle * .pi / 180
        let halfW = (tw*f.width*abs(cos(radians)) + th*f.height*abs(sin(radians)))/2
        let halfH = (th*f.height*abs(cos(radians)) + tw*f.width*abs(sin(radians)))/2
        let cx = min(w-halfW,max(halfW,w/2+f.x*w/3))
        let cy = max(halfH,start+distance*min(1,f.y)+ch*1.16*max(0,f.y-1))
        return Tag(title:tag).opacity(landed ? 0:1).frame(width:tw,height:th)
            .scaleEffect(x:f.width,y:f.height)
            .rotationEffect(.degrees(Double(angle)))
            .position(x:cx,y:cy)
    }
    var body: some View {
        ZStack {
            ForEach(0..<3) { i in
                ZStack {
                    RoundedRectangle(cornerRadius:ch*0.12).fill(ink).overlay(RoundedRectangle(cornerRadius:ch*0.12).strokeBorder(Color(rgb:0xc17a3f),lineWidth:max(1,ch*0.06)))
                    ForEach(0..<(h < 23 ? 0:3),id: \.self) { j in
                        let r = min(cw*0.35,ch*0.65)
                        ZStack {
                            Ellipse().fill(Color(rgb:0x9dbf46)).frame(width:r*0.48,height:r*0.22).rotationEffect(.degrees(-32)).offset(x:r*0.18,y: -r*0.48)
                            Circle().fill(RadialGradient(colors:[.white.opacity(0.9),[gold,Color(rgb:0xff5842),Color(rgb:0xb8df4a)][i],paints[i]],center:.init(x:0.32,y:0.25),startRadius:0,endRadius:r*0.76))
                        }.frame(width:r,height:r).offset(x:CGFloat(j-1)*cw*0.28,y: -ch*(j==1 ? 0.37:0.27))
                    }
                }.frame(width:cw,height:ch)
                    .scaleEffect(x:1,y:compression(i),anchor:.bottom)
                    .position(x:w*CGFloat(2*i+1)/6,y:h-ch/2)
            }
            if popup {
                Rectangle().fill(gold).frame(width:4,height:26).position(x:w/2,y:12)
            }
            movingTag
            ForEach(0..<3) { i in
                front(i).frame(width:cw,height:ch*0.78)
                    .scaleEffect(x:1,y:compression(i),anchor:.bottom)
                    .position(x:w*CGFloat(2*i+1)/6,y:h-ch*0.39)
            }.allowsHitTesting(false)
            if let action {
                HStack(spacing:0) {
                    ForEach(0..<3) { i in
                        Button {action(i)} label: {
                            Color.clear.frame(width:w/3,height:ch+20).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel(articles[i])
                    }
                }.position(x:w/2,y:h-ch/2-10)
            }
        }.frame(width:w,height:h)
    }
    func board(_ dark:Bool) -> some View {
        Rectangle().fill(LinearGradient(colors:[paper,Color(rgb:dark ? 0xb97035:0xe9a456),Color(rgb:0xad5724)],startPoint:.top,endPoint:.bottom))
            .overlay {
                if cw > 75 {
                    Canvas { ctx, s in
                        for i in 1...4 {
                            var grain = Path()
                            let y = s.height*CGFloat(i)/5
                            grain.move(to:CGPoint(x:0,y:y))
                            grain.addCurve(to:CGPoint(x:s.width,y:y),control1:CGPoint(x:s.width*0.25,y:y-3),control2:CGPoint(x:s.width*0.68,y:y+3))
                            ctx.stroke(grain,with:.color(ink.opacity(0.2)),lineWidth:0.8)
                        }
                    }.clipped()
                }
            }
    }
    func front(_ i:Int) -> some View {
        ZStack {
            ink
            VStack(spacing:popup ? 3:1) {
                board(false)
                board(true)
                if popup {board(false)}
            }
            HStack {
                post
                Spacer()
                post
            }.padding(.horizontal,cw*0.035)
            HStack(spacing:popup ? 7:2) {
                if tiny || cw > 46 {
                    Image(systemName:marks[i]).font(.system(size:popup ? 17:tiny ? min(12,max(5,ch*0.53)):10,weight:.bold))
                }
                if !tiny { Text(articles[i]).font(.system(size:popup ? 25:min(16,ch*0.46),weight:.heavy,design:.rounded)).fixedSize() }
            }.foregroundStyle(.white).frame(width:cw*(popup ? 0.73:0.82),height:ch*(popup ? 0.48:0.64))
                .background(paints[i].gradient,in:RoundedRectangle(cornerRadius:ch*0.08))
                .overlay(RoundedRectangle(cornerRadius:ch*0.08).strokeBorder(.white.opacity(0.4)))
        }.clipShape(RoundedRectangle(cornerRadius:ch*0.07))
            .overlay(RoundedRectangle(cornerRadius:ch*0.07).strokeBorder(highlight == i ? gold:ink.opacity(0.45),lineWidth:highlight == i ? 3:1))
    }
    var post:some View {
        VStack {
            if popup { Circle().fill(ink).frame(width:5,height:5); Spacer(); Circle().fill(ink).frame(width:5,height:5) }
        }.padding(.vertical,6).frame(width:cw*0.09).frame(maxHeight:.infinity).background(board(false))
    }
}
