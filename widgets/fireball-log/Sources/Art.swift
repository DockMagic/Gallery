import SwiftUI

let ink = Color(red:0.19,green:0.12,blue:0.08)
let cream = Color(red:1,green:0.93,blue:0.75)
let brass = Color(red:0.89,green:0.64,blue:0.32)
let felt = Color(red:0.04,green:0.21,blue:0.22)
let rust = Color(red:0.61,green:0.21,blue:0.07)

struct Surface:View {
    var paper = false
    var body:some View {
        let colors = paper ? [cream,Color(red:0.91,green:0.81,blue:0.62)] : [ink,Color(red:0.48,green:0.245,blue:0.115),ink,Color(red:0.37,green:0.17,blue:0.075)]
        LinearGradient(colors:colors,startPoint:.top,endPoint:.bottom).overlay {
            Canvas { g,s in
                for i in 0..<Int(s.height/2) {
                    let y = CGFloat(2*i)
                    var p = Path()
                    p.move(to:.init(x:0,y:y))
                    p.addQuadCurve(to:.init(x:s.width,y:y),control:.init(x:s.width*0.6,y:y+sin(y*7)*4))
                    g.stroke(p,with:.color((i%3 == 0 ? Color.white : Color.black).opacity(paper ? 0.045 : 0.16)),lineWidth:0.65)
                }
            }
        }
    }
}

struct Specimen:View {
    var size:Double
    var seed:Int

    static func outline(_ seed:Int)->[CGPoint] {
        let phase = Double(seed % 10007)
        return (0..<32).map { i in
            let a = Double(i)*Double.pi/16
            let broad = 4*cos(3*a+phase) + 3*sin(5*a-phase*0.72)
            let grit = 3*cos(13*a+phase*0.31) + 2*sin(8*a+phase)
            let radius = 36 + broad + grit
            return CGPoint(x:radius*cos(a),y:radius*sin(a)*(0.84+0.11*cos(phase)))
        }
    }
    var body:some View {
        Canvas { g,s in
            let d = min(s.width,s.height)
            g.translateBy(x:s.width/2,y:s.height/2)
            let scale = (0.64+sqrt(size)*0.36)*d/100
            g.scaleBy(x:scale,y:scale)
            let rim = Self.outline(seed)
            var rock = Path()
            for i in rim.indices {
                let a = rim[i], b = rim[(i+1)%rim.count]
                let mid = CGPoint(x:(a.x+b.x)/2,y:(a.y+b.y)/2)
                if i == 0 {rock.move(to:mid)}
                else {rock.addQuadCurve(to:mid,control:a)}
            }
            rock.addQuadCurve(to:CGPoint(x:(rim[0].x+rim[1].x)/2,y:(rim[0].y+rim[1].y)/2),control:rim[0])
            rock.closeSubpath()
            g.drawLayer { shadow in
                shadow.translateBy(x:2,y:5)
                shadow.addFilter(.blur(radius:scale*3))
                shadow.fill(rock,with:.color(.black.opacity(0.84)))
            }
            let light = CGPoint(x:-16,y:-23)
            let shade = Gradient(colors:[Color(white:0.54),Color(white:0.29),Color(white:0.13),Color(white:0.045)])
            g.fill(rock,with:.radialGradient(shade,center:light,startRadius:0,endRadius:55))
            g.clip(to:rock)
            g.stroke(rock,with:.radialGradient(Gradient(colors:[.white.opacity(0.22),.clear]),center:light,startRadius:0,endRadius:30),lineWidth:2)
            for (start,end,depth) in [(14,20,0.53),(20,24,0.64),(25,30,0.45),(2,9,0.59)] {
                func inside(_ index:Int)->CGPoint {
                    CGPoint(x:rim[index].x*depth,y:rim[index].y*depth)
                }
                var facet = Path()
                facet.addLines(Array(rim[start...end])+[inside(end-1),inside(start+1)])
                let color = start == 20 ? cream.opacity(0.22) : Color.black.opacity(0.26)
                g.fill(facet,with:.linearGradient(Gradient(colors:[color,.clear]),startPoint:inside(start+1),endPoint:rim[end]))
            }
            if d > 18 {
                for i in 0..<5 {
                    let angle = Double(seed % 97)+Double(i)*2.4
                    let x = cos(angle)*Double(9+i*4)
                    let y = sin(angle)*Double(6+i*4)
                    let r = 2.7+1.45*cos(angle*3)
                    let rect = CGRect(x:x-r,y:y-r,width:r*2.3,height:r*1.65)
                    g.fill(Path(ellipseIn:rect.offsetBy(dx:0.4,dy:1)),with:.color(cream.opacity(0.41)))
                    g.fill(Path(ellipseIn:rect),with:.linearGradient(Gradient(colors:[.black,Color(white:0.23)]),startPoint:.init(x:x,y:y-r),endPoint:.init(x:x,y:y+r)))
                }
            }
        }
    }
}

