import SwiftUI

func ink(_ hex:Int)->Color {Color(red:Double(hex>>16)/255,green:Double(hex>>8&255)/255,blue:Double(hex&255)/255)}
let plum=ink(0x422841),cream=ink(0xfff4dc),mint=ink(0x96e0c8),rose=ink(0xff947f)
let papers=[0xffa48b,0x98dacd,0xffcf70,0xc4adf9,0x97ccf5,0xf79abd,0xc0df83,0xffbe75,0x94dada,0xedacff]

struct Fibers:View {
    var body:some View {
        Canvas {ctx,s in
            var path=Path()
            for i in 0..<Int(s.width*s.height/38){
                let p=CGPoint(x:CGFloat(i*157%997)/997*s.width,y:CGFloat(i*311%991)/991*s.height)
                path.move(to:p);path.addLine(to:CGPoint(x:p.x+CGFloat(i%4),y:p.y+CGFloat(i%5)-2))
            }
            ctx.stroke(path,with:.color(.white.opacity(0.13)),lineWidth:0.65)
        }.allowsHitTesting(false)
    }
}
struct Flake:View {
    let days:Int
    var body:some View {
        Canvas {g,size in
            let r=min(size.width,size.height)/2
            g.translateBy(x:size.width/2,y:size.height/2)
            g.scaleBy(x:r/100,y:r/100)
            for i in 0..<6 {
                var p=Path()
                p.addLines([CGPoint.zero,CGPoint(x:-23,y:-40),CGPoint(x:-17,y:-43),CGPoint(x:-32,y:-60),CGPoint(x:-30,y:-75),CGPoint(x:-15,y:-64),CGPoint(x:-16,y:-86),CGPoint(x:0,y:-100),CGPoint(x:16,y:-86),CGPoint(x:15,y:-64),CGPoint(x:30,y:-75),CGPoint(x:32,y:-60),CGPoint(x:17,y:-43),CGPoint(x:23,y:-40)])
                p.closeSubpath()
                for j in 0..<3 where (days==0 ? 0 : (days-1)%18+1)>j*6+i {
                    let y=CGFloat([-31,-55,-80][j])
                    p.addLines([CGPoint(x:0,y:y-11),CGPoint(x:13,y:y),CGPoint(x:0,y:y+11),CGPoint(x:-13,y:y),CGPoint(x:0,y:y-11)])
                }
                g.fill(p,with:.linearGradient(Gradient(colors:[ink(papers[(max(0,days-1)/18+i%2)%10]),cream,.white]),startPoint:CGPoint(x:-12,y:0),endPoint:CGPoint(x:17,y:-63)),style:FillStyle(eoFill:true))
                if days>0 && (days-1)%6==i {
                    let y=CGFloat([-31,-55,-80][(days-1)%18/6])
                    var latest=Path()
                    latest.addLines([CGPoint(x:0,y:y-12),CGPoint(x:14,y:y),CGPoint(x:0,y:y+12),CGPoint(x:-14,y:y)])
                    latest.closeSubpath()
                    g.fill(latest,with:.color(ink(0x250e30)))
                }
                g.rotate(by:.degrees(60))
            }
            g.fill(Path(ellipseIn:CGRect(x:-10,y:-10,width:20,height:20)),with:.color(plum))
        }.shadow(color:.black.opacity(0.36),radius:1,y:2)
    }
}

