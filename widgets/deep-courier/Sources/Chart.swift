import SwiftUI

struct Chart:View {
    let v:Voyage
    var body:some View {
        VStack(spacing:10) {
            HStack {
                Text("The mail route").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                Text("\(v.count) of 10 parcels delivered").foregroundStyle(mint)
            }.padding(.horizontal,24)
            ZStack {
                Canvas { g,_ in
                    var path = Path()
                    path.move(to:CGPoint(x:80,y:34))
                    path.addLine(to:CGPoint(x:565,y:34))
                    path.addCurve(to:CGPoint(x:565,y:129),control1:CGPoint(x:652,y:34),control2:CGPoint(x:652,y:129))
                    path.addLine(to:CGPoint(x:80,y:129))
                    g.stroke(path,with:.color(mint.opacity(0.6)),style:StrokeStyle(lineWidth:2,dash:[5,6]))
                }
                ForEach(0..<10,id:\.self) { i in
                    let complete = i<v.count
                    let here = i==v.area
                    VStack(spacing:9) {
                        ZStack {
                            Circle().fill(here ? gold:complete ? teal:night)
                                .overlay(Circle().strokeBorder(here ? paper:sea,lineWidth:2))
                            if complete {
                                Image(systemName:"checkmark").foregroundStyle(here ? night:paper)
                            } else {
                                Text(String(i+1)).foregroundStyle(here ? night:paper)
                            }
                        }.font(.system(size:17,weight:.bold,design:.rounded)).frame(width:42,height:42)
                        Text(Cove.route[i].name).font(.system(size:12,weight:.semibold))
                            .foregroundStyle(here ? gold:foam).padding(.horizontal,2).background(navy)
                    }
                    .position(x:82+121*Double(i<5 ? i:9-i),y:i<5 ? 46:141)
                }
            }.frame(height:181)
            HStack(spacing:10) {
                Canvas { g,_ in Press(g:g).at(V(19,19),0.78).jelly(0,glow:23) }.frame(width:38,height:40)
                Text("Sting costs 6 s")
                Spacer()
                Image(systemName:"wind").font(.title2).foregroundStyle(mint)
                Text("Currents push")
                Spacer()
                Image(systemName:"arrowtriangle.right.fill").foregroundStyle(gold)
                Text("Follow in the dark")
            }.padding(.horizontal,28)
        }.font(.system(size:13,weight:.semibold))
    }
}

struct Homecoming:View {
    var body:some View {
        ZStack {
            Canvas { g,_ in
                let a = Press(g:g)
                a.box(0,0,648,320,0,navy)
                for i in 0..<34 {
                    let angle = Double(i)*tau/34
                    let b = a.at(V(324,80),1,angle)
                    b.cut([V(59,-1),V(148,-6),V(151,5)],teal.opacity(0.3))
                }
                a.box(109,137,430,48,0,navy)
                a.dot(324,80,53,gold)
                a.dot(324,80,48,sea,3,night)
                a.at(V(324,82),1.42,-0.12).sub(0,false)
                for i in 0..<6 {
                    let p = V(104+Double(i)*88,228+10*sin(Double(i)*4))
                    a.at(p,1.18).friend(i,Double(i))
                    a.shine(p+V(-42,-26),5,gold)
                }
                for i in [0.0,648.0] {
                    let s = i==0 ? 1.0:-1.0
                    a.at(V(i+21*s,324),1.73,0.21*s).fan(redInk)
                    a.at(V(i+90*s,330),1.22,0.18*s).fan(gold)
                    a.at(V(i+52*s,60),1.36,-0.2*s).envelope()
                }
                for j in 0..<3 {
                    var waves = [V]()
                    for i in 0...194 {
                        let x = 130+Double(i)*2
                        waves.append(V(x,283+Double(j)*8+3*cos(x/6)))
                    }
                    a.line(waves,j==0 ? mint:teal,1.8)
                }
            }
            Text("Every parcel found a home")
                .font(.system(size:25,weight:.bold,design:.serif))
        }
    }
}