struct Well:View {
    var body:some View {
        GeometryReader { p in
            let lip = min(3,min(p.size.width,p.size.height)*0.065)
            let shape = RoundedRectangle(cornerRadius:lip*1.5)
            shape.fill(felt.shadow(.inner(color:.black.opacity(0.86),radius:lip*1.5,x:lip*0.6,y:lip)))
                .overlay(shape.strokeBorder(LinearGradient(colors:[ink,.black.opacity(0.6),brass],startPoint:.top,endPoint:.bottom),lineWidth:lip))
                .background(shape.fill(ink))
        }
    }
}

struct Meteor:View {
    let ratio:Double
    var seed:Int = 9
    var body:some View {
        ZStack {
            Well()
            Specimen(size:ratio,seed:seed)
        }
    }
}

struct Slip:View {
    var body:some View {
        GeometryReader { p in
            let pin = min(9,p.size.height*0.12)
            Surface(paper:true).clipShape(RoundedRectangle(cornerRadius:2))
                .shadow(color:.black.opacity(0.8),radius:1,y:1)
                .overlay(alignment:.topLeading){
                    if p.size.width >= 40 {
                        Circle().fill(RadialGradient(colors:[.white,brass,ink],center:.init(x:0.32,y:0.26),startRadius:0,endRadius:pin*0.77))
                            .frame(width:pin,height:pin).shadow(color:ink,radius:0.7,y:1).padding(1.5)
                    }
                }
        }
    }
}

struct Globe:View {
    let item:Report
    // Coarse coastline polygons in longitude and latitude.
    static let land:[[(Double,Double)]] = [
        [(-168,66),(-142,71),(-123,69),(-94,74),(-55,52),(-80,32),(-98,19),(-80,9),(-90,8),(-117,29),(-130,55)],
        [(-82,9),(-65,12),(-35,-6),(-52,-31),(-69,-56),(-78,-16)],
        [(-53,59),(-73,79),(-20,83),(-27,68)],
        [(-17,15),(-6,36),(12,37),(32,31),(43,12),(52,11),(34,-27),(19,-35),(10,-5),(-13,5)],
        [(-10,36),(-7,49),(14,56),(23,71),(47,65),(104,76),(178,66),(139,47),(121,26),(105,5),(95,21),(77,7),(68,23),(54,26),(45,13),(34,36)],
        [(112,-22),(134,-12),(143,-11),(154,-28),(146,-39),(131,-32),(115,-35)],
        [(165,-46),(179,-36),(173,-45)],[(129,32),(145,45),(141,34)],[(95,5),(155,-6),(136,-11),(110,-8)]
    ]
    var body:some View {
        Canvas { g,s in
            let r = min(s.width,s.height)/2-2
            g.translateBy(x:s.width/2,y:s.height/2)
            let circle = Path(ellipseIn:CGRect(x:-r,y:-r,width:2*r,height:2*r))
            g.stroke(circle,with:.color(brass),lineWidth:3)
            g.fill(circle,with:.color(felt))
            g.clip(to:circle)
            let center = (item.lon ?? 0)-20
            let tilt = (item.lat ?? 0)*0.7 * .pi/180
            func project(_ lon:Double,_ lat:Double)->CGPoint? {
                let a = (lon-center)*Double.pi/180,b = lat*Double.pi/180
                let z = cos(b)*cos(a)
                if z*cos(tilt)+sin(b)*sin(tilt)<0{return nil}
                return CGPoint(x:r*cos(b)*sin(a),y:r*(z*sin(tilt)-sin(b)*cos(tilt)))
            }
            for shape in Self.land {
                var points = [CGPoint]()
                for i in shape.indices {
                    let a = shape[i],b = shape[(i+1)%shape.count]
                    for j in 0..<16 {
                        let t = Double(j)/16
                        if let p = project(a.0+(b.0-a.0)*t,a.1+(b.1-a.1)*t){points.append(p)}
                    }
                }
                if points.count>2 {
                    var path = Path()
                    path.addLines(points)
                    g.fill(path,with:.color(Color(red:0.68,green:0.72,blue:0.48)))
                }
            }
            for i in -6...6 {
                var path = Path()
                for j in -90...90 {
                    if let p = project(Double(i*30),Double(j)){
                        if path.isEmpty {path.move(to:p)} else {path.addLine(to:p)}
                    }
                }
                g.stroke(path,with:.color(cream.opacity(0.27)),lineWidth:0.55)
            }
            g.fill(circle,with:.radialGradient(Gradient(colors:[.white.opacity(0.21),.clear,.black.opacity(0.56)]),center:.init(x:-r*0.35,y:-r*0.4),startRadius:0,endRadius:r*1.45))
            if let a = item.lat,let b = item.lon,let p = project(b,a){
                let pin = Path(ellipseIn:CGRect(x:p.x-4,y:p.y-4,width:8,height:8))
                g.stroke(pin,with:.color(cream),lineWidth:3)
                g.fill(pin,with:.color(.red))
            }
        }
    }
}