struct Sheet:View,Animatable {
    let puzzle:Puzzle
    let color:Color
    var depth:CGFloat
    var cut:CGFloat
    var explaining=false
    var animatableData:AnimatablePair<CGFloat,CGFloat>{
        get{.init(depth,cut)}
        set{depth=newValue.first;cut=newValue.second}
    }
    var body:some View {
        Canvas {g,size in
            let n=CGFloat(puzzle.n),u=size.width/n
            let k=min(puzzle.folds.count-1,max(0,Int(depth)))
            let line=puzzle.folds[k]
            let t=(1-cos(.pi*min(1,max(0,depth-CGFloat(k)))))/2
            let f=1-t
            func pos(_ p:CGPoint,_ amount:CGFloat)->CGPoint {
                let q=line.flip(p,amount)
                return CGPoint(x:q.x*u,y:q.y*u)
            }
            if size.width>120 && depth>0 {
                let layers=Int(ceil(depth))
                let outline=puzzle.polygons[layers].map{pos($0,0)}
                let center=outline.reduce(CGPoint.zero){CGPoint(x:$0.x+$1.x,y:$0.y+$1.y)}
                let cx=center.x/CGFloat(outline.count), cy=center.y/CGFloat(outline.count)
                let dx:CGFloat=abs(cx-size.width/2)<1 ? 0 : cx>size.width/2 ? -1 : 1
                let dy:CGFloat=abs(cy-size.height/2)<1 ? 0 : cy>size.height/2 ? -1 : 1
                for j in (1...layers).reversed(){
                    let shift=CGFloat(j)*4.8*min(1,depth)
                    var edge=Path()
                    edge.addLines(outline.map{CGPoint(x:$0.x+dx*shift,y:$0.y+dy*shift*(outline.count==3 && dx != 0 ? 0.38 : 1))})
                    edge.closeSubpath()
                    g.drawLayer { layer in
                        layer.addFilter(.shadow(color:plum.opacity(0.8),radius:2,y:1.5))
                        layer.fill(edge,with:.color(color))
                        layer.fill(edge,with:.color(j%2==0 ? cream.opacity(0.55) : plum.opacity(0.18)))
                        layer.stroke(edge,with:.color(cream.opacity(0.95)),lineWidth:1.3)
                    }
                }
            }
            func half(_ amount:CGFloat,_ flap:Bool){
                var ctx=g
                var shape=Path()
                shape.addLines(puzzle.polygons[k+1].map{pos($0,amount)})
                shape.closeSubpath()
                let lift=sin(t * .pi)
                if flap && lift>0.01 {
                    ctx.drawLayer {layer in
                        layer.addFilter(.shadow(color:.black.opacity(0.5),radius:u*0.27*lift,x:u*0.15*lift,y:u*0.18*lift))
                        layer.fill(shape,with:.color(color))
                    }
                }
                if flap && t>0.95 && size.width>120 {
                    ctx.drawLayer {layer in
                        layer.addFilter(.shadow(color:plum.opacity(0.62),radius:2,y:2))
                        layer.fill(shape,with:.color(color))
                    }
                }
                ctx.clip(to:shape)
                ctx.fill(shape,with:.linearGradient(Gradient(colors:[cream,color,color]),startPoint:.zero,endPoint:CGPoint(x:size.width,y:size.height)))
                ctx.fill(shape,with:.color(.black.opacity(flap ? 0.22*lift+0.12*t : 0)))
                var grid=Path()
                for i in 1..<puzzle.n {
                    let a=CGFloat(i)
                    grid.move(to:pos(CGPoint(x:a,y:0),amount));grid.addLine(to:pos(CGPoint(x:a,y:n),amount))
                    grid.move(to:pos(CGPoint(x:0,y:a),amount));grid.addLine(to:pos(CGPoint(x:n,y:a),amount))
                }
                ctx.stroke(grid,with:.color(plum.opacity(0.36)),lineWidth:0.8)
                for crease in puzzle.folds.dropFirst(k) {
                    let v=CGPoint(x:crease.b,y:-crease.a)
                    let m=CGPoint(x:n/2,y:n/2)
                    let center=crease.flip(m,0.5)
                    var path=Path()
                    path.move(to:pos(CGPoint(x:center.x-n*v.x,y:center.y-n*v.y),amount))
                    path.addLine(to:pos(CGPoint(x:center.x+n*v.x,y:center.y+n*v.y),amount))
                    ctx.drawLayer {layer in
                        layer.addFilter(.blur(radius:u*0.066))
                        layer.stroke(path,with:.color(plum.opacity(0.32)),lineWidth:u*0.12)
                    }
                    ctx.stroke(path,with:.color(.white.opacity(0.7)),lineWidth:1)
                }
                if cut>0 {
                    for (index,hole) in puzzle.holes(k+1).enumerated(){
                        let p=pos(hole,amount),r=max(1.4,u*0.29)*cut
                        var path=Path(ellipseIn:CGRect(x:-r,y:-r,width:r*2,height:r*2))
                        let angle=atan2(line.b,line.a)
                        path=path.applying(CGAffineTransform(translationX:p.x,y:p.y).rotated(by:angle).scaledBy(x:1-2*amount,y:1).rotated(by:-angle))
                        ctx.stroke(path,with:.color(cream),lineWidth:size.width<120 ? 1 : 2)
                        let step=flap && amount>0.5 ? puzzle.folds.count-k : puzzle.origin(index)
                        ctx.fill(path,with:.color(explaining ? trace[step] : plum))
                        if explaining && step>0 && size.width>120 && (t==0 || t==1) {
                            ctx.draw(Text(String(step)).font(.system(size:12,weight:.bold)).foregroundColor(.white),at:p)
                        }
                    }
                }
            }
            half(0,false)
            half(f,true)
        }.shadow(color:.black.opacity(0.35),radius:4,x:1,y:5)
    }
}

let trace=[plum,ink(0x006657),ink(0xad3029),ink(0x483597)]

struct CreaseMap:View {
    let puzzle:Puzzle
    var body:some View {
        Canvas {ctx,size in
            ctx.translateBy(x:22,y:22)
            let u=(size.width-44)/CGFloat(puzzle.n)
            for index in puzzle.folds.indices {
                let step=puzzle.folds.count-index
                let parts=puzzle.segments(index)
                for part in parts {
                    var line=Path()
                    line.addLines(part.map{CGPoint(x:$0.x*u,y:$0.y*u)})
                    ctx.stroke(line,with:.color(trace[step]),style:StrokeStyle(lineWidth:1.6,dash:[5,3]))
                }
                let n=CGFloat(puzzle.n)
                if let end=parts.first?.first(where:{$0.x==0 || $0.x==n || $0.y==0 || $0.y==n}){
                    let x=end.x*u, y=end.y*u
                    let p=CGPoint(x:x+(end.x==0 ? -11 : end.x==n ? 11 : 0),
                                  y:y+(end.x==0 || end.x==n ? 0 : end.y==0 ? -11 : 11))
                    let badge=Path(ellipseIn:CGRect(x:p.x-9,y:p.y-9,width:18,height:18))
                    ctx.fill(badge,with:.color(trace[step]))
                    ctx.stroke(badge,with:.color(cream),lineWidth:1)
                    ctx.draw(Text(String(step)).font(.system(size:12,weight:.bold)).foregroundColor(.white),at:p)
                }
            }
        }.padding(-22)
    }
}
