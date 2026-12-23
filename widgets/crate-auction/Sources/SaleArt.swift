import SwiftUI

struct Turn<Back:View,Front:View>: View, Animatable {
    var angle:Double
    let back:Back
    let front:Front
    var animatableData:Double {
        get { angle }
        set { angle = newValue }
    }
    var body:some View {
        ZStack {
            if angle < 90 { back } else { front }
        }
        .rotation3DEffect(.degrees(angle < 90 ? angle : angle-180),axis:(0,1,0),perspective:0.32)
    }
}

struct Weathering:ViewModifier {
    var stencil = false
    func body(content:Content) -> some View {
        content.mask {
            Canvas { g,s in
                g.fill(Path(CGRect(origin:.zero,size:s)),with:.color(.white))
                g.blendMode = .destinationOut
                if stencil {
                    let y = s.height*0.51
                    g.fill(Path(CGRect(x:0,y:y,width:s.width,height:max(0.55,s.height*0.042))),with:.color(.black))
                }
                for i in 0..<Int(s.width*s.height/9) {
                    let x = CGFloat((i*937)%1031)/1031*s.width
                    let y = CGFloat((i*i*73+i*7)%991)/991*s.height
                    g.fill(Path(CGRect(x:x,y:y,width:CGFloat(1+i%3),height:0.75)),with:.color(.black.opacity(0.36)))
                }
            }
        }.compositingGroup()
    }
}

struct BidSlate:View {
    let sale:Sale
    let index:Int
    let paid:Bool
    let animate:Bool
    var body:some View {
        Turn(angle:sale.winner == nil ? 0 : 180,back:side(false),front:side(true))
            .animation(animate ? .easeInOut(duration:0.53) : nil,value:sale.winner != nil)
            .rotationEffect(.degrees([-2,1,-1][index]))
    }
    func side(_ front:Bool) -> some View {
        ZStack {
            Timber()
            RoundedRectangle(cornerRadius:2)
                .fill(RadialGradient(colors:[Color(0x39514c),Color(0x152727)],center:.center,startRadius:3,endRadius:96))
                .overlay(RoundedRectangle(cornerRadius:2).strokeBorder(ink,lineWidth:2))
                .padding(7)
            Canvas { g,_ in
                for i in 0..<460 {
                    let x = 11+CGFloat(i*53%113)
                    let y = 11+CGFloat(i*i*17%127)
                    g.fill(Path(CGRect(x:x,y:y,width:CGFloat(i%11+1),height:0.8)),with:.color(cream.opacity(0.065)))
                }
            }
            VStack(spacing:0) {
                Text(["You","Moss · cautious","Flint · bold"][index]).font(.custom("ChalkboardSE-Bold",size:14))
                Text(money((paid ? sale.coins : sale.openingCoins)[index])).foregroundStyle(gold).font(.custom("ChalkboardSE-Regular",size:16))
                ZStack {
                    if front, let bids = sale.bids {
                        Text("Bid \(bids[index])").font(.custom("ChalkboardSE-Bold",size:26)).rotationEffect(.degrees(-4))
                        if sale.winner == index {
                            ForEach(0..<3,id:\.self) { n in
                                Ellipse().stroke(gold.opacity(n == 0 ? 0.95 : 0.58),lineWidth:n == 0 ? 2.6 : 1.4)
                                    .frame(width:108+CGFloat(n*3),height:47+CGFloat(n))
                                    .rotationEffect(.degrees(Double(-7+n*3)))
                            }
                        }
                    } else {
                        Text("×").font(.custom("ChalkboardSE-Bold",size:39)).rotationEffect(.degrees(-9)).offset(y:-8)
                        Text("SEALED").font(.custom("ChalkboardSE-Bold",size:12)).tracking(1.5).offset(y:16)
                    }
                }.frame(height:61)
                Text(index == 0 || front ? "Clue  \(sale.clues[index])" : "Private clue").font(.custom("ChalkboardSE-Regular",size:14))
            }.modifier(Weathering())
        }.frame(width:146,height:152)
    }
}

