import SwiftUI

// Interpolate the board and the two opposite corners of the opening as one drawing.
struct Plan:Equatable {
    var board:CGSize
    var opening:CGRect

    init(cut:Cut,space:CGSize) {
        let ratio = cut.valid ? cut.board[0]/cut.board[1] : 0.85
        let w = min(space.width,space.height*ratio)
        let h = min(space.height,space.width/ratio)
        board = CGSize(width:w,height:h)
        if cut.valid {
            let sx = w/cut.board[0], sy = h/cut.board[1]
            opening = CGRect(x:cut.back[0]*sx,y:cut.back[2]*sy,
                             width:cut.window[0]*sx,height:cut.window[1]*sy)
        } else {
            opening = CGRect(x:w*0.2,y:h*0.18,width:w*0.6,height:h*0.59)
        }
    }
}
struct Drawing:View,Animatable {
    var plan:Plan
    let job:Job
    let large:Bool
    let guides:Bool
    typealias XY = AnimatablePair<CGFloat,CGFloat>
    var animatableData:AnimatablePair<XY,AnimatablePair<XY,XY>> {
        get {
            let r = plan.opening
            return .init(XY(plan.board.width,plan.board.height),.init(XY(r.minX,r.minY),XY(r.maxX,r.maxY)))
        }
        set {
            plan.board = CGSize(width:newValue.first.first,height:newValue.first.second)
            let a = newValue.second.first, b = newValue.second.second
            plan.opening = CGRect(x:a.first,y:a.second,width:max(0,b.first-a.first),height:max(0,b.second-a.second))
        }
    }
    var body:some View {
        let s = plan.board, r = plan.opening
        let bevel = min(large ? 3.5:1.3,min(s.width,s.height)*0.05)
        ZStack {
            Rectangle().fill(LinearGradient(colors:[.white,cream,Color(red:0.83,green:0.75,blue:0.6)],startPoint:.topLeading,endPoint:.bottomTrailing))
            GridMat(step:large ? 10:5)
                .overlay(Rectangle().strokeBorder(.black.opacity(0.45),lineWidth:large ? 2:0.6))
                .background(Rectangle().stroke(LinearGradient(colors:[Color(white:0.32),.white],startPoint:.top,endPoint:.bottom),lineWidth:2*bevel))
                .frame(width:r.width,height:r.height)
                .position(x:r.midX,y:r.midY)
        }.frame(width:s.width,height:s.height).clipped()
        .shadow(color:.black.opacity(0.65),radius:large ? 3:1,y:large ? 2:1)
        .overlay {
            if guides && job.cut.valid {
                Canvas {g,size in
                    let b = CGRect(x:(size.width-s.width)/2,y:(size.height-s.height)/2,width:s.width,height:s.height)
                    let o = r.offsetBy(dx:b.minX,dy:b.minY)
                    draw(&g,b,o)
                }.padding(large ? -82:-3)
            }
        }
    }
    func draw(_ g:inout GraphicsContext,_ b:CGRect,_ o:CGRect) {
        let red = Color(red:0.68,green:0.16,blue:0.06)
        func line(_ x:CGFloat,_ y:CGFloat,_ u:CGFloat,_ v:CGFloat,_ ink:Color,_ width:CGFloat = 1) {
            var p = Path()
            p.move(to:CGPoint(x:x,y:y));p.addLine(to:CGPoint(x:u,y:v))
            g.stroke(p,with:.color(ink),lineWidth:width)
        }
        // Four perpendicular offsets, with a stop at the cut and the board edge.
        let tick = min(large ? 5:1.6,min(b.width,b.height)*0.09)
        let weight:CGFloat = large ? 1.6:1
        for (start,end) in [(b.minX,o.minX),(b.maxX,o.maxX)] {
            line(start,o.midY,end,o.midY,red,weight)
            for x in [start,end] {line(x,o.midY-tick,x,o.midY+tick,red,weight)}
        }
        for (start,end) in [(b.minY,o.minY),(b.maxY,o.maxY)] {
            line(o.midX,start,o.midX,end,red,weight)
            for y in [start,end] {line(o.midX-tick,y,o.midX+tick,y,red,weight)}
        }
        let inset = min(large ? 14:3,min(o.width,o.height)*0.24)
        let y = o.maxY-inset, x = o.maxX-inset
        let arrow = min(large ? 5:1.8,inset*0.65)
        line(o.minX,y,o.maxX,y,gold,weight)
        line(x,o.minY,x,o.maxY,gold,weight)
        for sign:CGFloat in [-1,1] {
            let a = arrow*sign*0.55
            line(o.minX,y,o.minX+arrow,y+a,gold,weight)
            line(o.maxX,y,o.maxX-arrow,y+a,gold,weight)
            line(x,o.minY,x+a,o.minY+arrow,gold,weight)
            line(x,o.maxY,x+a,o.maxY-arrow,gold,weight)
        }
        guard large else {return}
        let cut = job.cut
        func tag(_ text:String,_ px:CGFloat,_ py:CGFloat,_ ink:Color,_ rotated:Bool = false) {
            var ctx = g
            ctx.translateBy(x:px,y:py)
            if rotated {ctx.rotate(by:.degrees(-90))}
            let t = ctx.resolve(Text(text).font(.system(size:11,weight:.bold,design:.rounded)).foregroundStyle(ink))
            let size = t.measure(in:CGSize(width:300,height:24))
            let rect = CGRect(x:-size.width/2-4,y:-9,width:size.width+8,height:18)
            ctx.fill(Path(roundedRect:rect,cornerRadius:4),with:.color(pine))
            ctx.draw(t,at:.zero)
        }
        let labels = cut.back.map(job.show)
        let mx = min(b.midX+32,max(b.midX-32,o.midX))
        let my = min(b.midY+36,max(b.midY-36,o.midY))
        tag("Left "+labels[0],b.minX-30,my,cream,true)
        tag("Right "+labels[1],b.maxX+30,my,cream,true)
        tag("Top "+labels[2],mx,b.minY-18,cream)
        tag("Bottom "+labels[3],mx,b.maxY+18,cream)
        tag("Width "+job.show(cut.window[0]),b.midX,b.maxY+41,gold)
        tag("Height "+job.show(cut.window[1]),b.maxX+53,b.midY,gold,true)
    }
}
struct Scene:View {
    let job:Job
    var large = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        GeometryReader {p in
            let w = p.size.width, h = p.size.height
            let d = min(w,h)
            let rule:CGFloat = large ? 20:min(16,max(4,d*0.13))
            let narrow = w < 26
            let corner:CGFloat = large ? 44:narrow ? min(11,w*0.64):min(w*0.38,max(10,d*(w > h*1.6 ? 0.79:0.37)))
            let left:CGFloat = large ? 48:2
            let right:CGFloat = large ? 70:narrow ? 2:corner+1
            let top:CGFloat = rule+(large ? 34:1.5)
            let bottom:CGFloat = large ? 58:narrow ? corner+1:2
            let space = CGSize(width:max(1,w-left-right),height:max(1,h-top-bottom))
            let plan = Plan(cut:job.cut,space:space)
            ZStack(alignment:.topLeading){
                GridMat(step:large ? 12:6)
                Rule().frame(height:rule)
                Drawing(plan:plan,job:job,large:large,guides:large || d >= 35)
                    .position(x:left+space.width/2,y:top+space.height/2)
                    .animation(reduced ? nil:.easeInOut(duration:0.38),value:plan)
                Corners().frame(width:corner,height:corner)
                    .position(x:large ? corner/2+2:w-corner/2,y:h-corner/2-1)
            }
        }
    }
}
