import SwiftUI
let ink = Color(red:0.19,green:0.24,blue:0.13)
let paper = Color(red:0.93,green:0.885,blue:0.73)
let rust = Color(red:0.68,green:0.21,blue:0.09)
struct Sample {
    let p:CGPoint
    let angle,depth,time:Double
}
func samples(_ nodes:[Node]) -> [Sample] {
    var result=[Sample]()
    var previous=nodes[0]
    for i in 1..<nodes.count {
        let a=nodes[max(i-2,0)], b=nodes[i-1], c=nodes[i], d=nodes[min(i+1,nodes.count-1)]
        let n=Int(hypot(c.x-b.x,c.y-b.y)*2)+1
        for j in 1...n {
            let t=Double(j)/Double(n)
            func f(_ a:Double,_ b:Double,_ c:Double,_ d:Double)->Double {
                let v=(c-a)/2, w=(d-b)/2
                return b+t*(v+t*(3*(c-b)-2*v-w+t*(2*(b-c)+v+w)))
            }
            let x=f(a.x,b.x,c.x,d.x), y=f(a.y,b.y,c.y,d.y)
            if hypot(x-previous.x,y-previous.y)<1.35 && j<n {continue}
            let angle=atan2(y-previous.y,x-previous.x)
            result.append(Sample(p:CGPoint(x:x,y:y),angle:angle,depth:c.z,time:Double(c.step)+(Double(nodes[1..<i].filter{$0.step==c.step}.count)+t)/Double(nodes.dropFirst().filter{$0.step==c.step}.count)))
            previous=Node(x,y,0,0)
        }
    }
    return result
}
let tracks=lessons.map{$0.cords.map(samples)}
struct Rope:View, Animatable {
    let index:Int
    var progress:Double
    var small=false
    var animatableData:Double {
        get {progress}
        set {progress=newValue}
    }
    var body:some View {
        Canvas { g,size in
            let scale=min(size.width/360,size.height/190)
            g.translateBy(x:(size.width-360*scale)/2,y:(size.height-190*scale)/2)
            g.scaleBy(x:scale,y:scale)
            let width:Double=small ? 24:15
            let lesson=lessons[index]
            var layers=[(Double,Int,Int,Int)]()
            for (id,track) in tracks[index].enumerated() {
                var start=0
                for i in track.indices where track[i].time<=progress {
                    if i+1==track.count || track[i+1].time>progress || track[i+1].depth != track[i].depth {
                        layers.append((track[i].depth,id,start,i))
                        start=i
                    }
                }
            }
            func wood(_ path:Path) {
                g.fill(path,with:.color(Color(red:0.71,green:0.63,blue:0.44)))
                g.stroke(path,with:.color(ink),lineWidth:2)
            }
            if lesson.post { wood(Path(ellipseIn:CGRect(x:46,y:46,width:42,height:42))) }
            if lesson.pole {
                layers.append((1,0,0,0))
            }
            for (depth,id,start,end) in layers.sorted(by:{$0.0<$1.0}) {
                if lesson.pole && depth==1 {
                    wood(Path(roundedRect:CGRect(x:15,y:56,width:330,height:78),cornerRadius:9))
                    for i in 0..<8 {
                        var line=Path()
                        let y=64+Double(i)*9
                        line.move(to:CGPoint(x:23,y:y))
                        line.addQuadCurve(to:CGPoint(x:337,y:y),control:CGPoint(x:205,y:y+sin(y)*10))
                        g.stroke(line,with:.color(ink.opacity(0.22)),lineWidth:1)
                    }
                    continue
                }
                let track=tracks[index][id]
                let last=track[end]
                let tip=end+1==track.count || track[end+1].time>progress
                var path=Path()
                path.addLines(track[start...end].map{$0.p})
                let base=id==0 ? Color(red:0.83,green:0.56,blue:0.24):Color(red:0.35,green:0.49,blue:0.33)
                let light=id==0 ? Color(red:1,green:0.84,blue:0.53):Color(red:0.71,green:0.79,blue:0.52)
                func stroke(_ w:Double,_ color:Color) {
                    g.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
                }
                stroke(width+4,ink)
                stroke(width,base)
                stroke(width*0.68,light)
                var seams=Path()
                for i in start...end where i % (small ? 10:6)==0 {
                    let s=track[i]
                    var seam=Path()
                    seam.move(to:CGPoint(x:-width*0.28,y:-width/2))
                    seam.addQuadCurve(to:CGPoint(x:width*0.28,y:width/2),control:CGPoint(x:width*0.3,y:-width*0.18))
                    seams.addPath(seam,transform:CGAffineTransform(translationX:s.p.x,y:s.p.y).rotated(by:s.angle))
                }
                g.stroke(seams,with:.color(ink.opacity(0.76)),lineWidth:small ? 3:1.5)
                if tip {
                    var cap=g
                    cap.translateBy(x:last.p.x,y:last.p.y)
                    cap.rotate(by:.radians(last.angle))
                    let wrap=Path(roundedRect:CGRect(x:-width*0.84,y:-width*0.55,width:width*1.3,height:width*1.1),cornerRadius:3)
                    cap.fill(wrap,with:.color(id==0 ? rust:ink))
                    cap.stroke(wrap,with:.color(ink),lineWidth:1.6)
                    cap.fill(Path(CGRect(x:0,y:-width/2,width:2,height:width)),with:.color(paper))
                }
            }
        }
    }
}