struct LotCrate:View {
    let sale:Sale?
    let open:Bool
    let raised:Bool
    let animate:Bool
    var body:some View {
        ZStack(alignment:.top) {
            RoundedRectangle(cornerRadius:5).fill(ink).frame(width:166,height:39).offset(y:100)
            HingedLid(angle:open ? 161 : 57)
                .frame(width:192,height:148)
            .animation(animate ? .spring(duration:0.41,bounce:0.24) : nil,value:open)
            if let sale {
                HStack(alignment:.bottom,spacing:1) {
                    ForEach(0..<3,id:\.self) { i in
                        ZStack(alignment:.bottom) {
                            ForEach(0..<sale.clues[i],id:\.self) { j in
                                Ellipse().fill(LinearGradient(colors:[cream,gold,Color(0xc67510)],startPoint:.topLeading,endPoint:.bottomTrailing))
                                    .overlay(Ellipse().strokeBorder(Color(0x793806),lineWidth:1.5))
                                    .frame(width:42,height:12).offset(y:-CGFloat(j)*2.8)
                            }
                        }
                    }
                }.offset(y:open ? 119 : 159)
                .animation(animate ? .easeOut(duration:0.29).delay(0.08) : nil,value:open)
                Text("Value  \(sale.value)").font(.system(size:23,weight:.black,design:.serif))
                    .foregroundStyle(ink).padding(.horizontal,12).padding(.vertical,4)
                    .background(RoundedRectangle(cornerRadius:4).fill(LinearGradient(colors:[cream,gold],startPoint:.top,endPoint:.bottom)))
                    .rotationEffect(.degrees(-3)).offset(y:raised ? 54 : 142)
                    .animation(animate ? .spring(duration:0.36,bounce:0.16) : nil,value:raised)
            }
            ZStack {
                Timber(brace:true)
                VStack(spacing:1) {
                    Text(sale.map { "CRATE \($0.round) OF 8" } ?? "PORT SALE").font(.system(size:13,weight:.black))
                    Text(sale.map { "Clue  \($0.clues[0])" } ?? "Pier East").font(.system(size:20,weight:.black,design:.serif))
                }.padding(5).background(cream).foregroundStyle(ink).rotationEffect(.degrees(-4))
            }.frame(width:168,height:79).offset(y:124)
        }.frame(width:192,height:220,alignment:.top)
    }
}

struct StampedWood:View {
    var body:some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[Color(0xffda95),Color(0xe8a55b)]),startPoint:.zero,endPoint:.init(x:0,y:h)))
            for i in 0..<Int(h*1.6) {
                let x = CGFloat(i*79%101)/101*w
                let y = CGFloat(i*23%97)/97*h
                g.fill(Path(CGRect(x:x,y:y,width:w*0.18,height:0.6)),with:.color((i%2 == 0 ? cream : ink).opacity(0.13)))
            }
        }
    }
}

struct PurseStamp:View {
    let amount:Int?
    let title:String
    let wide:Bool
    let full:Bool
    let h:CGFloat
    var body:some View {
        VStack(spacing:0) {
            if full && wide {
                Text("CRATE AUCTION").font(.system(size:max(10,h*0.18),weight:.black)).tracking(h*0.012)
                    .modifier(Weathering(stencil:true))
            }
            if let amount, !wide && !full {
                VStack(spacing:-2) {
                    Text("\(amount)").font(.system(size:h*0.47,weight:.black)).fontWidth(.condensed)
                        .modifier(Weathering(stencil:true))
                    Text(amount == 1 ? "coin" : "coins").font(.system(size:10,weight:.heavy)).fontWidth(.compressed)
                }
            } else {
                Text(amount.map(money)?.uppercased() ?? title.uppercased())
                    .font(.system(size:amount == nil ? min(22,h*0.34) : h*(wide ? 0.40 : 0.29),weight:.black))
                    .fontWidth(.condensed).modifier(Weathering(stencil:true))
            }
        }.foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.65)
        .frame(maxWidth:.infinity,maxHeight:.infinity).background(StampedWood())
    }
}

// Project each board around the fixed rear edge, including the thick front lip.
struct HingedLid:View, Animatable {
    var angle:Double
    var animatableData:Double {
        get { angle }
        set { angle = newValue }
    }
    var body:some View {
        Canvas { g,s in
            let r = angle * .pi / 180
            func point(_ x:Double,_ depth:Double,_ thickness:Double = 0) -> CGPoint {
                let z = depth*sin(r) - thickness*cos(r)
                let scale = 520/(520-z)
                return CGPoint(x:s.width/2+x*scale,y:99+(depth*cos(r)+thickness*sin(r))*scale)
            }
            func panel(_ x:Double,_ u:Double,_ near:Double,_ far:Double,_ color:Color,_ edge:Bool = false) {
                var path = Path()
                path.move(to:point(x,near))
                path.addLine(to:point(u,near))
                path.addLine(to:point(u,far,edge ? 6 : 0))
                path.addLine(to:point(x,far,edge ? 6 : 0))
                path.closeSubpath()
                g.fill(path,with:.color(color))
                g.stroke(path,with:.color(ink),lineWidth:1)
            }
            for i in 0..<4 {
                let d = Double(i)*12
                panel(-82,82,d,d+12,Color(i%2 == 0 ? 0xd28b46 : 0xe4a55e))
                for j in 1...3 {
                    var line = Path()
                    let x = Double(i*31+j*37).truncatingRemainder(dividingBy:110)-72
                    line.move(to:point(x,d+Double(j*3)))
                    line.addLine(to:point(x+35,d+Double(j*3)))
                    g.stroke(line,with:.color(ink.opacity(0.23)),lineWidth:0.9)
                }
            }
            for x:Double in [-63,51] {
                panel(x,x+12,0,48,Color(0x593922))
                panel(x-1,x+13,0,7,Color(0xeac079))
            }
            panel(-82,82,48,48,Color(0x84461e),true)
        }
    }
}
