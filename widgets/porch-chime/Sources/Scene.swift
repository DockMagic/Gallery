import SwiftUI

func ink(_ rgb:Int) -> Color {
    Color(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
}
let dusk = LinearGradient(colors:[ink(0x795984),ink(0xe98478),ink(0xffce87),ink(0xffe8ad)],startPoint:.top,endPoint:.bottom)

struct Evening:View {
    var material:Int
    var offsets:[Double]
    var flutter:Double
    var tileSize: CGSize? = nil
    var hover = 0.0
    var body: some View {
        Canvas { g,size in
            let tile = tileSize != nil
            let small = tile && size.height < 45
            let sx = size.width/440, sy = size.height/312
            g.scaleBy(x:sx,y:sy)
            func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:Int,_ a:Double=1) {
                g.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(ink(c).opacity(a)))
            }
            func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:Int,_ a:Double=1) {
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),with:.color(ink(c).opacity(a)))
            }
            func poly(_ points:[CGPoint],_ c:Int,_ a:Double=1) {
                var p = Path(); p.addLines(points); p.closeSubpath()
                g.fill(p,with:.color(ink(c).opacity(a)))
            }
            func pt(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
            for r in [82.0,59,41,30] {
                let y = tile ? 113.0 : 154
                let ry = tile ? r*1.42 : r
                let rx = ry*sy/sx
                oval(367-rx,y-ry,rx*2,ry*2,0xffefaf,r==30 ? 1:0.14)
            }
            for i in 0..<14 {
                let x = Double(i*97%430), y = Double(i*37%100+40)
                oval(x-48,y,Double(44+i*5),Double(i%3+1),0xffdfbd,0.37)
            }
            for j in 0..<3 {
                var points = [pt(0,215)]
                for i in 0...110 {
                    let x = Double(i*4), a = Double(j)
                    let y = 166+a*17+sin(x/48+a*3)*13+cos(x/21+a)*6+sin(x*2)*a
                    points.append(pt(x,y))
                }
                points.append(pt(440,215))
                poly(points,[0xbc7376,0x905970,0x594664][j])
            }
            box(0,209,440,70,0xe49b84)
            for i in 0..<70 {
                let x = Double(i*137%440), y = Double(210+i*13%47)
                box(x,y,Double(6+i%23),1.3,abs(x-357)<34 ? 0xffeca2:0x984e68,0.68)
            }
            box(0,264,440,48,0xbf6850)
            for i in 0..<12 {
                let x = Double(i*44)
                box(x,239,8,30,0x40263b)
                poly([pt(x,269),pt(x+9,269),pt(x-50,312),pt(x-71,312)],0x532d40,0.68)
                box(x,239,1.5,29,0xffb05e)
            }
            box(0,234,440,10,0x432238); box(0,233,440,2,0xffc170)
            for y in [276.0,291,309] { box(0,y,440,2,0x703746) }
            box(0,0,18,312,0x341f34); box(18,0,4,312,0x87403a)
            box(426,0,14,312,0x341f34)
            for i in 0..<82 {
                let t = Double(i), right = i%2==0
                let x = right ? 440-t*0.95 : t*0.67
                let y = 15+sin(t*43)*20+(82-t)*(right ? 0.87:0.52)
                var b = g
                b.translateBy(x:x,y:y); b.rotate(by:.radians(t*1.9))
                b.fill(Path(ellipseIn:CGRect(x:-16,y:-5,width:32,height:11)),with:.color(ink([0x32243c,0x50304a,0x693549][i%3])))
            }
            box(0,0,440,tile ? 24:13,0x301c2e)
            box(0,tile ? 19:12,440,tile ? 5:3,0x96493c)
            let palettes = [[0x532519,0xe18a37,0xffd878,0xb6531f,0x63251e,0xf3a448],
                            [0x34293d,0xa798ab,0xfff5ce,0xc98974,0x56445b,0xfed49c],
                            [0x184655,0x64b5ae,0xe2ffdf,0x76c4bf,0x316779,0xffebb0]]
            let colors = palettes[material].map(ink)
            if tile {
                g.scaleBy(x:1/sx,y:1/sy)
                miniature(&g, size, colors, small)
                return
            }
            for i in 0..<7 {
                let x = 54+Double(i)*48, h = Rack.length(i)
                var b = g
                b.translateBy(x:x,y:14)
                b.rotate(by:.radians(-atan(offsets[i]/(h+26))))
                func bar(_ x:Double,_ y:Double,_ w:Double,_ l:Double,_ color:Color) {
                    b.fill(Path(CGRect(x:x,y:y,width:w,height:l)),with:.color(color))
                }
                bar(-1,0,2,36,ink(0x392039))
                let rect = CGRect(x:-13,y:26,width:26,height:h)
                let path = Path(roundedRect:rect,cornerRadius:3)
                b.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:pt(-13,0),endPoint:pt(13,0)))
                b.stroke(path,with:.color(ink(0x421932).opacity(0.7)),lineWidth:1)
                for y in [32.0,36,h+15,h+18] {
                    bar(-13,y,26,2,ink(0x452135).opacity(0.76))
                    bar(-13,y+2,26,0.8,ink(0xffda8a))
                }
                if material==0 {
                    for j in 0..<10 {
                        bar(Double(j*7%23)-11,42+Double(j*17%29),0.7,h*0.38,ink(0x7a371b).opacity(0.35))
                    }
                }
                b.fill(Path(ellipseIn:CGRect(x:-12,y:h+23,width:24,height:5)),with:.color(ink(0x351929)))
                bar(10,40,1.2,h-27,.white.opacity(0.58))
            }
            var tag = g
            tag.translateBy(x:318,y:14)
            tag.rotate(by:.degrees(flutter*4))
            tag.fill(Path(CGRect(x:-0.8,y:0,width:1.6,height:177)),with:.color(ink(0x59283a)))
            tag.translateBy(x:0,y:173)
            tag.rotate(by:.degrees(6+flutter*12))
            tag.fill(Path(CGRect(x:-14,y:0,width:28,height:78)),with:.color(ink(0xffedba)))
            tag.fill(Path(ellipseIn:CGRect(x:-2,y:4,width:4,height:4)),with:.color(ink(0x713348)))
            tag.fill(Path(ellipseIn:CGRect(x:-9,y:30,width:18,height:18)),with:.color(ink(0xc54036)))
            for y in [66.0,70] { tag.fill(Path(CGRect(x:-14,y:y,width:28,height:2)),with:.color(ink(0xb63f35))) }
        }.frame(width:tileSize?.width ?? 440,height:tileSize?.height ?? 312).background(dusk).clipped()
    }
    private func miniature(_ g: inout GraphicsContext, _ size:CGSize, _ colors:[Color], _ small:Bool) {
        let w = size.width, h = size.height
        let count = small ? 3 : (w > 140 ? 7 : 5)
        let step = w * (small ? 0.40 : 0.52) / Double(count)
        let radius = step * 0.34
        let beam = h * 0.076
        for i in 0..<count {
            let index = i*6/(count-1)
            let fraction = Double(index)/6
            let length = h * (0.65 - fraction * 0.31)
            let cord = h*0.105
            var b = g
            b.translateBy(x:w*0.10 + step*(Double(i)+0.25),y:beam)
            let angle = atan(offsets[index]/(Rack.length(index)+26))
            b.rotate(by:.radians(-angle*0.65 + hover*(0.10-0.035*fraction)))
            func band(_ y:Double, _ thickness:Double, _ color:Color) {
                b.fill(Path(CGRect(x:-radius,y:y,width:2*radius,height:thickness)),with:.color(color))
            }
            let thread = max(0.65,h*0.014)
            b.fill(Path(CGRect(x:-thread/2,y:0,width:thread,height:cord+1)),with:.color(ink(0x301c2e)))
            let tube = Path(roundedRect:CGRect(x:-radius,y:cord,width:2*radius,height:length),cornerRadius:radius*0.29)
            b.fill(tube,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:-radius,y:0),endPoint:CGPoint(x:radius,y:0)))
            b.stroke(tube,with:.color(ink(0x331628)),lineWidth:thread*0.8)
            for y in [cord+thread,cord+length-thread*3] {
                band(y,thread,ink(0x482638))
                band(y+thread,thread*0.62,ink(0xffdd94))
            }
            b.fill(Path(ellipseIn:CGRect(x:-radius,y:cord+length-thread,width:radius*2,height:thread*1.6)),with:.color(ink(0x351929)))
        }
        var tag = g
        tag.translateBy(x:w*(small ? 0.545:0.675),y:beam)
        tag.rotate(by:.degrees(flutter*5))
        let line = max(0.55,h*0.011)
        let drop = h*(small ? 0.16:0.205)
        tag.fill(Path(CGRect(x:-line/2,y:0,width:line,height:drop+1)),with:.color(ink(0x4a2434)))
        tag.translateBy(x:0,y:drop)
        tag.rotate(by:.degrees(7+flutter*10))
        let paper = max(4,min(w*0.105,h*0.143))
        let length = h*(small ? 0.24:0.31)
        let rect = CGRect(x:-paper/2,y:0,width:paper,height:length)
        tag.fill(Path(rect),with:.color(ink(0xffefbf)))
        tag.stroke(Path(rect),with:.color(ink(0x823335)),lineWidth:0.45)
        let r = paper*0.32
        tag.fill(Path(ellipseIn:CGRect(x:-r,y:length*0.48-r,width:2*r,height:2*r)),with:.color(ink(0xc3372b)))
        tag.fill(Path(CGRect(x:-paper/2,y:length*0.86,width:paper,height:line)),with:.color(ink(0xb63f35)))
    }
}
