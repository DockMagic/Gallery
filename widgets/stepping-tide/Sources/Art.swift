import SwiftUI

func ink(_ n:Int) -> Color {
    Color(red:Double(n >> 16)/255,green:Double((n >> 8)&255)/255,blue:Double(n&255)/255)
}
let navy = ink(0x102d39), gold = ink(0xffcf75), ivory = ink(0xfff1ce)

struct Mosaic: View, Animatable {
    let board: Crossing
    var water: Double
    var walker: Double
    var mini = false
    var animatableData: AnimatablePair<Double,Double> {
        get { .init(water,walker) }
        set { water = newValue.first; walker = newValue.second }
    }
    var body: some View {
        Canvas { ctx,size in
            let w = Double(size.width), h = Double(size.height)
            let unit = h/7.8, floorY = h-unit*1.28, surface = floorY-water*unit
            let margin = mini ? 0.0 : 30.0
            let dx = (w-margin)/Double(board.deck.count)
            func x(_ i:Int)->Double { margin+(Double(i)+0.5)*dx }
            func y(_ i:Int)->Double { floorY-board.height(i,water)*unit }
            func box(_ a:Double,_ b:Double,_ width:Double,_ height:Double,_ color:Color,_ radius:Double = 0) {
                guard width>0,height>0 else { return }
                ctx.fill(Path(roundedRect:CGRect(x:a,y:b,width:width,height:height),cornerRadius:radius),with:.color(color))
            }
            func dot(_ a:Double,_ b:Double,_ r:Double,_ c:Color) {
                ctx.fill(Path(ellipseIn:CGRect(x:a-r,y:b-r,width:r*2,height:r*2)),with:.color(c))
            }
            func line(_ a:Double,_ b:Double,_ u:Double,_ v:Double,_ t:Double,_ c:Color) {
                var p = Path()
                p.move(to:.init(x:a,y:b))
                p.addLine(to:.init(x:u,y:v))
                ctx.stroke(p,with:.color(c),style:StrokeStyle(lineWidth:t,lineCap:.round))
            }
            let s = mini ? 4.0 : 12.0
            box(0,0,w,h,ink(0xb87c56))
            for row in 0...Int(h/s) {
                for col in 0...Int(w/s)+1 {
                    let k = (col*17+row*13+col*row*3)%7
                    box((Double(col)-Double(row%2)*0.5)*s,Double(row)*s,s-0.7,s-0.7,ink([0xffd483,0xf6b66e,0xffc877,0xffda95,0xfac47b,0xffcf86,0xffdf99][k]),1)
                }
            }
            let sun = w*0.71
            for j in (0...5).reversed() {
                dot(sun,unit*1.55,unit*(0.94+Double(j)*0.18), j==0 ? ivory : ink(j%2==0 ? 0xffedab : 0xf59b49))
            }
            if !mini {
                for j in 1...5 {
                    let r = unit*(0.85+Double(j)*0.18)
                    for k in 0..<28 {
                        let angle = Double(k)*Double.pi/14
                        line(sun+r*cos(angle),unit*1.55+r*sin(angle),sun+(r+5)*cos(angle),unit*1.55+(r+5)*sin(angle),1,ink(0xd38153))
                    }
                }
                for j in 0...24 {
                    let a = Double(j)*w/24
                    let top = unit*(3.6+Double(j*7%9)/8)
                    box(a,top,w/24+1,h,ink(0xdc895c))
                    for k in 0...1 { box(a+5+Double(k)*9,top+6,4,9,ink(0x995554),2) }
                }
                for j in [0.28,0.36,0.87] {
                    let a = j*w
                    dot(a,unit*3.4,unit*0.8,ink(0x648e89))
                    box(a-unit*0.84,unit*3.4,unit*1.68,h,ink(0xbd6951))
                    line(a,unit*2.42,a,unit*2.8,3,ink(0x446574))
                    for k in -1...1 { box(a+Double(k)*13-3,unit*3.56,6,17,navy.opacity(0.55),3) }
                }
                let tower = w*0.19
                box(tower-10,unit*2,20,h,ink(0xab5341))
                box(tower-12,unit*1.72,24,19,ivory)
                for k in -1...1 { box(tower+Double(k)*6-2,unit*1.82,4,12,navy,2) }
                for k in 0...12 { box(tower-Double(k),unit*0.67+Double(k)*unit*0.081,Double(k)*2,4,ink(0x357477)) }
            }
            box(0,surface,w,h,ink(0x114953))
            let tile = mini ? 3.5 : 10.0
            for row in 0...Int(max(0,h-surface)/tile)+1 {
                for col in 0...Int(w/tile)+1 {
                    let k = (row*7+col*13+row*col)%5
                    let a = (Double(col)-Double(row%2)*0.5)*tile
                    let b = surface+Double(row)*tile+sin(Double(col)*0.8+Double(row))*tile*0.14
                    box(a,b,tile-0.8,tile-0.9,ink([0x198797,0x42b7b1,0x15758b,0x289aa3,0x74d2bc][k]),1)
                    if row==0 { box(a,b,tile-1,mini ? 1 : 3,ivory) }
                }
            }
            if !mini {
                box(0,0,29,h,navy.opacity(0.88))
                for n in 0...4 {
                    let b = floorY-Double(n)*unit
                    ctx.draw(Text(String(n)).font(.system(size:14,weight:.bold)).foregroundColor(abs(water-Double(n))<0.5 ? gold : .white),at:.init(x:11,y:b))
                    box(21,b-1,8,2,ivory)
                }
            }
            let t = mini ? max(0.16,unit/33) : unit/33
            for i in board.deck.indices {
                let a=x(i), b=y(i), width=min(dx*0.84,unit*2.1)
                let raft = !board.deck[i].isNumber
                let top = floorY-Double(board.base(i))*unit
                if !raft || board.base(i)>0 {
                    let left = a-width*0.44
                    box(left,top,width*0.88,h,navy)
                    for j in 0...6 {
                        let v = top+Double(j)*unit
                        let stone = v < surface ? ink(0xe3ab78) : ink(0x759e98)
                        box(left+2*t,v+2*t,width*0.88-4*t,unit-4*t,stone,2*t)
                        box(left+width*(j%2==0 ? 0.31 : 0.56),v,2*t,unit,navy)
                        box(left+3*t,v+3*t,width*0.17,unit*0.12,ivory.opacity(0.6))
                    }
                    box(a-width/2,top,width,9*t,navy,2*t)
                    box(a-width/2+2*t,top+2*t,width-4*t,5*t,ivory)
                }
                if raft {
                    box(a-width/2,b,width,14*t,ink(0x542b29),4*t)
                    box(a-width/2+2*t,b+2*t,width-4*t,8*t,ink(0xe57130),2*t)
                    box(a-width/2+2*t,b+2*t,width-4*t,3*t,gold)
                    for sign in [-1.0,1.0] { box(a+sign*width*0.29-2*t,b,4*t,13*t,ivory,1) }
                }
                if i==board.deck.count-1 {
                    let a = walker<Double(i)-0.45 ? a : a-21*t
                    line(a+6*t,b,a+6*t,b-48*t,3*t,navy)
                    box(a-13*t,b-48*t,20*t,13*t,ink(0xb22231))
                    box(a-10*t,b-45*t,6*t,6*t,ivory)
                }
            }
            let i = min(max(0,Int(walker)),max(0,board.deck.count-1))
            let f = walker-Double(i)
            let a = x(i)+dx*f
            let b = y(i)*(1-f)+y(i+1)*f-sin(f*Double.pi)*10*t
            for sign in [-1.0,1.0] { line(a,b-17*t,a+sign*6*t,b-2*t,5*t,navy) }
            box(a-9*t,b-34*t,18*t,23*t,navy,5*t)
            box(a-7*t,b-32*t,14*t,18*t,ink(0xef3927),3*t)
            dot(a,b-39*t,10*t,navy)
            dot(a+2*t,b-39*t,7*t,ivory)
            dot(a+5*t,b-39*t,1.7*t,navy)
            box(a-9*t,b-54*t,18*t,10*t,navy,3*t)
            line(a-12*t,b-45*t,a+12*t,b-45*t,4*t,navy)
            line(a-7*t,b-48*t,a+7*t,b-48*t,3*t,gold)
        }.clipped()
    }
}

struct TideColumn: View, Animatable {
    var tide: Double
    var animatableData: Double {
        get { tide }
        set { tide = newValue }
    }
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let step = (h-4)/5
            let surface = h-(1+tide)*step
            func block(_ x:Double,_ y:Double,_ width:Double,_ height:Double,_ color:Color) {
                ctx.fill(Path(roundedRect:CGRect(x:x,y:y,width:width,height:height),cornerRadius:0.6),with:.color(color))
            }
            let cols = max(3,Int(w/step))
            let width = w/Double(cols)
            for j in 0...5 {
                for i in 0..<cols {
                    let shade = [0x78ebd6,0x1c9ba8,0x40c8bc,0x177995][(i*3+j*(i+1))%4]
                    block(Double(i)*width,surface+Double(j)*step,width-0.7,step-0.5,ink(shade))
                }
            }
            block(0,surface-4,w,4,ink(0xde662b))
            block(0,surface-4,w,1.5,gold)
            for f in [0.18,0.76] { block(w*f,surface-4,1.5,4,ivory) }
        }.clipped()
    }
}

struct JettySparkles: View, Animatable {
    let board: Crossing
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        Canvas { ctx,size in
            guard phase>0,phase<1 else { return }
            let unit = Double(size.height)/7.8
            let x = Double(size.width)-(Double(size.width)-30)/Double(board.deck.count)/2
            let y = Double(size.height)-unit*(2.25+Double(board.base(board.deck.count-1)))
            for i in 0..<11 {
                let angle = Double(i)*2.4
                let r = (22+phase*32)*Double(4+i%3)/5
                let d = (i%2==0 ? 5.5 : 3.8)*sin(Double.pi*phase)
                var p = Path()
                for k in 0..<4 {
                    let a = angle+phase+Double(k)*Double.pi/2
                    let px: Double = x+r*cos(angle)+d*cos(a)
                    let py: Double = y+r*sin(angle)+d*sin(a)
                    let point = CGPoint(x:px,y:py)
                    if k==0 { p.move(to:point) } else { p.addLine(to:point) }
                }
                p.closeSubpath()
                ctx.fill(p,with:.color(i%2==0 ? ivory : gold))
                ctx.stroke(p,with:.color(ink(0xb15c22)),lineWidth:0.8)
            }
        }.allowsHitTesting(false)
    }
}
